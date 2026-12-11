# OpenHarmony / HarmonyOS X.509 and TLS kits: feasibility for .NET

**Date:** 2026-12-11
**Question:** do the OpenHarmony and HarmonyOS SDKs expose kits that can replace
OpenSSL for X.509 and TLS in the .NET runtime, and is that feasible?
**Verdict:** X.509 chain validation is **feasible now** via the NetworkKit NDK
(proven with a .NET probe). Raw TLS is **not** exposed by the NDK; the only raw
TLS socket is the ArkTS `TLSSocket`. A transparent `SslStream` replacement is
therefore not feasible today. Crypto primitives are available via the native
CryptoArchitectureKit/HUKS.

**Scope note (2026-12-11):** the current port targets OpenHarmony 6.0 /
API 20. The 7.0 / API 26 findings here (sorted-chain API, 7.0 image, HarmonyOS
6.0/7.0 SDK) are recorded for the **post-port** axis and are not current
release gates.

## 1. SDK inventory

Two SDKs are relevant:

| SDK | API level | Where |
| --- | --- | --- |
| OpenHarmony 6.0 public SDK | 20 | build input `ohos-sdk-windows_linux-public-6.0.tar.gz` |
| HarmonyOS 6.0 SDK (installed) | 26 (`platformVersion 26.0.0`) | `~/.harmonybrew/opt/ohos-sdk` |

Both carry the same core kits. HarmonyOS API 26 adds
`certificateManager`/`certificateManagerDialog` (credential management) and the
sorted-chain NDK API.

### ArkTS kits

| Kit | Module | Relevant surface |
| --- | --- | --- |
| DeviceCertificateKit | `@ohos.security.cert` | `X509Cert`, `X509CertChain.validate`, `CertChainValidator`, `X509CRL`, `CertCRLCollection`, `createX509Cert`, `createX509CertChain` |
| DeviceCertificateKit | `@ohos.security.certManager` | install/query credentials, sign with a credential (HarmonyOS) |
| NetworkKit | `@ohos.net.socket` | `TLSSocket`, `TLSSocketServer`, `TLSSecureOptions` (`ca`, `cert`, `key`, `protocols`, `cipherSuite`, `signatureAlgorithms`, two-way auth), `getRemoteCertificate` |
| NetworkKit | `@ohos.net.http` | `caPath`, `caData`, `clientCert`, `tlsOptions`, `certificatePinning`, SNI, server authentication |
| CryptoArchitectureKit | `@ohos.security.cryptoFramework` | digest, MAC, symmetric cipher, asymmetric key/sign/verify/cipher, key agreement, KDF, random |
| UniversalKeystoreKit | `@ohos.security.huks` | key store, import/generate, sign/verify/cipher |

### Native NDK

| Library | Header | Surface | Since |
| --- | --- | --- | --- |
| `libnet_ssl.so` | `network/netstack/net_ssl/net_ssl_c.h` | `OH_NetStack_CertVerification`, pinning/host certs, `OH_NetStack_CreateAndVerifySortedCertChain` | 11 / 12 / **26** |
| `libnet_http.so` | `network/netstack/net_http.h` | HTTP/1.1, HTTP/2, HTTP/3, `caPath`, `clientCert`, TLS options | 20 |
| `libnet_websocket.so` | `network/netstack/net_websocket.h` | WebSocket client/server (TLS via URL) | 20 |
| `libohcrypto.so` | `CryptoArchitectureKit/*.h` | digest, MAC, symmetric/asymmetric cipher, sign/verify, key agreement, KDF, random | 12 |
| `libhuks_ndk.z.so` | `huks/native_huks_api.h` | HUKS key store | 8+ |
| `libohcert_manager.z.so` | `device_certificate/certmanager/cm_native_api.h` | credential/UK certificate management | 26 |

The NDK libraries are present on the device under `/system/lib64/ndk/`
(`libnet_ssl.so`, `libnet_http.so`, `libohcrypto.so`), so they are app-facing,
not hidden inner APIs.

## 2. Probe result (X.509)

`runtime-ohos/scripts/ohos-cert-probe` calls the NDK from .NET with
`NativeLibrary.Load("/system/lib64/ndk/libnet_ssl.so")`.

| Call | Result |
| --- | --- |
| `OH_NetStack_CertVerification(self-signed, self-signed)` | `rc=0 OK` |
| `OH_NetStack_CreateAndVerifySortedCertChain("api.github.com", leaf+intermediate+root)` | `rc=0 sorted=3` |
| `CertVerification(leaf, intermediate)` | `rc=2305002 issuer missing` |
| random blob | `rc=2305069` (decode failure) |

Interpretation:

- The basic `CertVerification` API verifies a certificate whose issuer is the
  supplied CA (or the system preset store); it does not build a multi-level
  chain by itself.
- It also crashes (SIGSEGV) when the blob contains more than one certificate.
  Pass exactly one certificate per blob; never concatenate a chain. The API 20
  opt-in is therefore limited to self-signed/direct-root certificates; see
  [`2026-12-11-ohos-x509-api20-optin-plan.md`](2026-12-11-ohos-x509-api20-optin-plan.md).
- The API 26 sorted-chain call **does** validate a real public chain and the
  hostname, returning the sorted chain. This is a usable X.509 chain backend.
- Error codes distinguish not-yet-valid, expired, revoked, invalid CA and
  untrusted; they map cleanly to `X509ChainStatus`.

## 3. Coverage for .NET

| .NET need | OH/HarmonyOS surface | Feasible today? |
| --- | --- | --- |
| X.509 parse/fields/extensions | ArkTS `X509Cert` (native API takes blobs, not fields) | Native: partial; parsing still OpenSSL/ASN.1 |
| Chain build + trust | `CreateAndVerifySortedCertChain` (26), `X509CertChain.validate` | **Yes (native, proven)** |
| Hostname check | sorted-chain `hostname` argument | **Yes** |
| Custom CA | `caCert` blob / `caPath` | **Yes** |
| CRL | ArkTS `X509CRL`/`CertCRLCollection`; error codes mention CRL | Partial; native CRL config not exposed |
| Client certificate | ArkTS `TLSSocket` `cert`/`key`; native `Http_ClientCert` | Yes at TLS/HTTP layer |
| TLS 1.2/1.3, ALPN | ArkTS `TLSSocket` `protocols`; native HTTP TLS | TLS only via ArkTS or HTTP |
| Raw TLS stream (`SslStream`) | **no native API**; ArkTS `TLSSocket` only | **No** |
| HTTP(S) client | `libnet_http.so` (HTTP/2/3, CA/client cert) | Yes, HTTP-level |
| WebSocket(S) | `libnet_websocket.so` | Yes, WebSocket-level |
| PKCS#7/CMS/OCSP/ASN.1 | no native API | No; OpenSSL needed |
| Hash/HMAC/AES/RSA/ECDSA/RNG | `libohcrypto.so`, HUKS | **Yes** |

## 4. Architecture options

### A. Native X.509 backend (recommended first step)

Replace the OpenSSL `X509_verify_cert` path in
`libSystem.Security.Cryptography.Native.OpenSsl.so` with
`OH_NetStack_CreateAndVerifySortedCertChain` (API 26) or
`OH_NetStack_CertVerification` (API 11+). Keep OpenSSL for parsing, ASN.1 and
TLS. Benefits: the trust decision uses the platform store and hostname rules;
the X.509 part no longer depends on OpenSSL's chain code. Risk: API 26 only for
the sorted chain; API 20 has the simpler verification.

### B. Native HTTP handler

A custom `HttpClient` handler over `libnet_http.so` (HTTP/1.1/2/3, custom CA,
client cert) can serve HTTP(S) workloads without `SslStream`. It does not help
SignalR/gRPC/WebSocket; `libnet_websocket.so` covers WebSocket. This is a
product-level handler, not a runtime-wide TLS backend.

### C. ArkTS bridge

Details: [`2026-12-11-ohos-arkts-tls-hap-bridge.md`](2026-12-11-ohos-arkts-tls-hap-bridge.md).


A NAPI/ArkTS bridge to `TLSSocket` and `X509CertChain` gives raw TLS and full
certificate APIs, but only inside a HAP host. A shell-launched `dotnet exec`
cannot use it. It is viable for HAP-only apps, not for the runtime.

### D. OH_Crypto primitive provider

Back `System.Security.Cryptography` hash/HMAC/AES/RSA/ECDSA/RNG with
`libohcrypto`/HUKS; keep OpenSSL for X.509/TLS. This is a provider shim, not a
full OpenSSL replacement.

## 5. Recommendation

1. **11.0.x:** no change; keep static OpenSSL 3.5.10 LTS and the CVE runbook.
2. **12.0 spike:** implement A + D as an optional
   `OpenHarmonyCryptoBackend=oh` mode. On the current API 20 target, A uses
   `OH_NetStack_CertVerification`; the API 26 sorted-chain backend is deferred
   with the 7.0 axis. Keep OpenSSL for TLS/ASN.1. Measure startup, throughput, binary
   size and error mapping.
3. **HTTP workloads:** evaluate B (`libnet_http` handler) and
   `libnet_websocket` for WebSocket; do not claim `SslStream` coverage.
4. **Raw TLS:** only C (HAP bridge) is possible today. A client-only raw TLS
   NDK is feasible to implement upstream (the netstack `TLSSocket` already has
   the TLS client); the API design and review are the long pole. See
   [`2026-12-11-ohos-raw-tls-ndk-proposal.md`](2026-12-11-ohos-raw-tls-ndk-proposal.md).
5. Do not remove OpenSSL from the static SDK until TLS/ASN.1/PKCS#7 have a
   native or bridged replacement.

## 6. Risks

- API level: the sorted-chain call is API 26; OpenHarmony 6.0 is API 20. A
  12.0 build must either require API 26 or fall back to the single-cert API.
- Revocation: native CRL/OCSP configuration is not exposed; `X509Chain`
  revocation modes may be unsupported or best-effort.
- HAP vs shell: ArkTS APIs are HAP-only; NDK APIs work for both, subject to
  loader paths.
- Error mapping: map 23050xx codes to `X509ChainStatus`/`CryptographicException`
  and keep the original code for diagnostics.
- Client certificates: the native HTTP API takes a client cert/key; the raw
  `SslStream` client-cert path remains OpenSSL.

## 7. Reproduce

```sh
cd runtime-ohos/scripts/ohos-cert-probe
export DOTNET_ROOT=/storage/Users/currentUser/dotnet-11.0.101-r8
export PATH="$DOTNET_ROOT:$PATH"
dotnet run -c Release -- single self.pem self.pem
dotnet run -c Release -- chain api.github.com chain0.pem chain1.pem chain2.pem
```

The probe and its README carry the exact commands and measured results.

Runtime-local TLS PAL before the platform NDK:
[`2026-12-11-ohos-runtime-tls-pal.md`](2026-12-11-ohos-runtime-tls-pal.md).

Host raw-TLS diagnosis (shell vs app-facing):
[`2026-12-11-ohos-raw-tls-host-diagnosis.md`](2026-12-11-ohos-raw-tls-host-diagnosis.md).

Sequencing across API 20/23/26 and what "minimal OpenSSL" can remove:
[`2026-12-11-ohos-platform-tls-x509-minimal-openssl-sequencing.md`](2026-12-11-ohos-platform-tls-x509-minimal-openssl-sequencing.md).
