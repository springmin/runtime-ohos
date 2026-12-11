# Raw TLS NDK for OpenHarmony: proposal and upstream path

**Date:** 2026-12-11
**Question:** can we implement a raw TLS client NDK ourselves and submit it
to OpenHarmony later?
**Answer:** **yes, technically feasible.** The netstack already has a complete
OpenSSL-backed TLS client used by the ArkTS `TLSSocket`; the work is a C API
wrapper, tests and API review, not a new TLS stack. The long pole is the
OpenHarmony API/SIG review, not the code.

## 0. Alternative: ArkTS TLSSocket HAP bridge

A companion HAP can expose ArkTS `TLSSocket` over loopback and a shell
`dotnet exec` can use it through a custom stream/handler or a fork-only native
`SslStream` shim. It is functionally possible but adds a proxy hop, a HAP
lifecycle dependency, token authentication and client-key handling; it is a
transitional tool, not the GA backend. See
[`2026-12-11-ohos-arkts-tls-hap-bridge.md`](2026-12-11-ohos-arkts-tls-hap-bridge.md).

**Scope note (2026-12-11):** the current port targets OpenHarmony 6.0 /
API 20. The 7.0 / API 26 line is deferred and will be handled separately after
the port; the raw TLS NDK proposal is independent of 7.0 and targets the next
upstream release.

Host diagnosis: the host has no app-facing raw TLS NDK; a shell process can
load the host OpenSSL 3.0.12 (`/usr/lib/libssl.so.3`, `ext_cmd_lib`) and the
platformsdk inner OpenSSL, but neither is a supported app API. See
[`2026-12-11-ohos-raw-tls-host-diagnosis.md`](2026-12-11-ohos-raw-tls-host-diagnosis.md).

## 1. What exists today

`openharmony/communication_netstack` (Apache-2.0):

- `interfaces/innerkits/socket_native/include/tls_socket_client_innerapi.h`
  — `TLSSocket` with `Bind`, `Connect(TLSConnectOptions, callback)`,
  `Send(TCPSendOptions, callback)`, `Close(callback)`,
  `GetRemoteCertificate`, `GetState`.
- `TLSSecureOptions` — CA chain, client cert chain, private key + password,
  protocol chain, cipher suite, signature algorithms, CRL chain, verify mode,
  ALPN.
- `TLSConnectOptions` — address, host name (SNI/hostname verification),
  ALPN protocols, `checkServerIdentity`, timeout.
- `frameworks/native/tls_socket` — `TLSContext`/`TLSConfiguration` over
  OpenSSL (`SSL_CTX`, `SSL`), TLS 1.2/1.3, CA/client cert/key.
- `interfaces/kits/c/net_ssl` — the NDK `libnet_ssl.so`, currently exposing
  certificate verification only (`OH_NetStack_CertVerification`,
  `OH_NetStack_CreateAndVerifySortedCertChain`). This is the natural home for
  the raw TLS C API, or a sibling `libnet_tls.so`.

The ArkTS `TLSSocket` NAPI (`frameworks/js/napi/tls`) and the ANI/Rust layer
use the same client, so the behavior is already device-validated.

## 2. Proposed C API (client-only, v1)

```c
typedef struct OH_TlsClient OH_TlsClient;

typedef enum {
    OH_TLS_OK = 0,
    OH_TLS_ERROR_INVALID_ARG = 401,
    OH_TLS_ERROR_NOT_SUPPORTED = 801,
    OH_TLS_ERROR_CONNECT = 2305001,
    OH_TLS_ERROR_VERIFY = 2305027,
    OH_TLS_ERROR_TIMEOUT = 2305998,
    OH_TLS_ERROR_CLOSED = 2305999,
} OH_Tls_ErrCode;

typedef struct { const uint8_t *data; size_t len; } OH_Tls_Blob;

OH_TlsClient *OH_TlsClient_Create(void);
void OH_TlsClient_Destroy(OH_TlsClient *client);

/* CA is additive to the system store; client cert/key are optional. */
OH_Tls_ErrCode OH_TlsClient_SetCaChain(OH_TlsClient *, const OH_Tls_Blob *, size_t);
OH_Tls_ErrCode OH_TlsClient_SetClientCert(OH_TlsClient *, const OH_Tls_Blob *, size_t);
OH_Tls_ErrCode OH_TlsClient_SetPrivateKey(OH_TlsClient *, const OH_Tls_Blob *, const char *password);
OH_Tls_ErrCode OH_TlsClient_SetCrlChain(OH_TlsClient *, const OH_Tls_Blob *, size_t);
OH_Tls_ErrCode OH_TlsClient_SetProtocols(OH_TlsClient *, const char *protocols); /* "TLSv1.2,TLSv1.3" */
OH_Tls_ErrCode OH_TlsClient_SetAlpn(OH_TlsClient *, const char *alpn);           /* "h2,http/1.1" */
OH_Tls_ErrCode OH_TlsClient_SetCipherSuite(OH_TlsClient *, const char *suites);
OH_Tls_ErrCode OH_TlsClient_SetVerifyMode(OH_TlsClient *, int verifyPeer, int verifyHost);

/* Blocking connect with timeout; hostname is used for SNI + verification. */
OH_Tls_ErrCode OH_TlsClient_Connect(OH_TlsClient *, const char *host, uint16_t port,
                                    const char *hostname, uint32_t timeoutMs);

/* Blocking stream I/O. Read returns >0 bytes, 0 on orderly close, <0 on error.
   Write sends the whole buffer or returns <0. */
int32_t OH_TlsClient_Read(OH_TlsClient *, uint8_t *buf, size_t len, uint32_t timeoutMs);
int32_t OH_TlsClient_Write(OH_TlsClient *, const uint8_t *buf, size_t len, uint32_t timeoutMs);
OH_Tls_ErrCode OH_TlsClient_Close(OH_TlsClient *);

/* Post-handshake introspection. */
OH_Tls_ErrCode OH_TlsClient_GetPeerCertificate(OH_TlsClient *, OH_Tls_Blob *out);
OH_Tls_ErrCode OH_TlsClient_GetProtocol(OH_TlsClient *, char *buf, size_t len);
OH_Tls_ErrCode OH_TlsClient_GetCipherSuite(OH_TlsClient *, char *buf, size_t len);
```

Notes:

- Prefer a **new `libnet_tls.so`** over extending `libnet_ssl.so`: the NDK
  contract stays small, and the cert-verification library does not grow a
  stateful socket API. A single library is also acceptable if the API SIG
  prefers it.
- The bridge to `TLSSocket` is a ring buffer + condition variable: the native
  `OnMessage` callback appends, `Read` blocks; `Send` waits for the callback.
  Handle close-while-read, timeout and cancellation explicitly.
- v1 is client-only. A server API can follow the same shape if there is demand
  (`TLSSocketServer` already exists).

## 3. Security defaults

- Verify peer certificate **and** hostname by default. No `VERIFY_NONE` in v1
  (or a separate `OH_TlsClient_SetInsecureForTests` that is not in the NDK).
- Custom CA is additive to the system store; CRL supported via `SetCrlChain`.
- SNI comes from the `hostname` argument; it must also be the verification
  name.
- Client cert/key are optional and never logged; passwords are `SecureData`
  equivalents.
- Return the OpenSSL verify code (`X509_V_ERR_*`) in a stable OH error enum so
  callers can map expired/untrusted/revoked.

## 4. Files to change (upstream PR)

| Area | File |
| --- | --- |
| C header | `interfaces/kits/c/net_ssl/include/net_tls_c.h` (or new `net_tls/`) |
| C wrapper | `interfaces/kits/c/net_ssl/src/net_tls_c.cpp` |
| Build | `interfaces/kits/c/net_ssl/BUILD.gn` (new `ohos_shared_library("net_tls_ndk")`), `libnet_tls_c.json` |
| Inner client | reuse `interfaces/innerkits/socket_native/.../tls_socket_client_innerapi.h`; no TLS stack change |
| Tests | `test/` unit tests for options/error mapping; XTS for cert verify; a sample C app |
| Docs | `README`, API doc, `@since`, `@syscap SystemCapability.Communication.NetStack` |
| SDK | add the new header/library to the NDK package and API check |

No new crypto code: the wrapper uses the existing OpenSSL-backed netstack TLS
client. It removes OpenSSL from the **.NET** side, not from OpenHarmony.

## 5. Upstream process

1. Write a short design proposal and open an issue/discussion in
   `openharmony/communication_netstack` (or the relevant SIG) with the API
   sketch, security defaults and error mapping.
2. Prototype in a fork (`springmin/communication_netstack`) with a minimal
   client API; run on a device against:
   - `api.github.com` (TLS 1.3, ALPN h2),
   - a custom CA,
   - mTLS with a client cert,
   - an expired/untrusted cert (must fail closed),
   - CRL (if supported).
3. Submit a PR with header, implementation, BUILD.gn, tests, docs and
   `@since`; sign off (DCO) and follow the API/SIG review.
4. If accepted, the NDK appears in a future OpenHarmony SDK; HarmonyOS
   adoption is a separate Huawei SDK decision.

Realistic effort: 2-3 weeks for the prototype and tests; 1-3 months for API
review/merge. Do not block the 11.0.x or 12.0 release on it.

## 6. How .NET would consume it

- `libSystem.Net.Security.Native` (the `SslStream` shim) can implement
  `SslStream` over `OH_TlsClient_Read/Write` once the NDK exists. The shim is
  already a native library; it would replace the OpenSSL `SSL_*` calls with
  the OH TLS client.
- `libSystem.Security.Cryptography.Native.OpenSsl` can use
  `OH_NetStack_CreateAndVerifySortedCertChain` for X.509 trust decisions now
  (proven in `scripts/ohos-cert-probe`).
- Keep OpenSSL for ASN.1/PKCS#7/CMS until a native replacement exists.
- The .NET side then has: OH X.509 + OH TLS + OH primitives, with OpenSSL only
  for the remaining ASN.1 surface; eventually OpenSSL can be dropped.

## 7. Risks

- API review and NDK ABI stability are the main risks, not the TLS code.
- Async→blocking bridge bugs (close/read races, partial writes, timeouts,
  backpressure) need a careful test matrix.
- TLS features: session resumption, 0-RTT, key update, ALPN, client cert,
  CRL/OCSP; v1 should state what is supported.
- HTTP/3 is QUIC, not a TLS stream; it stays on `libnet_http`/msquic.
- The netstack TLS stack is OpenSSL-based; this proposal moves the dependency
  boundary, it does not remove OpenSSL from the OS.
- OpenHarmony SDK API level: a new NDK is `@since` the next release; older
  devices need a fallback to OpenSSL.

## 8. Runtime-local prototype

Do not put a public `OH_TlsClient_*` ABI in `runtime-ohos`; use an internal
`PalTls_*` PAL with an OpenSSL backend first, then swap in the platform NDK.
See [`2026-12-11-ohos-runtime-tls-pal.md`](2026-12-11-ohos-runtime-tls-pal.md).
