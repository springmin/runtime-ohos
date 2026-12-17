# OpenHarmony fork-only and upstream-ready ledger

**Date:** 2026-12-17
**Guidance:** `2026-12-17-ohos-porting-upstream-aligned-guidance.md` (Stage 0 ledger).
**Scope:** runtime-ohos, sdk-ohos, ohos-workload. Every entry records the owner, the upstream
tracking link (when one exists), why it is not in upstream yet, and the exit condition.

| Area | Repository / files | Classification | Upstream link | Exit condition |
| --- | --- | --- | --- | --- |
| Portable RID graph canonical copy and byte-synced mirrors | runtime `PortableRuntimeIdentifierGraph.json`; sdk `eng/PortableRuntimeIdentifierGraph.openharmony.json`; workload pack `ridgraph/` | upstream-ready | dotnet/runtime#139424, dotnet/sdk#57618 | Delete workload/sdk mirrors when the upstream SDK/portable graph ships the OpenHarmony RIDs; keep `scripts/sync-ridgraph.sh` byte-identical until then. |
| OpenHarmony ICU backend (`libhmicuuc.z.so`/`libhmicui18n.z.so`, versioned symbols, `ICU_DATA`) | runtime `src/native/libs/System.Globalization.Native/{pal_icushim.c,CMakeLists.txt,configure.cmake}` | upstream-ready platform enablement | Same model as upstream Android/Apple ICU loaders; no runtime PR opened for this batch | Upstream can take the dynamic OpenHarmony ICU loader as a small runtime PR; remove fork branch once merged. |
| NativeAOT BuildIntegration static crypto archive input | runtime `Microsoft.NETCore.Native.Unix.targets` (`StaticOpenSslCryptoArchive`) and ILCompiler native source packaging for `TargetsOpenHarmony` | upstream-ready | dotnet/runtime#137243 (NativeAOT pack/OpenHarmony gate), dotnet/sdk#56733 | Upstream runtime accepts the generic `StaticOpenSslCryptoArchive` hook and ILCompiler ships OpenHarmony native sources; remove `NativeAotSupported=false` gate after packs publish. |
| Static OpenSSL 3.5.10 LTS + PIC security baseline | runtime build assets, workload `OpenHarmonyStaticOpenSsl*` aliases to `StaticOpenSslLinking`; SDK install selfsign | fork/product security decision | dotnet/dotnet-buildtools-prereqs-docker#1863 (blocked on mirror/rebuild) | Upstream prereqs image publishes the static OpenSSL/PIC assets; the workload aliases can then be reduced to documentation/deprecation. |
| Opt-in device X.509 / `PalTls` experiments | runtime `System.Security.Cryptography.Native/ohos_x509.*`, `pal_x509.c` | fork-only, opt-in | No upstream PR; proposal tracked by `2026-12-11-ohos-x509-api20-optin-plan.md` and issue #132866 | Delete when the platform TLS/X.509 backend is upstreamed or product X.509 is retired; no new fork-only public ABI. |
| Host sandbox environment and `APP_CONTEXT_BASE_DIRECTORY` contract | workload `src/OpenHarmonyHost/host_environment.*`, `openharmony_host.c`, `templates/OpenHarmonyAppContextInitializer.cs`, templates | platform layer (workload) | Follows upstream CoreLib host/app-context contract; dotnet/sdk#56733 decided these stay in workload | Migrates with the OpenHarmony workload to the OpenHarmony organization; no platform policy in runtime/sdk. |
| HAP packaging, signing, payload-in-libs, device-compat rewrite | workload `OpenHarmony.Hap.targets`, tasks, templates, scripts | platform layer (workload) | dotnet/sdk review #56732/#56733 | Stays workload-only; no HAP/signing/sandbox defaults in dotnet/sdk. |
| ICU asset transport/staging (API band 20 -> ICU72, 26 -> ICU74) | workload `OpenHarmony.Icu.targets`, `OpenHarmonyStageIcuAssets`, `scripts/sync-icu-assets.sh`, pack manifests | platform layer (workload) | Runtime `Microsoft.NETCore.Runtime.ICU.Transport.*` pattern from dotnet-harmonyos | Replace pack-local assets with an official transport package/feed when available; keep SHA/ELF validation. |
| Template pack, generated `BundledVersions.targets`, `WorkloadDependencies.json`, minimum-API/restore/ILLink contracts, ownership clean, MTP device test host | workload `packs/Microsoft.OpenHarmony.Sdk/1.0.3`, `packs/Microsoft.OpenHarmony.Templates`, `src/Microsoft.OpenHarmony.TestHost`, scripts | platform layer / workload normalization | dotnet/sdk#56732/#56733 generic parts remain upstream RFCs | Move to OpenHarmony-maintained workload feed; keep only generic RID/crossgen2/build enablement in sdk-ohos. |
| SDK install wrapper/profile defaults (TMPDIR, `ICU_DATA`) and selfsign | sdk `eng/ohos-install/**` | fork/product distribution | No upstream: SDK tarball self-sign is OpenHarmony distribution policy | Remove wrapper legacy path when supported SDK releases are installed by default; keep install-time signing only in fork. |
| GSSAPI skip | runtime `#136194` merged skip; no `pal_gssapi_ohos_stub.c` on 12.0 | upstream | dotnet/runtime#136194 | 11.0.2 servicing exception only if still present; delete on next servicing rebase. |
| SignalR/Kestrel | upstream #70737 codeflow | upstream | dotnet/aspnetcore#70737 | No local duplicate port; drop backport if still present on 11.0.2 after official servicing. |
| OpenSSL 3.5.10 mirror | prereqs docker #1863 | blocked upstream infrastructure | dotnet/dotnet-buildtools-prereqs-docker#1863, dotnet/runtime#132866 | Merge after maintainer rebuild/digest; do not open a separate build-rootfs PR before reply. |

## Local validation evidence (2026-12-17)

- Workload selftests: `selftest-host-environment.sh` (12), `selftest-host-icu.sh` (9),
  `selftest-nativeaot-wiring.sh` (31), `selftest-tasks.sh` (221 task checks), `selftest-packs.sh`
  (30), `selftest-hap-targets.sh` (138), `selftest-build-arkts-shell.sh` (223),
  `selftest-p1-contracts.sh` (62), plus make-kit/mode-kit selftests.
- Runtime ICU loader compiled with the OpenHarmony NDK and validated on device against signed
  ICU 72.1 (`OpenHarmony-v6.0.0.1-Release`, `icudt72l.dat`) and ICU 74.2
  (`OpenHarmony-v6.1-Release`, `icudt74l.dat`) assets: `LoadICU rc=1`, `u_strlen=2`,
  `ucol_clone` succeeds on both bands (including `ucol_clone_74` without `ucol_safeClone_74`).
- SDK: modified C#/shell files syntax-checked; `OpenHarmonyEnvironmentDefaultsTests` updated to
  assert the invariant default is absent. Full runtime/sdk 12.0 rebuild and real-device matrix
  remain blocked by the local bootstrap/device capacity and are tracked as required evidence
  before release.
