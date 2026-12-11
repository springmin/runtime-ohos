# Conditions for switching to dynamic app-local OpenSSL

**Date:** 2026-12-11
**Status:** decision gate; static remains the default.
**Related:** `2026-11-30-ohos-dynamic-openssl-decision.md`,
`sdk-ohos/docs/plans/2026-12-11-ohos-11.0.2-openssl-workstream.md`,
`2026-12-11-ohos-runtime-tls-longterm-plan.md`.

## 1. Trigger conditions (at least one must be true)

Switch to dynamic app-local only if one of these is a real requirement:

1. **No-SDK CVE response.** The security policy requires fixing an OpenSSL
   CVE, or pinning an OpenSSL version, **without shipping a new SDK/runtime**,
   and the static `-rN` rebuild cannot meet the SLA.
2. **Per-app OpenSSL pinning.** A product/customer/regulatory requirement needs
   a specific OpenSSL version or provider per application.
3. **Official-support constraint.** The project moves from best-effort fork to
   officially supported, and the platform/upstream policy forbids static
   OpenSSL redistribution.
4. **Static path becomes unmaintainable.** A platform/ABI/toolchain change
   removes the ability to build or link the static shim.
5. **Measured benefit.** Startup, memory or size improves enough to justify
   the permanent CVE/ABI/signing burden. The 2026-11-30 spike showed **no
   meaningful benefit** (~20 ms median, 1.38 MB smaller HAP, 2.46 MB larger
   unpacked), so this trigger is not met today.

## 2. Non-triggers

These alone are **not** reasons to switch:

- a single OpenSSL CVE that can be fixed by an `-rN` within the policy SLA;
- “a newer OpenSSL version” (static can bump the pin);
- startup/memory (no measured gain);
- an upstream reviewer’s static-linking concern without a product decision;
- avoiding the AOT static archive (the archive is already a solved path).

## 3. Technical prerequisites

### 3.1 Runtime boundary

- `PalTls_*` (runtime-internal) with a backend selector; managed `SslStream`
  unchanged.
- Backends: static OpenSSL (default), dynamic app-local, and later the
  platform `OH_TlsClient_*` if it lands.
- Per-app mode: `OpenHarmonyOpenSslMode=static|app-local` (default static).

### 3.2 Dynamic packaging and loader

- Ship **signed** `libssl.so.3` and `libcrypto.so.3` plus a dynamic shim, with
  fixed versions and SHA256.
- Both libraries resolve from the **same app directory**; no
  `LD_LIBRARY_PATH`, no CWD, no bare-name `dlopen`; absolute path or
  app-relative path resolved to absolute; fail closed.
- SONAME/RUNPATH checks; reject mixed static shim + dynamic libs; reject an
  unexpected `libssl` from the system/inner API.
- HAP path (`libs/<abi>/`) and shell `dotnet exec` sibling path both work.
- Runtime self-check: `OPENSSL_version`, RSA sign/verify and a TLS handshake
  smoke; refuse to start on mismatch.

### 3.3 NativeAOT

- Define the AOT path: either the direct static archive (current) or dynamic
  loading with the app-local libs; no mixed mode.
- Rebuild the AOT static archive with the same OpenSSL source/build flags; test
  the AOT HAP with app-local libs.

### 3.4 SDK/workload

- Runtime packs, SDK tarball and workload bundle must not mix static and
  dynamic crypto; add a pack variant or a mode flag.
- Installer and audit scripts understand the mode and verify the libs.

## 4. Security prerequisites

- **CVE ownership:** named owner, monitoring, rebuild pipeline, SLA and
  disclosure for the app-local libs.
- **Threat model:** path hijack, downgrade, mixed libraries, unsigned libs,
  local attacker, app-store policy.
- **License/NOTICE/export:** OpenSSL Apache-2.0 notices travel with the libs.
- **Trust:** system CA store, hostname verification on by default, no
  `VERIFY_NONE`; client key handling.
- **ABI policy:** OpenSSL 3.x ABI, symbol versioning, shim/lib match; no
  silent fallback to a different version.

## 5. Validation gates

| Gate | Requirement |
| --- | --- |
| G1 PAL | `PalTls_*` + static backend; no behavior/perf regression |
| G2 packaging | signed app-local libs, loader/self-check, HAP + shell, fail closed |
| G3 TLS matrix | static vs dynamic: TLS1.2/1.3, ALPN, mTLS, custom CA, expired/untrusted/revoked, hostname, large payload, concurrency — both 18/18 |
| G4 CVE drill | replace app-local libs without an SDK rebuild; verify version/self-check/TLS; measure |
| G5 performance | handshake/throughput within 10%; size/startup budget documented |
| G6 device | API 20, shell + HAP JIT/AOT, phone/tablet/2in1 |
| G7 rollback | switch back to static per app; no mixed state |
| G8 opt-in cycle | ship opt-in for at least one release cycle; no P0/P1 issues |
| G9 default | only after G1–G8; maintainer/product approval |

The full TLS matrix is in
`2026-12-11-ohos-runtime-tls-longterm-plan.md` §3.

## 6. Release and support prerequisites

- Written decision record with the trigger, risk, owner and review date.
- User documentation: mode flag, libs/version/SHA, upgrade and rollback.
- Support process for app-local CVE reports and rebuilds.
- App-store/distribution policy for extra signed native libs and HAP size.
- Default switch only after G8 and a CVE drill; keep static as the fallback
  build for older API levels/devices.

## 7. Recommendation for 11.0.2

**Do not switch.** None of the triggers is confirmed today:

- static 3.5.10 LTS + PIC is supported to 2030-04-08;
- the `-rN` rebuild path is being rehearsed before 11.0.2;
- the dynamic spike showed no startup/memory benefit;
- the platform `OH_TlsClient_*` NDK is not available yet.

For 11.0.2: keep static, run the CVE dry run, and record the dynamic decision
as “frozen unless trigger 1/2/3 is confirmed”. If trigger 1 is confirmed
before the release, implement the PAL + dynamic **opt-in** first; do not make
it the default.

## 8. If the trigger is confirmed

1. Phase 1: `PalTls_*` + static backend (2–3 weeks).
2. Phase 2: dynamic app-local mode + signed libs + loader/self-check (2–3
   weeks).
3. Phase 3: TLS matrix + CVE drill + device matrix (2–3 weeks).
4. Phase 4: ship opt-in; two green cycles; then decide on default.
5. Keep the static build and rollback path for at least one cycle.

Dual-support design (static + app-local, and what cannot be combined):
[`2026-12-11-ohos-static-vs-applocal-dual-support.md`](2026-12-11-ohos-static-vs-applocal-dual-support.md).
