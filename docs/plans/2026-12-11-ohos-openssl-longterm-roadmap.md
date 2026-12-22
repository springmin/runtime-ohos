# OpenSSL long-term security roadmap: static, dynamic app-local, OH_Crypto

**Date:** 2026-12-11
**Status:** roadmap; no product change. **2026-12-22 update:** API 26 sorted-chain X.509 opt-in and API20/23 X.509 fallback matrix are implemented/validated; OH Crypto provider remains optional/not started; static OpenSSL 3.5.10 LTS + PIC remains default; dynamic app-local remains frozen unless triggers are confirmed. See `2026-12-21-ohos-openbsd-model-reassessment-api20-23-26.md` and `2026-12-22-ohos-longterm-platform-schedule.md`. The 11.0.x line stays static 3.5.10
LTS with the CVE runbook until a trigger below is met.
**Related:** `2026-12-10-ohos-openssl-security-decision.md`,
`2026-11-30-ohos-dynamic-openssl-decision.md`,
`2026-11-03-openssl-ohos-support.md`,
`sdk-ohos/docs/ohos-security-policy.md`,
`sdk-ohos/docs/ohos-openssl-cve-runbook.md`.

## 1. Problem

The 11.0.x crypto shim links OpenSSL statically
(`libSystem.Security.Cryptography.Native.OpenSsl.so` has only `libc.so` in
`NEEDED`). Consequences:

- Every OpenSSL CVE requires rebuilding and republishing runtime/SDK/workload.
- Static linking is redistribution; LICENSE/NOTICE and export obligations
  apply.
- Upstream review (`dotnet/runtime#136194`) considers static OpenSSL in an
  official SDK a security problem, while acknowledging that OpenHarmony has no
  app-facing system `libssl` and needs a self-contained answer.

The 3.5.10 LTS + `OPENSSL_PIC` build fixed the lifecycle and the parallel
crypto defect. It did not fix the static-redistribution problem.

**Scope note (2026-12-11):** the current port targets OpenHarmony 6.0 /
API 20. The 7.0 / API 26 line (sorted-chain cert API, 7.0 image, HarmonyOS
6.0/7.0 SDK) is deferred until the port is complete and will be a separate
axis.

## 2. Options

### A. Static OpenSSL (current)

- One SDK-owned component; best device compatibility; already validated
  (crypto 18/18, TLS, MTP, JIT, AOT + HTTP/3).
- CVE response = full `-rN` rebuild (see the runbook).
- No per-app OpenSSL pinning.

### B. Dynamic app-local OpenSSL

The 2026-11-30 spike built three variants and measured seven cold starts:

| Variant | HAP bytes | Start median | RSA | TLS |
| --- | ---: | ---: | --- | --- |
| static JIT | 124,505,570 | 771 ms | 7/7 | 7/7 |
| dynamic JIT | 123,126,006 | 755 ms | 7/7 | 7/7 |
| dynamic AOT | 12,760,274 | 767 ms | 7/7 | 7/7 |
| static AOT | 14,693,155 | 775 ms | 7/7 | 7/7 |

Findings: no meaningful startup benefit (~20 ms median); the dynamic JIT HAP
saves only 1.38 MB compressed while the unpacked libs are 2.46 MB larger;
the app must ship and sign `libssl.so.3`, `libcrypto.so.3` and a dynamic shim,
and own the CVE/ABI lifecycle. The spike is frozen.

**When to reopen:** a concrete requirement to fix or pin OpenSSL without
shipping a new SDK, or a decision to offer per-app OpenSSL versions.

**Bounded design if reopened:**

1. `OpenHarmonyOpenSslMode=static|app-local`, default static.
2. Fixed libssl/libcrypto version + SHA256, SONAME/RUNPATH checks, no mixed
   static shim; both libraries resolved from the app library directory.
3. Runtime `OPENSSL_version` + RSA/TLS self-check, fail closed.
4. Separate device CI job; GA gates stay static.
5. CVE runbook, LICENSE/NOTICE and ABI compatibility policy.
6. Keep it fork-only; do not submit as the upstream default.

### C. OH_Crypto-backed `System.Security.Cryptography`

OH_Crypto/HUKS exposes hashing, HMAC, symmetric encryption, RSA/ECDSA
sign/verify and random generation, but not X.509 chain validation, ASN.1/BIO/
EVP, PKCS#7/CMS/OCSP or TLS. A provider can cover the **primitives** while
keeping OpenSSL for X.509 and TLS; it cannot replace OpenSSL wholesale today.

**Feasibility evidence (2026-12-11):** the NetworkKit NDK
`libnet_ssl.so` is app-facing and callable from .NET. A probe validated a
self-signed cert (`rc=0`) and the real `api.github.com` chain with hostname
(`rc=0 sorted=3`); the raw TLS socket is still ArkTS-only. See
`2026-12-11-ohos-x509-tls-kit-feasibility.md`.

**Spike scope (4-6 weeks):**

1. Enumerate the OHOS NDK crypto surface available to a HAP and to a
   shell-launched `dotnet exec` (availability differs).
2. Implement a thin `System.Security.Cryptography` provider for SHA-2/HMAC,
   AES-GCM/CBC, RSA/ECDSA sign/verify and RNG; keep OpenSSL for X.509/TLS.
3. Measure: startup, throughput vs OpenSSL, binary size, error mapping
   (`CryptographicException`), FIPS/HSM behavior.
4. Fail closed at startup if the provider cannot initialize; keep a
   `UseOpenSsl` fallback.
5. Deliver a go/no-go with a coverage matrix and a maintenance estimate.

**Why it is attractive:** removes OpenSSL from the most common crypto paths,
reduces the CVE rebuild surface, and aligns with the platform. **Why it is not
a drop-in:** X.509/TLS still require OpenSSL, so the static shim does not
disappear in the first phase.

## 3. Decision matrix

| Criterion | A static | B dynamic app-local | C OH_Crypto + OpenSSL |
| --- | --- | --- | --- |
| Security response without SDK rebuild | no | **yes** | partial (primitives only) |
| Device compatibility | **best** | good (signed libs) | good (API/version dependent) |
| App binary size | baseline | +2.5 MB unpacked | smaller for primitives |
| Startup | baseline | no gain measured | TBD |
| Maintenance | SDK rebuild per CVE | app + SDK CVE ownership | two backends |
| Upstream acceptability | **problem** | fork-only | plausible long-term |
| Effort | lowest | medium | high |

## 4. Recommended sequence

1. **Now (done):** static 3.5.10 LTS, PIC-safe build, parallel crypto gate,
   security policy and CVE runbook.
2. **On trigger:** revive the dynamic app-local bounded design only if a
   runtime-only OpenSSL fix/pin is required; ship as an opt-in mode first.
3. **Next 12.0 cycle:** implement the native X.509 backend
   (`OH_NetStack_CreateAndVerifySortedCertChain`) and the OH_Crypto primitive
   provider as an optional mode; keep OpenSSL for TLS/ASN.1. The X.509 part is
   already proven feasible; see
   `2026-12-11-ohos-x509-tls-kit-feasibility.md`.
4. **Official-support decision:** if the project moves from best-effort fork
   to official support, present the upstream reviewers with the dynamic or
   OH_Crypto plan; static-only is not an acceptable official answer.

## 5. Exit criteria

- **Dynamic:** a device CI job runs RSA/TLS + crypto matrix with app-local
  libs; a CVE can be fixed by replacing the app-local library without an SDK
  rebuild; binary size and startup regressions are within 5%.
- **Native X.509:** the chain backend passes the X.509 matrix (valid, expired,
  untrusted, revoked, hostname mismatch) on API 20/26 with the same
  `X509ChainStatus` mapping.
- **OH_Crypto:** the provider passes the crypto matrix (excluding X.509/TLS),
  error mapping is compatible, and the OpenSSL fallback is selected
  automatically when the platform API is unavailable.
- **Static:** every CVE follows the runbook within the policy SLA, and the
  release record names the OpenSSL advisory.

## 6. Non-goals

- Do not switch the 11.0.x default away from static without a full device
  matrix and a maintainer decision.
- Do not ship an unsigned or unpinned app-local OpenSSL.
- Do not claim OH_Crypto replaces X.509/TLS until the platform exposes those
  APIs.

Raw TLS NDK proposal: `2026-12-11-ohos-raw-tls-ndk-proposal.md`.

## 7. Runtime-local TLS plan

The runtime-local `PalTls_*` phases, test matrix and exit criteria are in
[`2026-12-11-ohos-runtime-tls-longterm-plan.md`](2026-12-11-ohos-runtime-tls-longterm-plan.md).

## 8. Boundary and 11.x baseline decision (2026-12-17)

- **11.x stays static.** OpenSSL 3.5.10 LTS + `OPENSSL_PIC` remains the default for the
  11.0.x runtime/SDK/workload line. `no-shared` remains forbidden; there is no silent default
  switch to dynamic OpenSSL.
- **ICU-style layering.** The runtime carries only the generic loader/hook boundary
  (`PalTls_*` internal seam now, plus any future generic app-local loader). The workload/SDK
  distribution layers own app-local asset transport, version/API-band mapping, SHA-256/ELF
  validation, signing and runtime environment setup.
- **Dynamic is opt-in only.** A move to dynamic app-local OpenSSL requires the trigger conditions
  in `2026-12-11-ohos-dynamic-openssl-switch-conditions.md` and a maintainer/product decision;
  static-only packaging policy is not pushed into upstream runtime core code and no fork-only
  public ABI is added.
- **Gates.** Keep `eng/ohos-install/tests/test-openssl-pic-guard.sh`,
  `check-ohos-toolchain.sh --runtime-tarball` and the TLS/crypto gates as release blockers;
  keep the workload `OpenHarmonyStaticOpenSsl*` aliases only until consumers migrate to
  `StaticOpenSslLinking` + `StaticOpenSslCryptoArchive`/`StaticSslLibs`.
See also `2026-12-17-ohos-openssl-boundary-decision.md` for the consolidated 11.x boundary record.
