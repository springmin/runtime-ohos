// Licensed to the .NET Foundation under one or more agreements.
// The .NET Foundation licenses this file to you under the MIT license.

// OpenHarmony X.509 trust backend.
//
// The platform NDK exposes OH_NetStack_CertVerification (API 11+). It verifies
// one certificate blob against one CA blob (or the system preset store); it
// does not build multi-level chains and it crashes when a blob contains more
// than one certificate. This file therefore:
//
//   * only runs when DOTNET_OPENHARMONY_X509_BACKEND=openharmony is set;
//   * only handles a leaf whose issuer is a single trust anchor already in the
//     X509_STORE (system or custom root), with no untrusted intermediates;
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

static pthread_once_t g_loadOnce = PTHREAD_ONCE_INIT;
static OpenHarmonyCertVerificationFn g_verify;
static void* g_library;

static int IsSystemPath(const char* path)
{
    // /system/lib64/ndk/libnet_ssl.so on 64-bit, /system/lib/ndk/... on 32-bit.
    return path != NULL && strncmp(path, "/system/", 8) == 0;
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

        void* symbol = dlsym(library, "OH_NetStack_CertVerification");
        Dl_info info;
        if (symbol == NULL || dladdr(symbol, &info) == 0 || !IsSystemPath(info.dli_fname))
        {
            dlclose(library);
            continue;
        }

        OpenHarmonyCertVerificationFn verify;
        memcpy(&verify, &symbol, sizeof(verify));
        g_library = library;
        g_verify = verify;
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

OPENHARMONY_X509_INTERNAL int32_t OpenHarmonyX509_TryVerify(X509_STORE_CTX* ctx, int32_t* handled)
{
    *handled = 0;

    const char* backend = getenv("DOTNET_OPENHARMONY_X509_BACKEND");
    if (backend == NULL || strcmp(backend, "openharmony") != 0)
    {
        return 0;
    }

    pthread_once(&g_loadOnce, LoadLibrary);
    if (g_verify == NULL)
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

    // ExtraStore intermediates are a multi-level chain; the API does not build
    // them (and a multi-cert blob crashes the platform parser).
    if (X509_STORE_CTX_get_num_untrusted(ctx) > 0)
    {
        if (DebugEnabled())
        {
            fprintf(stderr, "openharmony_x509: intermediates present; falling back to OpenSSL\n");
        }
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
