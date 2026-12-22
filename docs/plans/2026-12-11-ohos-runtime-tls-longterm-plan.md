# Runtime-local TLS long-term plan and test matrix

**Date:** 2026-12-11
**Updated:** 2026-12-22 — Phase 1 `PalTls_*` seam partial (opaque-handle swap remains); Phase 2 X.509 opt-in done including API26 sorted-chain with API20/23 fallback regression; Phase 3 OH Crypto optional/not started; Phase 4 raw TLS NDK proposal only (platform-dependent); dynamic app-local remains frozen. Current status in `2026-12-21-ohos-openbsd-model-reassessment-api20-23-26.md` and `2026-12-22-ohos-longterm-platform-schedule.md`.
**Scope:** runtime-ohos fork, `PalTls_*` internal boundary, OpenSSL and
OpenHarmony NDK backends, native X.509 and optional OH Crypto primitives.
**Assumption:** the public `OH_TlsClient_*` NDK is developed in
`communication_netstack` and upstreamed separately; the runtime only consumes
it. Until it exists, the OpenSSL backend is the default.

## 0. Scope decision (2026-12-11)

The current port targets **OpenHarmony 6.0 / API 20**. The **7.0 / API 26**
line (sorted-chain certificate API, 7.0 prereqs image, HarmonyOS 6.0/7.0 SDK
validation) is **deferred** until the 6.0 port is complete and will be handled
as a separate axis. Consequences for this plan:

- Phase 2 uses `OH_NetStack_CertVerification` (API 11+) on API 20; the
  `OH_NetStack_CreateAndVerifySortedCertChain` backend is post-port.
- The test matrix runs on API 20 only for now; API 26 is a later validation
  axis, not a current gate.
- The raw TLS NDK work is independent of 7.0 and still follows the upstream
  proposal. Sequencing across API 20/23/26:
  [`2026-12-11-ohos-platform-tls-x509-minimal-openssl-sequencing.md`](2026-12-11-ohos-platform-tls-x509-minimal-openssl-sequencing.md).

## 1. Target architecture

```text
managed SslStream / HttpClient
  └─ libSystem.Net.Security.Native (PAL: PalTls_*)
       ├─ backend A: OpenSSL (current, fallback for all API levels)
       ├─ backend B: OH_TlsClient_* (platform NDK, API >= N)
       └─ backend C: HAP bridge (optional, HAP-only, not for shell dotnet)
  └─ X509Chain / X509Certificate2
       ├─ parse/ASN.1: OpenSSL (until a native replacement exists)
       └─ trust: OH_NetStack_CreateAndVerifySortedCertChain (API 26)
                 or OH_NetStack_CertVerification (API 11+)
  └─ System.Security.Cryptography primitives
       ├─ OpenSSL (current)
       └─ libohcrypto / HUKS provider (optional, phase 3)
```

Properties:

- `PalTls_*` is **runtime-internal**, not a public ABI.
- Backend selection is a build/runtime flag; OpenSSL remains the fallback.
- The public API is only `OH_TlsClient_*`, owned by OpenHarmony.
- The runtime-local plan is fork-only; no upstream .NET dependency.

## 2. Phases and exit criteria

### Phase 0 — baseline (done)

- 11.0.1 r8: static OpenSSL 3.5.10 LTS + `OPENSSL_PIC`, lock-free shim.
- Guards: `check-ohos-toolchain.sh` PIC check, `ohos-crypto-gate`, security
  policy and CVE runbook.
- Exit: all current gates pass.

### Phase 1 — `PalTls_*` + OpenSSL backend (2-3 weeks)

- Add the PAL interface and refactor `System.Net.Security.Native` to call it.
- Implement backend A over the existing OpenSSL code; no managed changes.
- Add a feature flag `OpenHarmonyTlsBackend=openssl` (default).
- Exit:
  - all existing SslStream/TLS tests pass unchanged;
  - crypto 18/18, TLS, MTP, JIT, AOT+HTTP/3, audit pass;
  - no throughput/handshake regression > 5%.

### Phase 2 — native X.509 trust backend (2-3 weeks)

- In the crypto shim, replace the `X509_verify_cert` path with
  `OH_NetStack_CertVerification` (API 11+) on the current API 20 target,
  fallback to OpenSSL. API 20 is limited to self-signed/direct-root (a
  multi-cert blob crashes; public chains are not built); public chains fall
  back to OpenSSL. The `OH_NetStack_CreateAndVerifySortedCertChain` (API 26)
  backend is part of the deferred 7.0 axis. See
  [`2026-12-11-ohos-x509-api20-optin-plan.md`](2026-12-11-ohos-x509-api20-optin-plan.md).
- Keep OpenSSL for parsing/ASN.1.
- Exit:
  - X.509 matrix passes (valid, expired, not-yet-valid, untrusted, revoked,
    hostname mismatch, incomplete chain);
  - results match OpenSSL except documented differences;
  - OpenSSL fallback works on older API levels.

### Phase 3 — OH Crypto primitives provider (optional, 4-6 weeks)

- `libohcrypto`/HUKS provider for SHA-2/HMAC/AES-GCM/RSA/ECDSA/RNG.
- Keep OpenSSL for ASN.1/PKCS#7/CMS.
- Exit:
  - known-answer vectors and OpenSSL cross-checks pass;
  - key import/export and error mapping pass;
  - performance within 10%;
  - rollback to OpenSSL works.

### Phase 4 — OH_TlsClient NDK backend (2-3 weeks after the NDK lands)

- Add backend B; select on `API >= N` with a runtime flag.
- Implement connect/read/write/close, CA/client cert, ALPN, protocol/cipher
  introspection, peer cert, timeouts, error mapping.
- Exit:
  - full TLS matrix (section 3) passes on shell and HAP;
  - public interop and mTLS pass;
  - handshake/throughput within 10% of OpenSSL;
  - fallback works when the NDK is absent.

### Phase 5 — default switch and cleanup (2-4 weeks)

- Default to backend B on supported API levels; keep A for older devices.
- Remove OpenSSL TLS from the .NET TLS path if the matrix is green for two
  release cycles.
- Keep OpenSSL for ASN.1/PKCS#7 (or phase 3 replacement).
- Exit: no `libssl` in the .NET TLS path; CVE surface reduced; release gates
  pass; rollback documented.

### Phase 6 — steady state

- Platform TLS CVE fixes arrive via OS updates; OpenSSL runbook only covers
  ASN.1/PKCS#7 or the fallback.
- Monitor API levels and device coverage; remove dead backends.

## 3. Complete test matrix

### 3.1 PAL unit tests

- Create/destroy, null args, double close, use-after-close.
- CA PEM/DER/multiple; client cert chain; key password; protocols; ALPN;
  cipher suites; CRL.
- Buffer edges: 0/1 byte, 16 KB TLS record, 1 MB, partial read/write, read
  after close, write after close, short write.
- State machine: connect before options, read before handshake, concurrent
  read/write, close while reading.

### 3.2 Managed SslStream / HttpClient

- `AuthenticateAsClient` with default and custom CA.
- Hostname verification (match/mismatch), SNI.
- TLS 1.2 and 1.3; ALPN `h2`/`http1.1`; cipher selection.
- `RemoteCertificateValidationCallback` accept/reject; chain status mapping.
- `LocalCertificateSelectionCallback` and client certificate.
- Sync/async `Read/Write`, `Close`, `Dispose`, `close_notify`, cancellation,
  timeouts.
- `HttpClient` GET/POST/redirect/chunked/streaming over TLS; HTTP/2.
- WebSocket/SignalR over TLS where applicable (no HTTP/3 through SslStream).

### 3.3 Local TLS servers (deterministic)

Use `openssl s_server`/`s_client` with generated material:

- self-signed server; custom CA; full chain; incomplete chain.
- expired, not-yet-valid, revoked (CRL), weak signature.
- hostname mismatch; TLS 1.2-only; TLS 1.3-only.
- ALPN h2/http1.1; client-cert required (mTLS); wrong client cert.
- large payload (1/10 MB); many small records; half-close.

### 3.4 Public interop

- `api.github.com` (ECDSA/Sectigo chain, TLS 1.3).
- `www.microsoft.com` (RSA chain).
- a TLS 1.2-only host and a host with a large/intermediate chain.
- Compare peer chain, protocol, cipher and trust result between backends.

### 3.5 Device matrix

- **Forms:** shell `dotnet exec` console app; HAP-hosted app (`hello-web` JIT
  and NativeAOT).
- **API levels:** OpenHarmony 6.0 / API 20 (current). API 26 / 7.0 is a
  post-port axis, not a current gate.
- **Devices:** phone/tablet/2in1 where available.
- **Backends:** OpenSSL A, OH B (when present), fallback A on older API.
- **Network:** Wi-Fi, loopback-only, DNS failure, timeout, reconnect.

### 3.6 Negative and security

- Untrusted CA, expired, not-yet-valid, revoked, hostname mismatch, incomplete
  chain, weak signature, TLS downgrade, ALPN mismatch.
- Missing/wrong client cert, wrong key password, malformed cert, huge cert,
  long hostname.
- Fuzz malformed frames/certs; fail closed, no plaintext fallback.
- Verify no private key is logged; token/auth for any bridge mode.

### 3.7 Performance and soak

- Handshake p50/p95, new connection rate, throughput 1/10 MB.
- 100 concurrent connections, 1-hour soak, FD/memory growth.
- Session resumption; reconnect storms; close_notify behavior.
- Thresholds: no >10% regression vs OpenSSL; no FD/memory leak.

### 3.8 Compatibility and release gates

- API 20, shell/HAP, arm64 (x86_64 emulator if available); API 26 post-port.
- Existing crypto gate 18/18, TLS/CA, MTP, Kestrel JIT, NativeAOT + HTTP/3.
- `audit-release-assets.sh`, clean installer install.
- New `ohos-tls-gate` workflow with the matrix report attached to the run.

## 4. Test harness

- Extend `eng/ohos-install/tests/crypto-probes` with a `tls` matrix mode, or
  add `eng/ohos-install/tests/tls-probe`:
  - `--backend openssl|oh`
  - local server fixtures (CA, server cert, client cert, expired, CRL)
  - ALPN/protocol/cipher options
  - JSON output for CI comparison.
- Add `openssl s_server` fixtures and a small certificate factory script.
- Add a `ohos-tls-gate` self-hosted workflow (like `ohos-crypto-gate`) that:
  - runs the matrix twice,
  - compares backend results,
  - runs shell and HAP paths,
  - uploads the JSON report (or prints it in the summary).
- Reuse `hello-web` for HAP JIT/AOT; add a shell TLS console sample.
- Performance: a small benchmark app with JSON output; baseline OpenSSL,
  compare OH backend.

## 5. What if `OH_TlsClient_*` never lands

- Stay on the OpenSSL backend (static now; dynamic app-local optionally) plus
  native X.509 and OH Crypto primitives.
- The PAL still improves testability and allows a dynamic OpenSSL backend.
- HAP bridge remains a transitional HAP-only tool, not a GA backend.
- Do not port the netstack TLS client into the runtime: it is an inner
  library with OpenSSL and netstack dependencies, not a stable base.

## 6. Timeline

| Phase | Effort | Dependency |
| --- | --- | --- |
| 1 PAL + OpenSSL | 2-3 weeks | none |
| 2 native X.509 | 2-3 weeks | `libnet_ssl.so` (API 11/26) |
| 3 OH Crypto primitives | 4-6 weeks (optional) | `libohcrypto`/HUKS |
| 4 OH TLS backend | 2-3 weeks | `OH_TlsClient_*` NDK |
| 5 default + cleanup | 2-4 weeks | phase 4 green for 2 cycles |
| Upstream API review | 1-3 months (parallel) | communication_netstack |

12.0 can ship phases 1-2; phase 4 follows when the NDK lands; phase 3 is
optional and can be deferred.

## 7. Decision gates

- **G1 (phase 1):** no behavior/performance regression; PAL coverage report.
- **G2 (phase 2):** X.509 matrix and OpenSSL comparison pass.
- **G3 (phase 4):** TLS matrix, shell/HAP, mTLS, interop, performance pass.
- **G4 (phase 5):** remove OpenSSL TLS only after two green release cycles;
  keep the fallback build documented.

12.0 gap checklist (what is not done yet):
[`2026-12-11-ohos-12.0-gap-checklist.md`](2026-12-11-ohos-12.0-gap-checklist.md).

Dynamic app-local switch conditions:
[`2026-12-11-ohos-dynamic-openssl-switch-conditions.md`](2026-12-11-ohos-dynamic-openssl-switch-conditions.md).
Static vs app-local comparison and dual-support design:
[`2026-12-11-ohos-static-vs-applocal-dual-support.md`](2026-12-11-ohos-static-vs-applocal-dual-support.md).
