# L6 decision packet — OpenHarmony raw TLS NDK (`OH_TlsClient_*`)

**Date:** 2026-12-24  
**Status:** decision packet for platform/product confirmation; no code or upstream PR change.  
**Related:** `2026-12-11-ohos-raw-tls-ndk-proposal.md`,
`2026-12-11-ohos-raw-tls-host-diagnosis.md`,
`2026-12-11-ohos-runtime-tls-longterm-plan.md`,
`2026-12-11-ohos-runtime-tls-pal.md`,
`2026-12-21-ohos-openbsd-model-reassessment-api20-23-26.md` (L6),
`2026-12-22-ohos-longterm-platform-schedule.md`.

## Decision requested

Should we **submit and pursue an OpenHarmony platform proposal for an app-visible raw TLS NDK**
(`OH_TlsClient_*` client API over the existing netstack `TLSSocket`), or keep the current
static-OpenSSL 3.5.10 PIC runtime strategy and treat a platform NDK as optional future work?

## Facts / current state

- OpenHarmony has no app-visible raw TLS NDK today. `libnet_ssl` / `OH_NetStack_CertVerification`
  exposes certificate verification only; the netstack already has an OpenSSL-backed
  `TLSSocket`/TLS client used by ArkTS and validated on device, but it is an inner API.
- `runtime-ohos` ships static OpenSSL 3.5.10 LTS + PIC for `.NET` TLS/X.509 (default policy;
  `no-shared` forbidden). This keeps OpenSSL packaging/CVE maintenance in the fork/workload layer
  and is the current release path.
- A managed/native `PalTls_*` seam exists in the fork for an eventual backend swap; upstream
  should not receive a fork-local `OH_TlsClient_*` ABI.
- The 2026-12-11 proposal sketches a client-only C API (`OH_TlsClient_Create/Connect/Read/Write/
  Close`, CA/client-cert/key/CRL/protocol/ALPN options, peer-certificate introspection), with
  peer+hostname verification by default and error mapping to OpenSSL verify codes. The ArkTS
  `TLSSocket` HAP bridge is only a transitional alternative.

## Options and trade-offs

| Option | Pros | Cons / requirements |
| --- | --- | --- |
| **A. Platform proposal now (recommended)** | Moves TLS boundary toward OS-owned implementation; eventual path to drop .NET static OpenSSL (keep OpenSSL only for remaining ASN.1); aligns with other OpenHarmony apps | Long pole is OpenHarmony communication_netstack/SIG API review (1–3 months; new NDK is `@since` next release); requires prototype + API docs/security defaults; older devices need OpenSSL fallback; does not block 11.0.2/12.0 |
| **B. Stay on OpenSSL 3.5.10 PIC only** | No platform dependency; already validated/static/PIC; predictable release | Static OpenSSL packaging/CVE updates remain fork-only; no platform-native TLS backend; OpenSSL 4.x/3.6.x migrations remain our burden |
| C. ArkTS TLSSocket HAP bridge | Uses existing ArkTS API | Extra proxy hop/HAP lifecycle/token/client-key handling; transitional only, not a GA backend |

## Recommendation

**Proceed with Option A as a platform proposal, while keeping static OpenSSL 3.5.10 PIC as the
default runtime backend until an NDK actually ships.** If platform interest is low, stay on
Option B without blocking releases.

1. Submit a concise design/issue proposal to OpenHarmony `communication_netstack` / relevant SIG
   for a client-only raw TLS NDK, preferably a new `libnet_tls.so` (or a small extension of
   `libnet_ssl`) reusing the existing inner `TLSSocket`/OpenSSL TLS stack; include security
   defaults, error mapping, supported TLS features and `@since`/API-review plan.
2. Prototype only after platform interest: fork `communication_netstack`, wrap the inner client,
   add unit/XTS/sample tests against TLS 1.3 + custom CA + mTLS + fail-closed invalid certs.
3. Keep `PalTls_*` internal in runtime; when/if the NDK lands in a future SDK, implement an
   opt-in backend and fallback to OpenSSL on older SDK/device bands.
4. Do not block 11.0.2/12.0 or add fork-local public `OH_TlsClient_*` symbols; no upstream
   runtime PR until the platform NDK exists.

## Owner / timeline / exit gate

- **Decision owner:** OpenHarmony platform/community owner (API/SIG acceptance) + runtime fork
  maintainer (PalTls/OpenSSL fallback).
- **Timeline:** proposal discussion 2027-01–03; prototype + tests only after platform interest;
  implementation platform-dependent / likely post-12.
- **Exit gate:** NDK lands in an OpenHarmony SDK with API review + tests, **or** proposal closed
  and static OpenSSL 3.5.10 PIC remains the documented long-term backend.
