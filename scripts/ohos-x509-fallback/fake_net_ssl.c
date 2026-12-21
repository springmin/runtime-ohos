// Test-only API 20/23 NDK stub: exports only the single-certificate
// OH_NetStack_CertVerification symbol (no sorted-chain symbol) so the opt-in
// OpenHarmony X.509 backend exercises its narrow direct-root path and falls
// back to OpenSSL for intermediates. FAKE_NET_SSL_RC overrides the return code.
#include <stdint.h>
#include <stdlib.h>

__attribute__((visibility("default")))
uint32_t OH_NetStack_CertVerification(const void* cert, const void* ca)
{
    (void)cert;
    (void)ca;
    const char* rc = getenv("FAKE_NET_SSL_RC");
    return rc != 0 ? (uint32_t)strtoul(rc, 0, 10) : 0;
}
