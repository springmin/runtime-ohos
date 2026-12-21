// Licensed to the .NET Foundation under one or more agreements.
// The .NET Foundation licenses this file to you under the MIT license.

// OpenHarmony X.509 trust backend.
//
// The platform NDK exposes two certificate entry points:
//
//   * OH_NetStack_CertVerification (API 11+) verifies one certificate blob
//     against one CA blob (or the system preset store). It does not build
//     multi-level chains and it crashes when a blob contains more than one
//     certificate.
//   * OH_NetStack_CreateAndVerifySortedCertChain (API 26+) verifies an array of
//     one-certificate blobs against one CA blob or the system preset store and
//     builds the chain. The array's first certificate is the leaf; the
//     remaining certificates may be in any order. Passing hostname NULL skips
//     hostname verification (SslStream performs its own hostname check).
//
// This file therefore:
//
//   * only runs when DOTNET_OPENHARMONY_X509_BACKEND=openharmony is set;
//   * on API 26+ uses the sorted-chain API for a leaf with untrusted
//     intermediates and at most one custom trust anchor (zero means the system
//     preset store);
//   * on API 20/23 (no sorted-chain symbol) retains the narrow direct-root
//     path: a leaf whose issuer is a single trust anchor already in the
//     X509_STORE, with no untrusted intermediates;
//   * passes exactly one PEM certificate per blob;
//   * falls back to OpenSSL for every unsupported shape;
//   * maps a definitive platform rejection (expired/revoked/invalid) back to
//     X509_V_ERR_* so X509Chain sees the platform decision.
//
// The library is loaded from the NDK namespace and its resolved path must be
// under /system/ to reject an app-local libnet_ssl.so (CWE-427).

#include "openharmony_x509.h"

#if defined(TARGET_OPENHARMONY)

#include <dlfcn.h>
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#include <openssl/x509v3.h>

#include "openssl.h"

// Keep in sync with network/netstack/net_ssl/net_ssl_c_type.h.
typedef struct
{
    int32_t type; // 0 = PEM, 1 = DER
    uint32_t size;
    uint8_t* data;
} OpenHarmonyCertBlob;

typedef uint32_t (*OpenHarmonyCertVerificationFn)(const OpenHarmonyCertBlob* cert, const OpenHarmonyCertBlob* caCert);
typedef uint32_t (*OpenHarmonyCreateAndVerifySortedCertChainFn)(const OpenHarmonyCertBlob* certs, size_t certCount,
                                                               const OpenHarmonyCertBlob* caCert, const char* hostname,
                                                               OpenHarmonyCertBlob** outSortedChain,
                                                               size_t* outSortedCount);

static pthread_once_t g_loadOnce = PTHREAD_ONCE_INIT;
static OpenHarmonyCertVerificationFn g_verify;
static OpenHarmonyCreateAndVerifySortedCertChainFn g_verifySorted;
static void* g_library;

static int IsSystemPath(const char* path)
{
    // /system/lib64/ndk/libnet_ssl.so on 64-bit, /system/lib/ndk/... on 32-bit.
    return path != NULL && strncmp(path, "/system/", 8) == 0;
}

static int ResolveSystemSymbol(void* library, const char* name, void** out)
{
    void* symbol = dlsym(library, name);
    if (symbol == NULL)
    {
        *out = NULL;
        return 1;
    }

    Dl_info info;
    if (dladdr(symbol, &info) == 0 || !IsSystemPath(info.dli_fname))
    {
        return 0;
    }

    *out = symbol;
    return 1;
}

static void LoadLibrary(void)
{
    static const char* const candidates[] = {
        "libnet_ssl.so",
        "/system/lib64/ndk/libnet_ssl.so",
        "/system/lib/ndk/libnet_ssl.so",
    };

    for (size_t i = 0; i < sizeof(candidates) / sizeof(candidates[0]); i++)
    {
        void* library = dlopen(candidates[i], RTLD_NOW | RTLD_LOCAL);
        if (library == NULL)
        {
            continue;
        }

        void* verifySymbol = NULL;
        void* sortedSymbol = NULL;
        if (!ResolveSystemSymbol(library, "OH_NetStack_CertVerification", &verifySymbol) ||
            !ResolveSystemSymbol(library, "OH_NetStack_CreateAndVerifySortedCertChain", &sortedSymbol) ||
            (verifySymbol == NULL && sortedSymbol == NULL))
        {
            dlclose(library);
            continue;
        }

        OpenHarmonyCertVerificationFn verify = NULL;
        if (verifySymbol != NULL)
        {
            memcpy(&verify, &verifySymbol, sizeof(verify));
        }
        OpenHarmonyCreateAndVerifySortedCertChainFn verifySorted = NULL;
        if (sortedSymbol != NULL)
        {
            memcpy(&verifySorted, &sortedSymbol, sizeof(verifySorted));
        }

        g_library = library;
        g_verify = verify;
        g_verifySorted = verifySorted;
        return;
    }
}

static int DebugEnabled(void)
{
    return getenv("DOTNET_OPENHARMONY_X509_DEBUG") != NULL;
}

static int IsSelfIssued(X509* cert)
{
    return X509_NAME_cmp(X509_get_subject_name(cert), X509_get_issuer_name(cert)) == 0;
}

// Returns the single trust anchor that issued the leaf, or NULL when the shape
// is unsupported (no anchor, an intermediate, or more than one candidate).
static X509* FindTrustAnchor(X509_STORE* store, X509* leaf)
{
    STACK_OF(X509_OBJECT)* objects = X509_STORE_get0_objects(store);
    if (objects == NULL)
    {
        return NULL;
    }

    int count = OPENSSL_sk_num((const OPENSSL_STACK*)objects);
    X509* found = NULL;
    int foundCount = 0;

    for (int i = 0; i < count; i++)
    {
        X509_OBJECT* object = (X509_OBJECT*)OPENSSL_sk_value((const OPENSSL_STACK*)objects, i);
        if (object == NULL || X509_OBJECT_get_type(object) != X509_LU_X509)
        {
            continue;
        }

        X509* candidate = X509_OBJECT_get0_X509(object);
        if (candidate == NULL)
        {
            continue;
        }

        if (X509_cmp(candidate, leaf) == 0)
        {
            // A trusted self-signed leaf is its own anchor. A non-self-signed
            // leaf in the store is a trusted end entity, not a CA: reject it.
            if (!IsSelfIssued(leaf))
            {
                continue;
            }
        }
        else
        {
            if (X509_check_issued(candidate, leaf) != X509_V_OK || X509_check_ca(candidate) <= 0)
            {
                continue;
            }
        }

        if (found == NULL)
        {
            found = candidate;
            foundCount = 1;
        }
        else if (X509_cmp(found, candidate) != 0)
        {
            foundCount++;
        }
    }

    return foundCount == 1 ? found : NULL;
}

static int WritePem(X509* cert, uint8_t** data, uint32_t* length)
{
    BIO* bio = BIO_new(BIO_s_mem());
    if (bio == NULL)
    {
        return 0;
    }

    int ok = PEM_write_bio_X509(bio, cert);
    char* pem = NULL;
    long pemLength = ok == 1 ? BIO_get_mem_data(bio, &pem) : 0;
    if (pemLength <= 0 || pem == NULL)
    {
        BIO_free(bio);
        return 0;
    }

    // The NDK parser receives a length, but a trailing NUL keeps it safe for
    // implementations that treat the blob as a C string.
    uint8_t* copy = OPENSSL_malloc((size_t)pemLength + 1);
    if (copy == NULL)
    {
        BIO_free(bio);
        return 0;
    }

    memcpy(copy, pem, (size_t)pemLength);
    copy[pemLength] = 0;
    BIO_free(bio);

    *data = copy;
    *length = (uint32_t)pemLength + 1;
    return 1;
}

static int32_t MapError(uint32_t rc)
{
    switch (rc)
    {
        case 2305002: return X509_V_ERR_UNABLE_TO_GET_ISSUER_CERT;
        case 2305003: return X509_V_ERR_UNABLE_TO_GET_CRL;
        case 2305004: return X509_V_ERR_UNABLE_TO_DECRYPT_CERT_SIGNATURE;
        case 2305005: return X509_V_ERR_UNABLE_TO_DECRYPT_CRL_SIGNATURE;
        case 2305006: return X509_V_ERR_UNABLE_TO_DECODE_ISSUER_PUBLIC_KEY;
        case 2305007: return X509_V_ERR_CERT_SIGNATURE_FAILURE;
        case 2305008: return X509_V_ERR_CRL_SIGNATURE_FAILURE;
        case 2305009: return X509_V_ERR_CERT_NOT_YET_VALID;
        case 2305010: return X509_V_ERR_CERT_HAS_EXPIRED;
        case 2305011: return X509_V_ERR_CRL_NOT_YET_VALID;
        case 2305012: return X509_V_ERR_CRL_HAS_EXPIRED;
        case 2305023: return X509_V_ERR_CERT_REVOKED;
        case 2305024: return X509_V_ERR_INVALID_CA;
        case 2305027: return X509_V_ERR_UNABLE_TO_GET_ISSUER_CERT_LOCALLY;
        default: return X509_V_ERR_UNSPECIFIED;
    }
}

// Errors that are a trust decision, not an unsupported input shape.
static int IsDefinitive(uint32_t rc)
{
    switch (rc)
    {
        case 2305004:
        case 2305005:
        case 2305006:
        case 2305007:
        case 2305008:
        case 2305009:
        case 2305010:
        case 2305011:
        case 2305012:
        case 2305023:
        case 2305024:
            return 1;
        default:
            return 0;
    }
}

static int CandidateSigned(X509* candidate, X509* cert)
{
    if (X509_cmp(candidate, cert) == 0)
    {
        return IsSelfIssued(cert);
    }
    if (X509_check_issued(candidate, cert) != X509_V_OK || X509_check_ca(candidate) <= 0)
    {
        return 0;
    }
    EVP_PKEY* key = X509_get0_pubkey(candidate);
    return key != NULL && X509_verify(cert, key) == 1;
}

// Follows issuer links from the leaf through the untrusted stack, so anchors
// from unrelated certificates in the system store are never selected.
static int BuildLeafChain(X509* leaf, STACK_OF(X509)* untrusted, int untrustedCount,
                          X509** chain, int chainCapacity)
{
    int chainCount = 1;
    chain[0] = leaf;
    while (chainCount < chainCapacity)
    {
        X509* current = chain[chainCount - 1];
        X509* next = NULL;
        int nextCount = 0;
        for (int i = 0; i < untrustedCount; i++)
        {
            X509* cert = (X509*)OPENSSL_sk_value((const OPENSSL_STACK*)untrusted, i);
            if (cert == NULL || X509_cmp(cert, current) == 0 || IsSelfIssued(cert) ||
                X509_check_issued(cert, current) != X509_V_OK)
            {
                continue;
            }
            EVP_PKEY* key = X509_get0_pubkey(cert);
            if (key == NULL || X509_verify(current, key) != 1)
            {
                continue;
            }
            if (next == NULL)
            {
                next = cert;
                nextCount = 1;
            }
            else if (X509_cmp(next, cert) != 0)
            {
                nextCount++;
            }
        }
        if (next == NULL || nextCount != 1)
        {
            break;
        }
        int seen = 0;
        for (int i = 0; i < chainCount; i++)
        {
            if (X509_cmp(chain[i], next) == 0)
            {
                seen = 1;
                break;
            }
        }
        if (seen)
        {
            break;
        }
        chain[chainCount++] = next;
    }
    return chainCount;
}

static int CandidateSignedAny(X509* candidate, X509** chain, int chainCount)
{
    for (int i = 0; i < chainCount; i++)
    {
        if (CandidateSigned(candidate, chain[i]))
        {
            return 1;
        }
    }
    return 0;
}

// Chooses the one user CA blob for the sorted-chain API. A store with no
// certificate objects is the system preset store (NULL caCert). A store with
// several anchors (the system trust collection) is still supported when
// exactly one anchor signed a certificate in the leaf's chain; anything
// ambiguous falls back to OpenSSL.
static int FindSortedAnchor(X509_STORE* store, X509** chain, int chainCount, X509** anchor)
{
    *anchor = NULL;
    STACK_OF(X509_OBJECT)* objects = X509_STORE_get0_objects(store);
    if (objects == NULL)
    {
        return 1;
    }

    int count = OPENSSL_sk_num((const OPENSSL_STACK*)objects);
    int storeCertCount = 0;
    X509* selected = NULL;
    int selectedCount = 0;
    X509* first = NULL;
    for (int i = 0; i < count; i++)
    {
        X509_OBJECT* object = (X509_OBJECT*)OPENSSL_sk_value((const OPENSSL_STACK*)objects, i);
        if (object == NULL || X509_OBJECT_get_type(object) != X509_LU_X509)
        {
            continue;
        }

        X509* candidate = X509_OBJECT_get0_X509(object);
        if (candidate == NULL)
        {
            continue;
        }
        if (first == NULL)
        {
            first = candidate;
            storeCertCount = 1;
        }
        else if (X509_cmp(first, candidate) != 0)
        {
            storeCertCount++;
        }

        if (CandidateSignedAny(candidate, chain, chainCount))
        {
            if (selected == NULL)
            {
                selected = candidate;
                selectedCount = 1;
            }
            else if (X509_cmp(selected, candidate) != 0)
            {
                selectedCount++;
            }
        }
    }

    if (storeCertCount == 0)
    {
        return 1;
    }
    if (storeCertCount == 1)
    {
        *anchor = first;
        return 1;
    }
    if (selectedCount == 1)
    {
        *anchor = selected;
        return 1;
    }
    return 0;
}

static int32_t TrySortedChain(X509_STORE_CTX* ctx, X509* leaf, X509_STORE* store, int32_t* handled)
{
    *handled = 0;

    int32_t untrustedCount = X509_STORE_CTX_get_num_untrusted(ctx);
    STACK_OF(X509)* untrusted = X509_STORE_CTX_get0_untrusted(ctx);
    int actualUntrusted = untrusted != NULL ? OPENSSL_sk_num((const OPENSSL_STACK*)untrusted) : 0;
    if (untrustedCount < 0 || actualUntrusted < 0 || actualUntrusted > 63)
    {
        return 0;
    }
    (void)untrustedCount;

    X509* chain[64];
    int chainCount = BuildLeafChain(leaf, untrusted, actualUntrusted, chain, 64);
    X509* anchor = NULL;
    if (!FindSortedAnchor(store, chain, chainCount, &anchor))
    {
        if (DebugEnabled())
        {
            fprintf(stderr, "openharmony_x509: ambiguous trust anchors; sorted-chain falling back to OpenSSL\n");
        }
        return 0;
    }

    // The sorted-chain API expects the leaf first; it sorts the remaining
    // certificates itself. Every blob stays limited to one certificate.
    size_t total = (size_t)actualUntrusted + 1;
    OpenHarmonyCertBlob* blobs = OPENSSL_malloc(total * sizeof(OpenHarmonyCertBlob));
    if (blobs == NULL)
    {
        return 0;
    }
    memset(blobs, 0, total * sizeof(OpenHarmonyCertBlob));

    int ok = WritePem(leaf, &blobs[0].data, &blobs[0].size);
    for (int i = 0; ok && i < actualUntrusted; i++)
    {
        X509* cert = (X509*)OPENSSL_sk_value((const OPENSSL_STACK*)untrusted, i);
        if (cert == NULL || !WritePem(cert, &blobs[i + 1].data, &blobs[i + 1].size))
        {
            ok = 0;
        }
    }

    OpenHarmonyCertBlob caBlob;
    memset(&caBlob, 0, sizeof(caBlob));
    if (ok && anchor != NULL)
    {
        ok = WritePem(anchor, &caBlob.data, &caBlob.size);
    }

    uint32_t rc = 0;
    size_t sortedCount = 0;
    if (ok)
    {
        // The managed chain gets its ordering from the OpenSSL pass that
        // CryptoNative_X509VerifyCert runs after the platform decision, so no
        // sorted chain allocation is requested from the platform API.
        rc = g_verifySorted(blobs, total, anchor != NULL ? &caBlob : NULL, NULL, NULL, &sortedCount);
        if (DebugEnabled())
        {
            fprintf(stderr, "openharmony_x509: sorted rc=%u certs=%zu anchor=%d sorted=%zu\n",
                    rc, total, anchor != NULL, sortedCount);
        }
    }

    for (size_t i = 0; i < total; i++)
    {
        OPENSSL_free(blobs[i].data);
    }
    OPENSSL_free(blobs);
    OPENSSL_free(caBlob.data);

    if (!ok)
    {
        return 0;
    }
    if (rc == 0)
    {
        *handled = 1;
        return 1;
    }
    if (IsDefinitive(rc))
    {
        X509_STORE_CTX_set_error(ctx, MapError(rc));
        *handled = 1;
        return 0;
    }

    ERR_clear_error();
    return 0;
}

OPENHARMONY_X509_INTERNAL int32_t OpenHarmonyX509_TryVerify(X509_STORE_CTX* ctx, int32_t* handled)
{
    *handled = 0;

    const char* backend = getenv("DOTNET_OPENHARMONY_X509_BACKEND");
    if (backend == NULL || strcmp(backend, "openharmony") != 0)
    {
        return 0;
    }

    pthread_once(&g_loadOnce, LoadLibrary);
    if (g_verify == NULL && g_verifySorted == NULL)
    {
        if (DebugEnabled())
        {
            fprintf(stderr, "openharmony_x509: libnet_ssl.so unavailable; falling back to OpenSSL\n");
        }
        return 0;
    }

    X509* leaf = X509_STORE_CTX_get0_cert(ctx);
    X509_STORE* store = X509_STORE_CTX_get0_store(ctx);
    if (leaf == NULL || store == NULL)
    {
        return 0;
    }

    // Respect X509ChainPolicy flags that change verification semantics. The
    // only flag the shim sets itself is CHECK_SS_SIGNATURE; TRUSTED_FIRST is
    // the OpenSSL default.
    X509_VERIFY_PARAM* param = X509_STORE_CTX_get0_param(ctx);
    if (param != NULL)
    {
        unsigned long flags = X509_VERIFY_PARAM_get_flags(param);
        if (DebugEnabled())
        {
            fprintf(stderr, "openharmony_x509: flags=0x%lx\n", flags);
        }
        unsigned long allowed = X509_V_FLAG_CHECK_SS_SIGNATURE | X509_V_FLAG_TRUSTED_FIRST;

        // .NET sets USE_CHECK_TIME with the current time for a normal chain.
        // Honor a custom verification time by falling back to OpenSSL.
        if ((flags & X509_V_FLAG_USE_CHECK_TIME) != 0)
        {
            time_t checkTime = X509_VERIFY_PARAM_get_time(param);
            time_t now = time(NULL);
            if (checkTime == 0 || llabs((long long)(checkTime - now)) > 5)
            {
                if (DebugEnabled())
                {
                    fprintf(stderr, "openharmony_x509: custom verification time; falling back\n");
                }
                return 0;
            }
            allowed |= X509_V_FLAG_USE_CHECK_TIME;
        }

        if ((flags & ~allowed) != 0)
        {
            if (DebugEnabled())
            {
                fprintf(stderr, "openharmony_x509: unsupported verify flags 0x%lx; falling back\n", flags & ~allowed);
            }
            return 0;
        }
    }

    if (g_verifySorted != NULL)
    {
        int32_t handledSorted = 0;
        int32_t sortedResult = TrySortedChain(ctx, leaf, store, &handledSorted);
        if (handledSorted)
        {
            return sortedResult;
        }
    }

    // ExtraStore intermediates are a multi-level chain; the API 20/23
    // single-certificate API does not build them (and a multi-cert blob
    // crashes the platform parser). X509_STORE_CTX_get_num_untrusted is still
    // 0 before X509_verify_cert populates chain state, so inspect the untrusted
    // stack itself as well.
    STACK_OF(X509)* untrusted = X509_STORE_CTX_get0_untrusted(ctx);
    int untrustedCount = untrusted != NULL ? OPENSSL_sk_num((const OPENSSL_STACK*)untrusted) : 0;
    if (X509_STORE_CTX_get_num_untrusted(ctx) > 0 || untrustedCount > 0)
    {
        if (DebugEnabled())
        {
            fprintf(stderr, "openharmony_x509: intermediates present; falling back to OpenSSL\n");
        }
        return 0;
    }

    if (g_verify == NULL)
    {
        return 0;
    }

    X509* anchor = FindTrustAnchor(store, leaf);
    if (anchor == NULL)
    {
        if (DebugEnabled())
        {
            fprintf(stderr, "openharmony_x509: no single trust anchor in the store; falling back to OpenSSL\n");
        }
        return 0;
    }

    uint8_t* certPem = NULL;
    uint8_t* caPem = NULL;
    uint32_t certLength = 0;
    uint32_t caLength = 0;
    if (!WritePem(leaf, &certPem, &certLength) || !WritePem(anchor, &caPem, &caLength))
    {
        OPENSSL_free(certPem);
        OPENSSL_free(caPem);
        return 0;
    }

    OpenHarmonyCertBlob certBlob = { 0, certLength, certPem };
    OpenHarmonyCertBlob caBlob = { 0, caLength, caPem };
    uint32_t rc = g_verify(&certBlob, &caBlob);

    OPENSSL_free(certPem);
    OPENSSL_free(caPem);

    if (DebugEnabled())
    {
        fprintf(stderr, "openharmony_x509: rc=%u definitive=%d\n", rc, IsDefinitive(rc));
    }

    if (rc == 0)
    {
        *handled = 1;
        return 1;
    }

    if (IsDefinitive(rc))
    {
        X509_STORE_CTX_set_error(ctx, MapError(rc));
        *handled = 1;
        return 0;
    }

    // Issuer-missing/untrusted/decode failures are shapes this narrow backend
    // cannot judge; let OpenSSL make the decision.
    ERR_clear_error();
    return 0;
}

#endif // TARGET_OPENHARMONY
