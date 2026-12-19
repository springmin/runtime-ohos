# OpenSSL boundary and 11.x baseline decision

**Date:** 2026-12-17 (updated 2026-12-19: NativeAOT archive mode aligned with CoreCLR)
**Status:** active policy; no default change.
**Scope:** runtime-ohos, sdk-ohos, ohos-workload.

## Decision

1. **11.x remains static OpenSSL 3.5.10 LTS + `OPENSSL_PIC`.** The static shim is the
   release baseline for the 11.0.x runtime/SDK/workload lines. `no-shared` is forbidden;
   do not switch the default to dynamic OpenSSL without a confirmed trigger and a
   maintainer/product decision.
2. **Use the ICU-style layered boundary.** The runtime carries only generic platform
   enablement/hooks (the internal `PalTls_*` seam now, and any future generic app-local
   loader). The workload/SDK distribution layers own app-local asset transport, version and
   API-band mapping, SHA-256/ELF validation, signing, and runtime environment setup.
3. **Static packaging policy stays out of upstream runtime core.** Do not upstream the
   fork's static OpenSSL distribution policy or add fork-only public ABI. Keep generic
   upstreamable runtime fixes small and single-purpose.
4. **Dynamic app-local is opt-in only.** Reopen it only if at least one trigger is confirmed:
   a no-SDK CVE response SLA requirement, per-app OpenSSL pinning, an official-support policy
   that forbids static redistribution, the static path becoming unmaintainable, or a measured
   benefit (the 2026-11-30 spike showed none). Dynamic mode must ship signed, version/SHA-pinned
   app-local libraries, fail closed on mismatch, and never mix static/dynamic libs.
5. **Release gates stay enabled.** Keep `test-openssl-pic-guard.sh`,
   `check-ohos-toolchain.sh --runtime-tarball`, static-crypto verification, and the
   TLS/crypto device gates. On OpenHarmony the shared crypto library and NativeAOT static
   archive both use `FEATURE_DISTRO_AGNOSTIC_SSL=0` (no dlopen shim by default, matching regular
   CoreCLR); `FEATURE_DISTRO_AGNOSTIC_SSL_STATIC` is a fork-only explicit legacy split knob.
   Keep workload `OpenHarmonyStaticOpenSsl*` aliases only until consumers migrate to
   `StaticOpenSslLinking` + `StaticSslLibs` (and optional fork-only
   `StaticOpenSslCryptoArchive` override).

## Evidence / references

- `2026-12-11-ohos-openssl-longterm-roadmap.md` (dev/12.0 line),
- `2026-12-11-ohos-dynamic-openssl-switch-conditions.md` (dev/12.0 line),
- `2026-12-10-ohos-openssl-security-decision.md` (dev/12.0 line),
- `sdk-ohos/docs/ohos-security-policy.md`, `sdk-ohos/docs/ohos-openssl-cve-runbook.md`,
- `eng/ohos-install/tests/test-openssl-pic-guard.sh`,
- `eng/ohos-install/check-ohos-toolchain.sh`.
