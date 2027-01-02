# OpenHarmony fork-only and upstream-ready ledger

**Date:** 2026-12-17
**Guidance:** `2026-12-17-ohos-porting-upstream-aligned-guidance.md` (Stage 0 ledger).
**Scope:** runtime-ohos, sdk-ohos, ohos-workload. Every entry records the owner, the upstream
tracking link (when one exists), why it is not in upstream yet, and the exit condition.

| Area | Repository / files | Classification | Upstream link | Exit condition |
| --- | --- | --- | --- | --- |
| Portable RID graph canonical copy and byte-synced mirrors | runtime `PortableRuntimeIdentifierGraph.json`; sdk `eng/PortableRuntimeIdentifierGraph.openharmony.json`; workload pack `ridgraph/` | upstream-ready | dotnet/runtime#139424 (**MERGED** 2026-12-29 `473acbb20b52`), dotnet/sdk#57753 (**MERGED** 2026-12-30 `233f82041312`), dotnet/sdk#57618 closed superseded | Keep `scripts/sync-ridgraph.sh` byte-identical and do not delete workload/sdk mirrors yet; validate in-tree R2R/Crossgen2 on API26/22/containers before removing mirrors and stock-crossgen2 overlay. |
| OpenHarmony ICU backend (`libhmicuuc.z.so`/`libhmicui18n.z.so`, versioned symbols, `ICU_DATA`) | runtime `src/native/libs/System.Globalization.Native/{pal_icushim.c,CMakeLists.txt,configure.cmake}` | upstream-ready platform enablement | Minimal runtime-only patch MERGED upstream as dotnet/runtime#139493 (merge commit `926e92a13d`, 2026-12-18); review follow-up adds generic ICU probe + `DOTNET_ICU_VERSION_OVERRIDE` fallback. Fork PR branch `pr/ohos-icu-loader` deleted. See `2026-12-17-ohos-upstream-icu-pr.md` and `2026-12-18-ohos-icu-review-validation.md`. | Keep workload/SDK asset staging out of upstream; track any future upstream follow-ups separately. |
| NativeAOT BuildIntegration static crypto archive input and OpenHarmony direct-archive build mode | fork/downstream (permanent): runtime `Microsoft.NETCore.Native.Unix.targets` reusing the runtime-pack direct archive on OpenHarmony + fork `build-native.sh` / `System.Security.Cryptography.Native` direct OpenSSL build (`FEATURE_DISTRO_AGNOSTIC_SSL=0`, `_STATIC=0`, static OpenSSL/exclude-libs) + `StaticOpenSslCryptoArchive` matched-archive override, `FEATURE_DISTRO_AGNOSTIC_SSL_STATIC` explicit legacy split, `-linkstaticopenssl` compatibility switch | upstream generic path: dotnet/runtime#139498 (ILCompiler native sources for non-mobile ELF hosts, **MERGED** 2026-12-18 at `8208034bef8b`; fork PR branch deleted); downstream-only PR: dotnet/runtime#139497 (**CLOSED** 2026-12-20T07:30:06Z; reply `discussion_r4990385635`) | Retain direct-archive build config and fork-only runtime-pack reuse hook in fork; upstream OpenHarmony static linking uses #139498 generic `build-local.sh`; no upstream PR depends on #139497; use split `runtime.Microsoft.DotNet.ILCompiler.proj` on upstream sync; keep `NativeAotSupported=false` gate removal unblocked; Arcade removal PR **MERGED** as dotnet/arcade#17948 on 2026-12-27 at `2b0d61eb66f76dd74841d6e7a6449eed87cfdf30`. |
| Static OpenSSL 3.5.10 LTS + PIC security baseline | runtime build assets, workload `OpenHarmonyStaticOpenSsl*` aliases to `StaticOpenSslLinking`; SDK install selfsign | fork/product security decision | dotnet/dotnet-buildtools-prereqs-docker#1863 (blocked on mirror/rebuild); boundary decision in `2026-12-17-ohos-openssl-boundary-decision.md` | Upstream prereqs image publishes the static OpenSSL/PIC assets; workload aliases can then be reduced to documentation/deprecation. 11.x stays static; dynamic app-local is opt-in only after a confirmed trigger and maintainer/product decision. |
| Opt-in device X.509 / `PalTls` experiments | runtime `System.Security.Cryptography.Native/openharmony_x509.*`, `pal_x509.c`, `pal_tls.*` | fork-only, opt-in | No upstream PR; proposal tracked by `2026-12-11-ohos-x509-api20-optin-plan.md` and issue #132866 | Use the ICU-style boundary: runtime keeps only the generic internal loader/hook side; move platform X.509/TLS policy or retirement to the appropriate layer; no new fork-only public ABI. |
| Host sandbox environment and `APP_CONTEXT_BASE_DIRECTORY` contract | workload `src/OpenHarmonyHost/host_environment.*`, `openharmony_host.c`, `templates/OpenHarmonyAppContextInitializer.cs`, templates | platform layer (workload) | Follows upstream CoreLib host/app-context contract; dotnet/sdk#56733 decided these stay in workload | Migrates with the OpenHarmony workload to the OpenHarmony organization; no platform policy in runtime/sdk. |
| HAP packaging, signing, payload-in-libs, device-compat rewrite | workload `OpenHarmony.Hap.targets`, tasks, templates, scripts | platform layer (workload) | dotnet/sdk review #56732/#56733 | Stays workload-only; no HAP/signing/sandbox defaults in dotnet/sdk. |
| ICU asset transport/staging (API band 20 -> ICU72, 26 -> ICU74) | workload `OpenHarmony.Icu.targets`, `OpenHarmonyStageIcuAssets`, `scripts/sync-icu-assets.sh` (manifest-derived pack version), pack manifests; SDK `eng/ohos-install/build/sdk-icu-layout.py`, `build/pack-sdk.sh`, `verify-sdk-artifact.sh` | platform layer (workload + SDK distribution) | Runtime `Microsoft.NETCore.Runtime.ICU.Transport.*` pattern from dotnet-harmonyos | Replace pack-local assets with an official transport package/feed when available; keep SHA/ELF validation. SDK tarballs embed both `icu/<release>/` bands from the pinned workload bundle; installer profile picks the API band and exports `ICU_DATA`/`LD_LIBRARY_PATH`. |
| Template pack, generated `BundledVersions.targets`, `WorkloadDependencies.json`, minimum-API/restore/ILLink contracts, ownership clean, MTP device test host | workload `packs/Microsoft.OpenHarmony.Sdk/1.0.3` (and servicing pack copies), `packs/Microsoft.OpenHarmony.Templates`, `src/Microsoft.OpenHarmony.TestHost`, scripts | platform layer / workload normalization | dotnet/sdk#56732/#56733 generic parts remain upstream RFCs | Move to OpenHarmony-maintained workload feed; keep only generic RID/crossgen2/build enablement in sdk-ohos. |
| SDK install wrapper/profile defaults (TMPDIR, ICU band selection, `LD_LIBRARY_PATH`) and selfsign | sdk `eng/ohos-install/**` | fork/product distribution | No upstream: SDK tarball self-sign is OpenHarmony distribution policy | Remove wrapper legacy path when supported SDK releases are installed by default; keep install-time signing only in fork. |
| Regression gates for ICU artifact/profile/asset layout | sdk `.github/workflows/ohos-install-tests.yml`, `ohos-full-build.yml` (`verify-sdk-artifact.sh`), workload `.github/workflows/ohos-workload-selftest.yml` (`selftest-icu-assets.sh`, host ICU), workload device gate `test/icu-probe/run-device.sh` | upstream-ready/fork gates | Follows upstream CI hygiene; platform device gate stays workload-only | Remove a gate only when the upstream/transport/release pipeline covers the same contract; keep the device probe for API 20/26 real-target no-compat verification. |
| GSSAPI skip | runtime `#136194` merged skip; no `pal_gssapi_ohos_stub.c` on 12.0 | upstream | dotnet/runtime#136194 | 11.0.2 servicing exception only if still present; delete on next servicing rebase. |
| SignalR/Kestrel | upstream #70737 codeflow | upstream | dotnet/aspnetcore#70737 | No local duplicate port; drop backport if still present on 11.0.2 after official servicing. |
| OpenSSL 3.5.10 mirror | prereqs docker #1863 | blocked upstream infrastructure | dotnet/dotnet-buildtools-prereqs-docker#1863, dotnet/runtime#132866 | Merge after maintainer rebuild/digest; do not open a separate build-rootfs PR before reply. |

## Downstream-only Arcade unblock update (2026-12-20, #139497 closed; Arcade PR opened)

- `jkotas`'s #139497 review asked what remains to fix after `#139498` and why other build
  configurations should not reuse the runtime-pack archive. Reply posted at
  `https://github.com/dotnet/runtime/pull/139497#discussion_r4990385635` acknowledged
  `#139498` covers the generic `build-local.sh` correctness path and offered to close
  `#139497`, keeping the runtime-pack reuse fork-only.
- **`#139497` closed on 2026-12-20T07:30:06Z and is handled downstream/fork-only; it is no
  longer a blocker.** Upstream generic static linking uses merged `#139498`; fork permanently
  retains the direct-archive pack build configuration and
  `Microsoft.NETCore.Native.Unix.targets` runtime-pack archive reuse hook /
  `StaticOpenSslCryptoArchive` override.
- **Arcade unsupported-list removal PR opened:** `https://github.com/dotnet/arcade/pull/17948`
  on 2026-12-20 UTC (head `42f4020043f5443d80d60d657cce4fd19629ef0e`, base
  `5d88130fdd1a32c9d6bb3adb512a338301b24092`, 1 changed file / one-line removal).
- Updated `2026-12-19-ohos-arcade-unsupported-removal-pr-draft.md` so the PR body/checklist
  no longer cites `#139497` as a dependency; fork CI/clean-machine direct-archive results are
  explicitly labeled downstream-only, while upstream validation relies on merged prerequisites
  and `NativeAotSupported` property evaluation.
- Arcade branch refreshed and validated (2026-12-20 UTC): `dotnet/arcade@main` advanced to
  `5d88130fdd1a`; fork `main` fast-forwarded/pushed. Prepared branch
  `springmin/arcade@fix/nativeaot-openharmony-removal-upstream` merged current main into the
  original removal commit and is now `42f4020043f5443d80d60d657cce4fd19629ef0e` (parents
  `d2322583` + `5d88130f`; diff still only the one-line removal; props SHA-256
  `52b3c1289e99533b0c55786566b70302bd0018570ab1133e28a15fb4cc852b40`). Active fork
  `fix/nativeaot-openharmony-cross` merged main to `53d0803cc300` with the same one-line diff.
  MSBuild property matrix (18 cases): only OpenHarmony cases changed from empty to
  `NativeAotSupported=true`; all other OS/arch cases unchanged; assertions PASS. Four repos'
  gate-guard scripts PASS. Opening the upstream PR still requires explicit user confirmation;
  `#139424`, `dotnet/sdk#57618`, and `dotnet/dotnet-buildtools-prereqs-docker#1863` do not
  block this one-line removal.

## Local validation evidence (2026-12-17)

- Workload selftests before this batch: `selftest-host-environment.sh` (12),
  `selftest-host-icu.sh` (9), `selftest-nativeaot-wiring.sh` (31), `selftest-tasks.sh`
  (221 task checks), `selftest-packs.sh` (30), `selftest-hap-targets.sh` (138),
  `selftest-build-arkts-shell.sh` (223), `selftest-p1-contracts.sh` (62), plus make-kit/mode-kit
  selftests.
- Workload ICU asset sync: new `scripts/selftest-icu-assets.sh` (7 checks) passes on all three
  lines; assets now derive the active pack version from the manifest instead of a hard-coded
  `1.0.3`. New `test/icu-probe/run-device.sh` publishes a no-compat ICU probe HAP for API 20/26
  and asserts host preload + raw globalization output on a real target.
- SDK: new `eng/ohos-install/tests/test-sdk-icu-assets.sh` (31 checks) passes on the dev,
  11.0.102 and 11.0.101-r8 lines: manifest SHA/ELF validation, both-band layout/tarball staging,
  fail-closed tamper/missing checks, artifact invariant-removal gate, and profile/wrapper band
  selection. `test-packsplit-equivalence.sh` passes all 6 cases on the lines (including the new
  ICU stage step). 11.0.101-r8 also carries the missing `verify_static_crypto_shim` helper and
  the static OpenSSL 3.5.10 comment alignment.
- Runtime ICU loader compiled with the OpenHarmony NDK and validated against signed ICU 72.1
  (`OpenHarmony-v6.0.0.1-Release`, `icudt72l.dat`) and ICU 74.2
  (`OpenHarmony-v6.1-Release`, `icudt74l.dat`) assets: direct/preload probe `LoadICU=1`,
  `u_strlen=2`, `ucol_clone` succeeds on both bands (including `ucol_clone_74` without
  `ucol_safeClone_74`). Rebuilt host runtime E2E with invariant unset:
  `current=en-US invariant=False cultures=860 num=12.456,79 cur=1.234,50 € svCmp=1 tr=İ norm=é`;
  ICU 72 wrapper/run: `cultures=819`; bad/missing ICU data fails explicitly; explicit
  `DOTNET_SYSTEM_GLOBALIZATION_INVARIANT=1` is the only invariant path.
- Local released SDK `dotnet --info`, `dotnet build`, child env (`DOTNET_SYSTEM_GLOBALIZATION_INVARIANT`
  unset) and wrapper/`ICU_DATA` profile selection passed with the rebuilt coreclr and clean
  app-local ICU assets.
- Target HAP no-compat E2E (API 26 / HarmonyOS 7.0.0.130, HAD-W24/HAD-W32) passed with the
  rebuilt signed `libcoreclr.so` (`a67af9c3...`), rebuilt loader glib (`80de7b69...`) and clean
  manifest-staged ICU assets; no compat aliases were present. Primary ICU 74.2 gate (HAP
  `03619c1e...`): `GLOBPROBE current=zh-Hans-CN invariant=False cultures=860 ...` and
  `ICU probe API 26 OK`. ICU 72.1 band override on the same API 26 device (HAP `25bf13b5...`,
  `icudt72l.dat` only): `cultures=819` with full culture/date/number/currency/casing/
  normalization/IDN output. An API 20-target HAP is rejected by the API 26 device with
  `code:9568297` (older sdk version in device), so a physical API 20 device remains required for
  the full OS/API 20 matrix. See `2026-12-17-ohos-target-icu-e2e.md`.
- Local hdc recovery note: wireless-debugging port changed to `44041`; old `hdckey` failed with
  `DecryptPwd`/HUKS error. Replaced with a fresh hdc-generated key pair and connected over
  `127.0.0.1:44041` (old keys backed up as `~/.harmony/hdckey*.broken-20261217-212035`).
- 11.0.2 servicing candidates remain blocked on official runtime/aspnetcore 11.0.2 packs
  (expected 2027-01-12); `selftest-packs.sh` T9 retains the known-unpublished-pack baseline.
- [Historical 2026-12-17; #139493 has since **MERGED** 2026-12-18 at `926e92a13d`.] Upstream ICU PR dotnet/runtime#139493 was open (branch pushed to `springmin/runtime-ohos:pr/ohos-icu-loader`); mergeability was clean. Review follow-up `0f3e7a79928` keeps the generic ICU probe and `DOTNET_ICU_VERSION_OVERRIDE` as fallback; both review comments were answered. On API 26: HAP preloaded ICU 74.2 `cultures=860` / ICU 72.1 `cultures=819`, direct shell no-preload `860`/`819`, legacy-only fallback `860`, override=72 fallback `819`; native loader probe direct/preload `LoadICU=1`. See `2026-12-18-ohos-icu-review-validation.md`. Full SDK CLI redist rebuild/artifact verification passed in `ohos-full-build.yml` run `50200969199` (artifact `ohos-build-openharmony-arm64-50200969199`); local SDK source changes and offline artifact gates passed.
- NativeAOT candidate validation added (`scripts/test-ohos-aot-upstream-candidates.sh`): candidate 1 9/9 checks, candidate 2 7/7 checks (after #139498 review change: openharmony/linux/android/freebsd included; windows/osx/ios excluded), plus negative controls fail on the unmodified peer checkout. At the time, upstream PRs dotnet/runtime#139497 (`pr/ohos-aot-static-crypto-archive` @ `eee6ea716e7`, +4/-2) and dotnet/runtime#139498 (`pr/ohos-ilcompiler-native-sources` @ `0e6947532ce`, all-ELF-host condition applied from review) were OPEN and mergeable; later #139498 merged 2026-12-18 (`8208034bef8b`) and #139497 closed 2026-12-20 as downstream-only. See `2026-12-17-ohos-upstream-nativeaot-prs.md`.

## Closeout status (2026-12-18)

- Fork branches pushed: dev `feature/openharmony` (`c15f3c28114`), 11.0.2
  `release/ohos-11.0.2` (`15fa4f41c03`), r8 `release/ohos-11.0.1`
  (`9feb66c7411`), plus matching `feat/ohos-porting-upstream-aligned*` aliases.
  Upstream PRs #139493 (ICU fallback + override), #139497 (static crypto
  archive) and #139498 (all-ELF-host ILCompiler native sources) remain open
  awaiting review/CI; no new upstream PR was opened.
- Workload refresh for this batch: published ICU-carrying bundles
  `workload-1.0.14` (dev, SHA-256 `f6fd9c982c44a2f9984a236ae0c59b4bd699cd080a240c842c83d6c98a5eadd4`)
  and `workload-1.0.15` (r8, SHA-256
  `598727fa095e526582ea10ba0efd4ab48d888cdba3603bbb4e22a10a870758ce`),
  mirrored to `ohos-workload`; SDK dev/r8 pins updated. MTP device test host
  validated with `dotnet test` on API 26 (2/2 tests passed). The 11.0.2 bundle
  remains blocked on official .NET 11.0.2 runtime/aspnetcore packs.
- SDK validation full-build workflow run `50200969199` completed successfully
  for `release/ohos-11.0.101-r8` with `runtime_ref=release/ohos-11.0.1`,
  `aspnetcore_ref=release/ohos-11.0.1` and `upload_release=false` (build,
  OpenSSL runtime check and SDK ICU artifact gate all passed; artifact
  `ohos-build-openharmony-arm64-50200969199`).
- Naming audit follow-up: renamed fork-only internal `ohos_x509.*`/`OhosX509_*`/`OHOS_X509_INTERNAL` and the opt-in backend value `ohos` to `openharmony_x509.*`/`OpenHarmonyX509_*`/`OPENHARMONY_X509_INTERNAL` and `openharmony`; renamed CMake `OHOS_AOT_STATIC_OPENSSL` to `OPENHARMONY_AOT_STATIC_OPENSSL`, the ILCompiler asset env `OHOS_CXXRUNTIME_DIR` to `OPENHARMONY_CXXRUNTIME_DIR`, and the 11.0.1 GSSAPI stub `pal_gssapi_ohos_stub.c` to `pal_gssapi_openharmony_stub.c` where present. Existing release assets, workflow/script filenames and frozen compatibility env/ABI names keep their historical `ohos` spelling.

- Local cleanup & validation before Arcade unsupported-removal PR (2026-12-19 late):
  - Static audit: active runtime/sdk/aspnetcore/maui branches have no OpenHarmony-specific
    `NativeAotSupported=false` overrides or `-p:NativeAotSupported=false`; all four gate guards
    pass; 5-form props matrix returns `NativeAotSupported=true` (20/20 evaluation cases).
  - Workload (`ohos-workload`): active HAP targets no longer auto-map the staged archive from
    `OpenHarmonyStaticOpenSslDir` to `StaticOpenSslCryptoArchive`; runtime-pack direct archive is
    used by default with explicit override left optional. Selftests: wiring 45/45, HAP 138/0/1,
    12-workload 31/31, lint-packs 111/18; pack-local-workload rebuilt Sdk 1.0.7.
  - SDK (`sdk-ohos`): `fetch-nativeaot-packs.sh` and `build-ohos-all.sh` archive verifiers
    accept valid 12+ direct archive (0 `local_*`, undefined OpenSSL >0; real fixture 569) or
    legacy 11.x shim (>=5 `local_*`; real fixture 5), reject malformed/mixed; clean-machine
    matrix rewritten for direct archive + static OpenSSL 3.5.10. Tests: fetch resolution 29/29,
    clean-machine-plan, ilc-arch, gate-guard, packsplit 6/6 PASS; docs updated.
  - Local simulated new-feed clean-machine matrix PASS (`/tmp/opencode/clean-nativeaot-redesign`):
    patched runtime feed with direct archive `a9d2370b...` + new AOT targets, temporary workload
    bundle `8bc7a23b...`; standard SDK tarball `4e2bec92...`; restored AOT archive direct (no
    `opensslshim.c.o`); fresh/clean/no-op binary 6,265,184 B with `NEEDED` only `libc.so` and
    `OpenSSL 3.5.10`, SHA `ae95a0a5...`; changed-source + override `9c6536bd...`.
  - Upstream readiness conclusion: `#139424` / `dotnet/sdk#57618` are non-blocking R2R/Crossgen2
    alignment PRs (OpenHarmony already recognized by merged #137328 / sdk#56732; no
    `NativeAotSupported.props` impact). Arcade one-line removal PR was initially gated on `#139497`
    maintainer feedback/merge; `#139497` was closed on 2026-12-20T07:30:06Z and no longer
    gates it; the updated Arcade PR was opened as `https://github.com/dotnet/arcade/pull/17948`
    (draft updated in `2026-12-19-ohos-arcade-unsupported-removal-pr-draft.md`;
    #1863/#139424/sdk#57618 are non-blocking).
  - Full CI chain rerun (2026-12-19 late): runtime `allpacks`+consumer E2E run
    `50489877861` SUCCESS (head `38a3ae5766`, feed artifact `17311880564`, 215,615,666 B,
    digest `459e625d...`; direct archive member SHA-256 `8dad27d357...`, no shim, 569
    undefined OpenSSL symbols); workload bundle uploaded to fork prerelease
    `ci-openharmony-workload-12-r5` (`openharmony-workload-1.0.19.tar.gz`, 54,814,500 B,
    SHA-256 `8bc7a23b...`); SDK standard full build run `50494228448` SUCCESS (head
    `23ac965cf2`; SDK `dotnet-sdk-12.0.100-openharmony-arm64.tar.gz` 196,410,592 B, SHA-256
    `a3c2506155...`, 4858 entries, shim 5,105,656 B OpenSSL 3.5.10; artifact `17312975765`,
    195,565,824 B, digest `5cec20e3...`); fresh-artifact local clean-machine matrix PASS in
    `/tmp/opencode/clean-nativeaot-ci-final` (fresh/clean/no-op `67e802bd...`, changed
    `4c447b50...`, override `3f1e89c0...`, all 6,265,184 B AArch64, NEEDED only libc.so,
    OpenSSL 3.5.10 static; restored pack `.a` direct).
    Note: earlier first runtime run `50488098004` failed only because
    `extra_props=/p:ApiCompatValidateAssemblies=false` was omitted; rerun with it succeeded.
  - Pre-submission preparation (2026-12-19 late, no upstream PR opened): Arcade branch
    `springmin/arcade@fix/nativeaot-openharmony-removal-upstream` (`d2322583044d`, parent
    current upstream main `4ce75c14`) verified to be the single-line removal; PR title/body
    and submission checklist drafted in
    `2026-12-19-ohos-arcade-unsupported-removal-pr-draft.md`. SDK standard full-build
    workflow defaults pinned to workload `ci-openharmony-workload-12-r5`
    (`8bc7a23b...`), `buildid=20261219.3`; clean-machine workflow description updated for the
    runtime-pack direct archive.

- NativeAOT crypto archive redesign (2026-12-19, local-only per jkotas #139497 review):
  - runtime `feature/openharmony` `ba87efd5e8f4ad518bafe7d85b84575bec2ebb7f` makes OpenHarmony
    shared and static `System.Security.Cryptography.Native` targets share `objlib` with
    `FEATURE_DISTRO_AGNOSTIC_SSL=0` (matching regular CoreCLR); no `objlib_static` is built by
    default. `FEATURE_DISTRO_AGNOSTIC_SSL_STATIC` stays in the fork only as an explicit legacy
    split knob; `-aotstaticopenssl` / `OPENHARMONY_AOT_STATIC_OPENSSL` are removed.
    `build-native.sh` sets both SSL mode values to 0 and `CMAKE_STATIC_LIB_LINK=1` for
    OpenHarmony; `-linkstaticopenssl` remains a compatibility switch with the same direct mode.
    `StaticOpenSslLinking=true` on OpenHarmony links the runtime-pack
    `libSystem.Security.Cryptography.Native.OpenSsl.a` and skips `build-local.sh`;
    `StaticOpenSslCryptoArchive` remains a fork-only override for a separately matched archive.
  - local `pr/ohos-aot-static-crypto-archive` `c47a26c39bb70a9c32013ed026b49908c432dd59` preserves
    original commit `eee6ea716e7` and adds the upstream-ready follow-up (net +8/-2 in
    `Microsoft.NETCore.Native.Unix.targets`, no new property, no `FEATURE_DISTRO_AGNOSTIC_SSL_STATIC`).
    Pushed to the fork and updated the existing #139497 branch to remote commit
    `8f2db71594bcf578c9cb27de33690916ac9d4a42` (tree-identical to local `c47a26c39bb`); also
    pushed `feature/openharmony`; no upstream base modification, rebase, merge, or new PR.
  - validation: `scripts/test-ohos-aot-upstream-candidates.sh --candidate 1` 15/15 fork,
    11/11 upstream PR worktree; fork `--candidate all` 17/17. Local OpenHarmony native rebuild
    with `scripts/build-ohos-aot-static-openssl.sh` produced direct archive SHA-256
    `a9d2370bf9027d51b31f6cbbedd58833ec4a8f05a08eabf59ed0712a3d5ec37b` (1,071,596 B, byte-equal
    to the pre-redesign direct archive; no shim member, 569 undefined OpenSSL symbols), shared
    `.so` 5,105,472 B with `NEEDED` only `libc.so` and `OpenSSL 3.5.10`; CMake cache has both
    `FEATURE_DISTRO_AGNOSTIC_SSL*=0`, no `objlib_static`, no `OPENHARMONY_AOT_STATIC_OPENSSL`.
    Gate-probe workflow updated to link pinned OpenSSL 3.5.10 static libs and assert the
    NativeAOT pack archive has no `opensslshim.c.o` (not run remotely for this local task).
  - downstream follow-up (not yet rebuilt/published): existing runtime feed / workload
    1.0.19/r4 artifacts retain the old shim archive evidence; a future feed built from this
    branch produces a direct NativeAOT archive, so the workload/SDK default AOT path must supply
    matching static OpenSSL libraries (its static layout already does) and update the old
    `verify_nativeaot_shim` checks that currently require the dlopen shim.

- Workload bundles `workload-1.0.14` (dev) and `workload-1.0.15` (r8) were
  repacked on 2026-12-18: SHA-256 values are now `f6fd9c982c44a2f9984a236ae0c59b4bd699cd080a240c842c83d6c98a5eadd4` and
  `598727fa095e526582ea10ba0efd4ab48d888cdba3603bbb4e22a10a870758ce`, mirrored to `ohos-workload`, and `workload-latest` points at the
  rebuilt 1.0.15. The repack includes the `openharmonysdk` dependency key,
  API 20-26 target-platform support with the API 23 ICU/platform band boundary,
  shared API band props, and the generic SDK ICU profile lookup.

- Workload bundles `workload-1.0.14` (dev) and `workload-1.0.15` (r8) were repacked a second
  time on 2026-12-18: SHA-256 values are now
  `7ab6509383d7a674136fb34907c776a0c1113fca13a63deae6e83a62a56a613b` and
  `dffe64364074f5c8e65226e7052b8d634bbd995e698e4be87f4a782c61ecb113` (`workload-latest`
  refreshed to 1.0.15). The bundles carry the xUnit v3 4.0.4 / MTP 2.5.3 test host, adapter
  and `ohostest` template, glibc-safe host ICU helper, synced preview.28 shell/abc templates,
  A7 launch-guard expectation update and refreshed sdk-ohos RID-graph sync pin; workload CI
  (`ohos-workload-selftest`, `ridgraph-sync`, `interaction-regression`, `host-export-contract`,
  `pixel-regression`, `p0-gate`, `markdownlint`) is green on master and the branch aliases.

- Upstream follow-up (2026-12-18): dotnet/runtime#139493 (ICU loader) **merged** at
  `926e92a13d47807e03999ebb83708296c782cea3`; fork PR branch `pr/ohos-icu-loader` removed.
  #139498 updated to `72339346ccb` (`TargetsMobile` exclusion per jkotas review; offline
  candidate validation 7/7 with OpenHarmony/Linux/FreeBSD yes and
  Android/Windows/OSX/iOS no); #139497 reviewer question answered with the OpenHarmony
  workload `OpenHarmony.Hap.targets` property mapping. Docker prereqs #1863 remains
  blocked on the upstream `openssl-3.5.10.tar.gz` mirror (still 404 on 2026-12-18).
- Arcade #17907 review reply (2026-12-18): answered jkotas that dotnet/runtime#139497 and
  #139498 are actively enabling NativeAOT on OpenHarmony and that #17907 only guards
  cross-build shapes that do not set `TargetOS=openharmony`; offered to drop the extra
  checks and rely on `TargetOS` alone if maintainers prefer closing the workaround.

- Fork progress (2026-12-18/19): runtime `fix/nativeaot-gate-p0` now formalizes OpenHarmony split/untrimmed tool publish and deterministic NDK `libc++_shared.so` injection (removing `OPENHARMONY_CXXRUNTIME_DIR`); adds clean local-feed consumer PublishAot E2E probe (run `50408930780` **SUCCESS**: `hello` aarch64 ELF, NEEDED only `libc.so`, 0 warnings/errors; feed artifact `17277428662`) and native arm64-host probe (`ubuntu-24.04-arm` run `50405117997` **SUCCESS** for Subsets/OSArch + Unix.targets props; full arm64 native build blocked by `native-linux-x64`-only OpenHarmony SDK). Downstream gate-removal prep committed on `aspnetcore-ohos` (`d0dd8796`), `maui-ohos` (`d29b19af`), and `sdk-ohos` (`36e624cd`); vendored Arcade props still await final removal PR, and downstream E2E awaits a published 12.0 runtime feed.
- Full-build validation (2026-12-18): `sdk-ohos` run `50229413714` (`release/ohos-11.0.101-r8`,
  runtime/aspnetcore `release/ohos-11.0.1`, `skip_sdk=false`, `upload_release=false`) completed
  **success** with the repacked `workload-1.0.15` pin (`dffe6436...`); the runtime OpenSSL pin
  check and SDK ICU/invariant artifact gate passed (`sdk-artifact: PASS`), producing artifact
  `ohos-build-openharmony-arm64-50229413714` (528,358,256 bytes, SHA-256
  `841f64e6393e7282f58154b974b7e1494a2284cac6449f05ceea4d3f788faf54`).

- Upstream review follow-up (2026-12-18, later): dotnet/runtime#139498 **merged** at
  `8208034bef8bd7ab4e3f759798ee1ebac8d94be5` (fork PR branch `pr/ohos-ilcompiler-native-sources`
  deleted). On #139497, jkotas asked about OpenHarmony's shared `.so` vs the static archive;
  clarified that the shipped `.so` is built with `FEATURE_DISTRO_AGNOSTIC_SSL=0` and statically
  embeds OpenSSL (`--exclude-libs,ALL`), while the NativeAOT pack also carries a dlopen-shim `.a`
  (`FEATURE_DISTRO_AGNOSTIC_SSL_STATIC=1`); the direct archive for `StaticOpenSslLinking=true`
  must match the app's static `libssl.a`/`libcrypto.a` and is supplied by the workload through
  `StaticOpenSslCryptoArchive`/`StaticSslLibs`. [Historical 2026-12-18: #139497 was then OPEN
  awaiting review/CI (red checks were unrelated Helix failures); it was later closed on
  2026-12-20 as downstream-only.] On Arcade #17907, jkotas confirmed
  openharmony should be removed from the unsupported list entirely once NativeAOT works;
  **#17907 was closed** on 2026-12-18 so it does not extend the denylist beyond #17723.

- Downstream E2E + arm64 host analysis (2026-12-19): used runtime feed artifact `17277428662` in fork probe branch `ci/downstream-e2e`.
  - aspnetcore-ohos run `50420812260` **SUCCESS**: after fixing `eng/ohos/build-openharmony.sh` with `-p:IncludeComponentsWebAssets=false` (commit `0540fae46ae8`), built `Microsoft.AspNetCore.App.Runtime.openharmony-arm64.12.0.0-dev.nupkg` (4,616,635 B) and `aspnetcore-runtime-12.0.0-dev-openharmony-arm64.tar.gz` (22,390,086 B) with 0 warnings/errors; bundled tools AOT required workload-style static OpenSSL direct archive (`build-ohos-aot-static-openssl.sh` + `StaticOpenSslLinking=true`), then produced aarch64 `libaspnetcoretools.so` (15,723,896 B, NEEDED only `libc.so`).
  - sdk-ohos: `dotnet-aot` props show `PublishAot=true`/RID `openharmony-arm64` while layout `_ShouldPublishDotnetAot=false`; stock bootstrap SDK restore fails `NETSDK1203`, harness-simulated sdk-ohos Known* lists restore succeeds resolving `runtime.openharmony-arm64.Microsoft.DotNet.ILCompiler/12.0.0-dev`.
  - maui-ohos HostApp props show `NativeAotSupported=true`/`PublishAot=true`/`net12.0-openharmony`, but actual restore blocked `NETSDK1139` (no 12.0 OpenHarmony workload published yet).
  - Native OpenHarmony aarch64 host: local `ohos-sdk-native 26.0.0.38` toolchain works with `OHOS_NDK_HOME=$OHOS_SDK_ROOT` (native CMake hello built/ran), but full native build is not directly feasible: no .NET 12 OpenHarmony SDK (`global.json` needs 12.0.100-alpha.1.26557.102; `dotnet.sh` fails `OS name could not be detected: UName = HarmonyOS`), local sysroot lacks static OpenSSL/ICU, new unsigned ELF execution is blocked by host policy, legacy host quirks (seccomp `/m:1`, static-graph restore, csc watchdog, low free RAM) remain, and runtime-ohos has no registered/online runner. See plan §4.2 for details.
- Minimal 12.0 SDK build + device verification (2026-12-19): fork probe `sdk-12-build` (run `50426751904`, artifact `minimal-sdk-12-e2e` id `17284965332`) built `dotnet-sdk-12.0.100-openharmony-arm64.tar.gz` (196,464,337 B, SHA-256 `299a8ba0eb2705147e5804cd96f31aff1acf51bcacd4765f8f89b3fd4472fc1d`) from runtime feed `17277428662` + aspnetcore 12.0 pack, 0 warnings/0 errors, with both ICU bands staged and `.codesign` signature sections; published to fork scratch release `ci-minimal-sdk-12`. On-device (HarmonyOS 7.0.0.130/API 26): with `LD_LIBRARY_PATH`/`ICU_DATA` pointing at bundled ICU 74.2, `dotnet --version`=12.0.100, `--info` Host 12.0.0-dev/RID openharmony-arm64, `dotnet new console` + JIT build/run OK, self-contained publish OK, and NativeAOT publish/run OK (`hello` AArch64 ELF 1.5 MB, NEEDED only `libc.so`, exit 0, `isNativeAot=True`, cultures=860) after self-signing unsigned NuGet host tools (`ilc` etc.) with device `selfsign` and passing `-p:CompressSymbols=false` (NDK lld lacks zlib); raw `dotnet` without bundled ICU env hits system ICU symbol gap (`ucol_closeElements_74`), so 12.0 workload/SDK should supply CLI ICU env assets/wrapper. Crypto AOT still needs workload static OpenSSL direct archive (SHA256 stops at default shim requiring libssl.so.3/libcrypto.so.3). See plan §4.3.
- 12.0 workload bundle + MAUI HostApp gate (2026-12-19 afternoon): `ohos-workload` fork branch `feature/openharmony-12` (layout `969f3f9521ad`, docs `d39c4b2151d6`) adds 12.0.100 manifest + Sdk 1.0.5/Ref-Runtime 1.0.1/Templates 1.0.4; Sdk 1.0.5 fixes: add `openharmony-arm64` to platforms, default unversioned `net12.0-openharmony` TargetPlatformVersion=20.0, net12 KnownFrameworkReference, template nullable/CA2255, BuildContracts warning condition, NativeAOT default `CompressSymbols=false`, and `_OpenHarmonyCodesignIlcTools` auto-signing ILCompiler tools on OpenHarmony hosts. Published probe assets on fork prerelease `springmin/ohos-workload@ci-openharmony-workload-12`: `openharmony-workload-1.0.16.tar.gz` (54,870,287 B, SHA-256 `8d19ec588da42559af200d25221f7fb50ad871b0eb91d2b3e71db11a747773ce`) and `ohos-aot-static-openssl-11.0.1-3.5.10-pic.tar.gz` (3,995,475 B, SHA-256 `47adb1cb01b21e4559354ff4976ea61c270a98ee23adf4a2638e09fca5d40b6d`). Installed into minimal SDK on device (`openharmony 1.0.16/12.0.100`); fresh-cache workload AOT publish succeeded with only `PublishAot=true` (automatic tool signing + CompressSymbols default; `libhello-aot2.so` AArch64, NEEDED libc.so, `.codesign`); `dotnet-ohos` ICU wrapper verified selecting ICU 74.2 on API 26 without manual env. `maui-ohos` fork probe branch `ci/hostapp-12-aot-probe` (remote `bdc7721596df`, local `0e00bb2f60`) patches Maps Standard fallback, TabbedPage guard, minimal OpenHarmony BlazorWebViewHandler partial, generic PlatformImage for OPENHARMONY, and removes 56 obsolete XamlCompilation attributes; HostApp restore (12 projects) and Release build succeeded (2m10s, 11 MB DLL), and real NativeAOT publish (`-f net12.0-openharmony -r openharmony-arm64`, static OpenSSL direct archive) returned 0 producing 1.1 MB AArch64 `libControls.TestCases.HostApp.so` (NEEDED libc.so, `.codesign`) + 4.2 MB `.dbg` (no `openharmony_app_main` entry point yet so rooted surface minimal; pipeline gate only). Probe caveats: use explicit `NUGET_PACKAGES` matching restore, `Features=`/`MemorySafetyRulesVersion=1`/`TreatWarningsAsErrors=false` for net12 MAUI source, `.buildtasks` assembled from cached 11.0.10 packages + fresh source-gens, Resizetizer restore still pending package persistence. See plan §4.4.
- API 20/23/26 container userland validation (2026-12-19, adopted from sibling session): QEMU 11.1.4 aarch64 TCG -> Alpine 7.3.9 -> Podman 6.2.1 -> `ghcr.io/hqzing/dockerharmony:{6.0,6.1,7.0}` (arm64) with minimal SDK 12 (`Microsoft.OpenHarmony.Sdk 1.0.5` / manifest 1.0.16) proved native ICU loader `LoadICU=1` direct/preload and self-contained CLI globalization with `cultures=819` on API 20 + ICU 72.1 and `cultures=860` on API 23/26 + ICU 74.2 (crossover followed injected ICU libs; no compat aliases; no app-local ICU staged). MSBuild evaluation confirmed the API 23 boundary (20-22 -> ICU 72.1/platform 20.0/target API 60000020, 23+ -> ICU 74.2/platform 26.0/target API 60101024). Raw evidence `qemu-alpine-podman/matrix/RESULTS.md`; summary `docs/plans/2026-12-19-ohos-dockerharmony-api-matrix.md`; recorded in `2026-12-17-ohos-target-icu-e2e.md`. Physical API 20 HAP/ArkUI device matrix remains required (API 20-target HAP rejected on API 26 device `code:9568297`).
- 12.0 workload 1.0.18 / HostApp 根化 AOT-HAP / 12.0 静态 OpenSSL / sdk-ohos restore 收口（2026-12-19 晚）：`ohos-workload` fork `feature/openharmony-12` 远端 `a42a3d9e55002cfcacef45802939df273b1cb0a7`（manifest 1.0.18、Sdk pack 1.0.7、Ref/Runtime 1.0.2 net12.0、runtime/aspnetcore 12.0.0-dev、Templates 1.0.4）修复 `RuntimePackLabels=NativeAOT` 泄漏到 `Microsoft.OpenHarmony`（限定到 `Microsoft.NETCore.App`，`selftest-nativeaot-wiring.sh` 43 checks 回归断言），四个 TestHost 工程按 `OpenHarmonyTargetFramework` 构建 net12.0 TestHost 并随 Sdk 1.0.7 发布（真机 `--help` 可运行），同步 1.0.6/1.0.7 RID graph 并补 12.0.100 AspNetCore metadata；新增 `selftest-12-workload.sh`（31/31），`selftest-icu-assets.sh` 支持 `SDK_BAND=12.0.100`（11/12 各 7/7），`lint-packs.sh` 111 文件/18 pack，selftest workflow 覆盖 12.0。fork prerelease `springmin/ohos-workload@ci-openharmony-workload-12-r3` 发布 `openharmony-workload-1.0.18.tar.gz`（54,860,282 B，SHA-256 `178495df7f208113a110441e98d943ff86364919a3c47ba5dc509f59039b07f6`）、`SHA256SUMS`、`ohos-aot-static-openssl-12.0.0-3.5.10-pic.tar.gz`（4,010,732 B，SHA-256 `c9cc0bcded3a06dab0570a4561b05dc51c370a1f333b17ebf417850c25d2dd83`）；最小 12 SDK 安装 1.0.18（卸载 1.0.6，`openharmony 1.0.18/12.0.100`）后 `net12.0-openharmony` restore/build 0 warning/0 error。静态 OpenSSL 3.5.10 LTS 由固定源码 tarball（SHA-256 `809c7302...`）以 `shared no-tests -fPIC` 重建（`OPENSSL_PIC`，禁止 `no-shared`），runtime 12 脚本 `OUT_CONFIG=net12.0-openharmony-aotstatic-arm64` 生成 direct archive `a9d2370b...`（无 shim，395 个 OpenSSL 符号全部解析；`libssl.a` `b9e7c2ad...`、`libcrypto.a` `2ca8e074...`）；独立 rooted crypto AOT 探针（`SHA256.HashData`）链接产出 `libcrypto-aot-final.so` 6,097,248 B SHA-256 `d8e89cc4053a6594633897e4f4b895b44d214b631f6bb0c84ec09110141f1877`（AArch64，`.codesign`，NEEDED 仅 `libc.so`，无 OpenSSL 未解析符号），静态 OpenSSL 默认策略不变。`maui-ohos` fork `ci/hostapp-12-aot-probe` 远端 commit `239b766cbe524791423e142dace828d5e62df277`（本地 `e89fb2ecd...`）新增 `UseOpenHarmony()`、`OPENHARMONY_AOT` 与导出 `openharmony_app_main` 的 `OpenHarmonyAotEntry.cs`；根化 NativeAOT 产出 34 MB `libControls.TestCases.HostApp.so`（导出 `openharmony_app_main@@V1.0`、`.codesign`、NEEDED 仅 `libc.so`；IL 告警仅 1 条 `IL2037`，`IL2026/IL3050/IL3051` 为 0）；最终 HAP 打包（Sdk 1.0.7 + 12.0 静态资产，API 20 band/ICU 72.1，unsigned）产出 `Controls.TestCases.HostApp-unsigned.hap`（83,790,724 B，SHA-256 `692862d4c2cab611e6a7f61f18f21f85588b77373c209a56ffc33483e7d55e9f`；40 entries、libs 27 files/app `.so` 35,019,120 B、UI shell 647,256 B、ICU 72.1、`runtime-mode.txt=aot`、dotnet.zip 20 entries、无 CoreCLR/hostfxr；SDK debug profile/UDID 本地签名 verify-app 通过，未安装）；`sdk-ohos` 完整 `sdk.slnx` restore（minimal 12 SDK + workload 1.0.18 + `TargetOS/TargetArchitecture/TargetRid=openharmony-arm64` + `NativeAotSupported=true`）：首次因 net10 工具项目 `NETSDK1084`（minimal SDK net10 `KnownAppHostPack` 不含 OpenHarmony RID）失败，最终加 `-p:UseAppHost=false` + `MicrosoftNETCoreAppRuntimePackageVersion`/`MicrosoftNETCoreAppHostPackageVersion`/`MicrosoftAspNetCoreAppRuntimePackageVersion=12.0.0-dev` + 本地 folder feed（含 minimal SDK 派生 probe 包与 Windows runtime/aspnetcoretools restore-only stubs）**通过**（rc=0，196/196 工程，0 error/0 warning，35s；`dotnet-aot` 解析 `runtime.openharmony-arm64.Microsoft.DotNet.ILCompiler 12.0.0-dev` 与 NativeAOT runtime pack）；全程未新开上游 PR、未重定基/合并上游 PR、未创建 `-ohos` tag；Arcade unsupported gate 删除见下条。
- Arcade unsupported gate 删除与 vendored props 同步（2026-12-19 晚，用户明确确认后）：`arcade` fork `fix/nativeaot-openharmony-cross`（本地 `166574d9a` / 远端 `d840f77b60d2f5bbdfa32e5d631d4714f3e51149`）从 `eng/common/native/NativeAotSupported.props` 删除 OpenHarmony 拒绝条目（`TargetOS != openharmony`、`TargetsOpenHarmony != true`、`TargetRid`/`PortableTargetRid`/`RuntimeIdentifier` 前缀检查），当时未开上游 PR（后续 2026-12-20 已提交 `dotnet/arcade#17948`）；vendored props 同步到 `runtime-ohos` `feature/openharmony`（本地 `c0a6b872ec7` / 远端 `911947c9bf...`）与 `fix/nativeaot-gate-p0`（本地 `d6b73cb51a9` / 远端 `b77b7ab440...`）、`sdk-ohos` `feature/openharmony`（本地 `9c679f3271` / 远端 `32b6e10605...`）、`aspnetcore-ohos` `feature/openharmony`（本地 `13e0de6991` / 远端 `a74e6b0b34...`）、`maui-ohos` `feature/openharmony`（本地 `2a3417fb3c` / 远端 `a5c9105395...`）与 `ci/hostapp-12-aot-probe`（本地 `9d44661382` / 远端 `00bc0c0a21...`；保留 maui 的 `browser`/`wasm` 合法差异）；minimal 12 SDK MSBuild 属性矩阵验证 OpenHarmony 各输入（`TargetOS=openharmony`、`TargetsOpenHarmony=true`、`TargetRid`/`PortableTargetRid`/`RuntimeIdentifier=openharmony-arm64`）均返回 `NativeAotSupported=true`，`haiku`/`s390x` 仍拒绝，maui 仍拒绝 `browser`/`wasm`；`sdk-ohos` `sdk.slnx` restore 在去掉 `-p:NativeAotSupported=true` 后仍通过（rc=0，0 error/0 warning，26s）。release/service 分支与上游 dotnet/arcade 未动，未新开上游 PR/未重定基/未合并。
- 用户确认后的本地缺口补齐（2026-12-19 晚；physical API 20 HAP/ArkUI/Ability 矩阵按指示暂缓）：`runtime-ohos feature/openharmony`（本地 `de2c8fe74a2` / 远端 `411a51bb8e6a...`）合入 `fix/nativeaot-gate-p0` 全部 source/workflow 修复并保留 net12 静态 OpenSSL 脚本，gate probe/arm64-host probe 移除显式 `/p:NativeAotSupported=true`；arm64 host probe run `50448869569` success。同步补齐分支漂移：`runtime release/ohos-11.0.1`（本地 `9773b882e80` / 远端 `538b5b604470...`）、`sdk release/ohos-11.0.101-r8`（本地 `4e91beb7f3` / 远端 `d8a8d715eee0...`，删除本地 false override）、`dotnet-buildtools-prereqs-docker fix/openharmony-notice-mirror`（本地 `c3f78c2d` / 远端 `47a5e076634b...`）同步 Arcade props；sdk AGENTS/NATIVE-AOT 文档更新 `dotnet-aot` 布局限制说明；历史 main/PR 与 11.0.2/rtm 冻结分支按计划保持。`ohos-workload` 跟踪 net12 runtime pack 小型元数据（本地 `de7b549` / 远端 `63f257b4c2b5...`）修复 fresh-checkout selftest，CI run `50448941822` success。`maui-ohos` feature/probe 补齐 net12 memory-safety（native `MemorySafetyRulesVersion=2`、115 个 `safe partial` LibraryImport、`OpenHarmonyInterop`、BlazorWebView pragma）与 Resizetizer restore/build，HostApp build 0 warn/0 err（2m11s）且仅用 `_UseNativeAot=true`（无 probe feature/gate/warnings flags）完成 rooted NativeAOT/HAP publish（`libControls...so` 34,892,144 B，HAP stage validation OK 28 libs files/mode=aot/payloadInLibs=True/icu=True，HAP 155 MB 含 `.so.dbg` SHA-256 `b5ad3c8946...`，IL 仅 1 条 `IL2037`）。`aspnetcore-ohos feature/openharmony`（本地 `a2f6456996` / 远端 `451d48bda154...`）将 bundled tools RID 收紧为 `openharmony-arm64`。runtime post-gate standard bootstrap 全部通过（components `50451245413`、allpacks+consumer E2E `50451250260`、cdac `50451252507`、toolstests `50451254728`、standard `50451239860`；无显式 NativeAotSupported override）；aspnetcore downstream run `50454335904` success（shared framework build、bundled tools AOT publish、NativeAOT test app props eval）；workload selftest run `50448941822` success。
- 真正删除收口与分支策略（2026-12-19 深夜）：活跃规范分支为 runtime/sdk/aspnetcore/maui `feature/openharmony`、ohos-workload `feature/openharmony-12`（均已删除 OpenHarmony 专用 `NativeAotSupported=false` 并同步 vendored Arcade props）；未来从这些分支切出的新功能/版本/服务分支必须继承相同标准，四仓均已加入 `ohos-nativeaot-gate-guard.yml` + `check-nativeaot-gate-removal.sh`（绿跑 runtime `50459741833`、sdk `50459748639`、aspnetcore `50459740869`、maui feature `50459827226`/probe `50459743098`）。冻结历史/服务分支 `runtime release/ohos-11.0.2`、`sdk release/ohos-11.0.102`、`aspnetcore release/ohos-11.0.2`、`maui release/ohos-rtm` 与旧 main/PR 快照不重写历史；11.0.2 等官方 packs（2027-01-12）后再按标准重跑。发布 tag 统一 `v<version>-openharmony`，不新建 `-ohos` tag。上游 `arcade` 已准备 upstream-ready 单行删除分支 `fix/nativeaot-openharmony-removal-upstream`（`d2322583044d...`，基于上游 main `4ce75c...`，未开 PR）；#139493/#139498 已合入，#139497/#139424/#sdk57618/#1863 仍待上游。runtime `feature/openharmony` 探针改为 CI 源码构建 OpenSSL 3.5.10 LTS（run `50458083777` allpacks success，feed artifact id `17298627485`），并通过 fork-only `ci/evidence-proxy`（run `50461292589`）镜像到 `springmin/runtime-ohos@ci-evidence-3510` 的 `runtime-feed-allpacks.tar.gz`（215,582,139 B，SHA-256 `16b7b2e66e236a515e28c2d6d593ffea9372bdeb9e8fe7b754a5bc043634d7ba`）；workflow commit `6aaa4583...` 断言 runtime pack shim 为 3.5.10。`ohos-workload` r4 `ci-openharmony-workload-12-r4` 发布 `openharmony-workload-1.0.19.tar.gz`（54,814,014 B，SHA-256 `82f6dd5e2e34d2189161808065abca1c20892eae1fe18910c1220d3ad79dd300`，runtime pack 来自 feed run `50458083777` 且 shim 3.5.10，本地 commit `21cfe12...`），selftests 31/31 + 43/43 通过；clean-machine NativeAOT 矩阵脚本在隔离空缓存下以 1.0.19+3.5.10 feed/静态资产 PASS（新增已安装 runtime pack shim 3.5.10 断言；fresh/clean/no-op 同 hash，changed-source 不同，static 3.5.10 linked，switch-shim 回 shim）。`sdk-ohos` 新增标准产品流水线 `build-ohos-standard.sh`（runtime feed → aspnetcore 仓库根目录构建 → pack-sdk，注入 RID graph、materialize-host-resolver-packs.py 用固定官方 Windows runtime pack `12.0.0-alpha.1.26618.118` 真实 hostfxr 重版本、`OPENSSL_VERSION=3.5.10`）、`build-ohos-all.sh` 对 .NET >=12 硬拒绝手工包重组、`ohos-standard-full-build.yml`（workflow id `460134442`，校验 feed 与 SDK shim 3.5.10，默认 pin 1.0.19/r4）与 clean-machine workflow/脚本；aspnetcore `feature/openharmony`（远端 `9edc5705...`）修复 bundled tools 只在 OpenHarmony 目标构建时追加 `openharmony-arm64` RID；downstream run `50463285655` aspnetcore job success（shared framework 0 warn/0 err，nupkg 4.5 MB/tarball 22 MB；bundled tools 静态 OpenSSL fallback 产出 `libaspnetcoretools.so` 15,723,896 B ELF 183 NEEDED 仅 libc.so；`NativeAotTestApp` publish rc=0，ELF 36,078,160 B NEEDED 仅 libc.so；artifact `downstream-e2e-aspnetcore` id `17300057006` 70,303,196 B）。PackageConsumer E2E 已修复 Tools RID 引起的 NU1102、MSBuild 分号、Blazor Web 资产开关、NativeAOT 开关与 xUnit v3 runner 参数，并通过 workflow 注入 `CustomAfterMicrosoftCommonTargets` workaround 绕过预览 SDK 的 PackageConsumer.App ResolvePackageAssets 异常（aspnetcore 产品树保持干净，远端 `bae3a2f7...`）；package-only run `50473017681` SUCCESS（全仓 restore + Components.Testing 构建 + NativeAOT PackageConsumer publish 0 warning/0 error，xUnit v3 117 tests / 0 failed / 0 skipped，artifact `17304336027`）。Windows 官方 source packs 已镜像到 fork prerelease `springmin/sdk-ohos@ci-winruntime-packs-12-alpha-26618`（3 个 nupkg，SHA-256 与 materialize-host-resolver-packs.py BASES 一致，另附 SHA256SUMS）供标准构建从 GitHub release 快速获取；标准 workflow 同时从 r8 release 固定下载 prebuilt selfsign-linux-x64（SHA-256 `3bd85677...`）到 `work/selfsign`；标准完整产品构建 run `50477051146` SUCCESS（job `155750691894`；Stage2 aspnetcore 0 warn/0 err；Stage4 SDK redist 4m51s；最终 `dotnet-sdk-12.0.100-openharmony-arm64.tar.gz` ~188 MiB，SHA-256 `4e2bec921e32e5970f845685bb3ab699e1a1057b984dbda844835d8f7f3d78e6`，4858 entries、SDK shim 5,105,656 B OpenSSL 3.5.10；artifact `ohos-standard-full-build` id `17305418756` 195,554,863 B 经 `ci/evidence-proxy` run `50478090657` 镜像到 `springmin/runtime-ohos@ci-standard-sdk-12-3510/standard-sdk-12-3510.tar.gz` 195,385,609 B SHA-256 `f7825ba8a8e141474d8e0fd0d0bb81816db392be2e447c6674b0a86335717796`）；修复 `materialize-host-resolver-packs.py` 输出包名大小写（`Microsoft.NETCore.App.Runtime.win-*.12.0.0-dev.nupkg`）与标准脚本资产 HTTP server EXIT 清理；最终新 SDK clean-machine 重跑 **PASS**：输入新标准 SDK tarball（196,418,393 B，SHA-256 `4e2bec921e32e5970f845685bb3ab699e1a1057b984dbda844835d8f7f3d78e6`）、workload 1.0.19（`82f6dd5e...`）、3.5.10 runtime feed（11 entries）与 12.0.0-3.5.10-pic 静态资产；隔离空缓存安装后 runtime pack shim 为 3.5.10，fresh/clean/no-op `libcleanprobe.so` 均 `fd0aae4d...`（AArch64 1,395,040 B NEEDED 仅 libc.so），changed-source `a42447da...`，static `a9a5c38d...`（6,265,184 B，OpenSSL 3.5.10 statically linked），switch-shim 回到 `a42447da...`（summary `/tmp/opencode/clean-nativeaot-sdk-final/run/logs/summary.txt`）。至此 runtime→aspnetcore→SDK 标准产品构建、ASP.NET Core 实际 E2E（shared framework/tools/NativeAotTestApp/PackageConsumer 117 tests 0 failed 0 skipped）、新 SDK clean-machine 矩阵全部闭环；物理 API 20 HAP/ArkUI/Ability 矩阵按用户指示暂缓；未开新上游 PR/未重定基/未合并上游 PR/未创建 `-ohos` tag。

## 2026-12-22 status update (supersedes the stale parts above)

- r8/1.0.22 (Sdk 1.0.9, API 22 host dlsym fix) is published as
  `springmin/ohos-workload@ci-openharmony-workload-12-r8` (`openharmony-workload-1.0.22.tar.gz`
  54,831,369 B, SHA-256 `0aa27cf2b483ecc8ec508c5c1448ae809031046745ee0652b32fc4a5a7dd7221` +
  `SHA256SUMS`), validated on API22/API26; SDK standard workflow pin/defaults switched to r8
  (commit `1b0678d9e1`) and standard full build run `50960686167` completed **success** on
  2026-12-22 (SDK tarball SHA-256 `ce5187c5a856c575c7cba46e80596113b33d584c6d38057a3001f3ba03e370b6`,
  4,650 entries, artifact id `17506727307`); r7/1.0.21 remains an immutable historical prerelease.
- tzdata/TZDIR done (API26 real device + API20/23/26 containers); CA/trust done
  (API26/API22 devices + containers, run `50788219650`); API26 sorted-chain opt-in done
  (`shim-ohos-check` run `50787662331`); PlatformImage P1 + EXIF/benchmark done with 16
  host tests + `openharmony-platformimage.yml` run `50934402137` success; Maps/Blazor/
  PlatformImage HostApp product smoke passed API26/API22.
- API22 phone (`DEL-AL20`, `OpenHarmony-6.0.2.130`) passed API20-22 band HostApp smoke,
  ICU 72.1 (`cultures=819`) and trust `app`/`both`; physical API20/API23 and API21/24/25
  coverage remain open (API22 does not replace API20/23).
- Upstream `#17948` CI 10/10 green awaiting review; `#139424`/`sdk#57618` open with
  unrelated CI failures; `#1863` mirror still 404; official 12.0 assets/pin flip and
  11.0.2 official packs (expected 2027-01-12) remain pending; no upstream PR/branch/tag
  modified and frozen branches untouched. See `2026-12-22-ohos-longterm-platform-schedule.md`
  for the long-term platform roadmap.

## 2026-12-29 upstream closeout update

- `dotnet/arcade#17948` **merged** 2026-12-27T22:42:57Z by `jkotas` at
  `2b0d61eb66f76dd74841d6e7a6449eed87cfdf30`. Merged
  `eng/common/native/NativeAotSupported.props` SHA-256 is
  `52b3c1289e99533b0c55786566b70302bd0018570ab1133e28a15fb4cc852b40`, matching the vendored
  files in runtime-ohos (`feature/openharmony`, `feasibility/openharmony-x64-20261224`,
  `fix/nativeaot-gate-p0`), sdk-ohos (`feature/openharmony`) and aspnetcore-ohos
  (`feature/openharmony`); maui-ohos keeps its documented `browser`/`wasm` difference
  (`d845e169...`). No further `eng/common` content sync was needed for this file.
  `sh scripts/check-arcade-removal-rollout.sh` passed **11 PASS / 0 FAIL**; frozen
  11.0.2/service branches untouched.
- `dotnet/runtime#139424` and `dotnet/sdk#57618` remain open but moved toward `am11`'s
  replacement design (no hardcoded OS list; `Crossgen2TargetOS`/RID derivation): open PRs
  `dotnet/arcade#17963`, `dotnet/sdk#57753`, `dotnet/runtime#139965`; `jkotas` endorsed the
  direction. `#57618` also has a 2026-12-29 Copilot review comment-only fix + overlap note.
  Wait for maintainer decision before any upstream action; do not rewrite branches.
- `dotnet/dotnet-buildtools-prereqs-docker#1863` unchanged/blocked; external
  `openssl-3.5.10.tar.gz` mirror still 404 on 2026-12-29. `dotnet/runtime#132866` 2026-12-29
  status update posted after explicit user confirmation:
  `https://github.com/dotnet/runtime/issues/132866#issuecomment-8169913300`.
  `dotnet/maui#42384` remains open awaiting API board; `duckdb#27882/#27884` remain open with
  stale-bot warnings/review blockers. No upstream branch/tag/history was modified.

## 2026-12-31 cloud API 20/23 physical-device validation

- Release-gate decision (2026-12-31): a cloud physical device with AGC Cloud Debug logs/screenshots
  and signed HAP SHA-256 hashes is accepted as physical-device validation.
- AGC Cloud Debugging run used registered app `mauidemo.dotnet.springmin.com` signed with the
  `maui demo` debug certificate/profile (`maui demo profDebug.p7b`, valid to 2027-12-22) on
  API 20 Pura 80 Ultra (`LMU-AL10 6.0.0.107`, `OpenHarmony-6.0.0.107`, Kernel 1.11.0) and
  API 23 Pura 80 Ultra (`OpenHarmony-6.1.0.115`, Kernel 1.12.0) / nova 14 Pro (`MIA-AL00`,
  HarmonyOS 6.1.0.117). HostApp AOT product smoke+benchmark passed both bands
  (`image/maps/blazor/draw` all true, PlatformImage benchmark `overall=ok`, AOT `.so` NEEDED
  only `libc.so`); ICU 72.1 (`cultures=819`) and ICU 74.2 (`cultures=860`) passed; TZDIR
  `Europe/Berlin` offsets and 419 zones passed; trust/TLS `app`/`both` passed custom-root
  positive and self/expired/wrong-host negative cases (API 23 `both` used
  `/system/etc/security/certificates` and public HTTPS returned 200; API 20 image has no
  app-visible system CA directory so `both` degrades to app CA as designed); L7 baseline
  181/246 R2R vs in-tree 101/246 R2R, 4-run Main→present medians 451.0→459.5 ms (+1.9%) API 20
  and 501.0→506.5 ms (+1.1%) API 23 (all `canvas presented`, no crash, within 5% bound).
- Results doc: `runtime-ohos/docs/plans/2026-12-31-ohos-api20-api23-device-results.md`; signed
  and unsigned HAP hashes: `haps-final.json` / `SIGNED-HAPS.sha256`. Evidence archive (logs,
  screenshots, parsed results, probes/scripts and preserved final signed HAPs):
  `runtime-ohos/artifacts/evidence/cloud-api20-api23-20261231/cloud-api20-api23-evidence-20261231.tar.gz`
  (SHA-256 `c87414bab10c5175b350e8faaddea6c526ba2e1ef7048d1dee49d8fcbf55591d`).
- Cloud app list cleanup: 10 old/failed `mauidemo.dotnet.springmin.com` cards removed, 12 final
  test cards retained; unrelated `com.flectar.mail` card untouched. All cloud sessions released;
  remaining quota 339 minutes.
- Scope boundary: full interactive Controls UI/Appium, local hdc deeplink/a11y/clipboard/
  permissions/persistence/soak matrices and `hello-web`/MTP/Kestrel HTTP tests were not exposed
  by the Cloud Console and remain unmeasured (existing API 22/26/container/CI evidence remains).
  API 21/24/25 remain configuration-only. No tracked source or frozen release branch was changed;
  RID graph mirrors and `stock-crossgen2` overlay remain until official 11.0.2 packs (expected
  2027-01-12) and formal revalidation.
- Read-only upstream snapshot (2026-12-31): `dotnet/arcade#17948` merged 2026-12-27;
  `dotnet/runtime#139424`/`#139965` and `dotnet/arcade#17963` merged 2026-12-29;
  `dotnet/sdk#57753` merged 2026-12-30; `dotnet/sdk#57618` closed unmerged (superseded).
  `dotnet/dotnet-buildtools-prereqs-docker#1863` still open; maintainer 2026-12-29 comment says
  `netcorenativeassets` changes/uploads are paused over the holiday season. `dotnet/runtime#132866`
  open with the 2026-12-30 status update posted; `dotnet/maui#42384` open awaiting the API board.
  Official tags `v11.0.2`, `v11.0.102` and `v11.0.2-openharmony` return 404 as of 2026-12-31.
  No upstream PR/branch/tag/comment was modified in this pass.

## 2026-12-31 local PC/phone extended validation

- Ran extended tests on the local PC device (`127.0.0.1:44041`, HAD-W32 / HAD-W24
  `7.0.0.136`, `OpenHarmony-7.0.0.130`, API 26) and local phone (`5NC0225C10037279`,
  DEL-AL20, `OpenHarmony-6.0.2.130`, API 22) using externally signed
  `mauidemo.dotnet.springmin.com` HAPs with the registered `maui demo` debug profile bound to
  both UDIDs.
- Host PC: PlatformImage host tests **16/16**, prebuilt `maui-platform-verify` headless
  suite **PASS** (`checks=827 total=829 floor=809 assert=True`; fresh rebuild with local SDK
  11.0.101 blocked by preview `updated-memory-safety-rules` compiler support), Blazor ArkWeb
  host path tests **43/0**, a11y offline model **6**, and workload host selftests
  (host-a11y-table/clipboard/trust/status/environment/ICU/window-bridge, a11y-client,
  clipboard-acl-accept) **all PASS**.
- API 26 local PC device: HostApp AOT product smoke+benchmark **PASS** (`image/maps/blazor/
  draw` true, benchmark `overall=ok`); hello-web JIT full ASP.NET Core round **PASS**
  (HTTP/1.1, h2c HTTP/2, HTTPS ALPN HTTP/2, HTTP/3, `/exec`, MVC, Razor, Blazor render,
  SignalR WebSocket, WebSocket `/ws`, DataProtection/cookie persistence across restart);
  Blazor A/B default/no-CSP **PASS both** (`BLZ_BOOT`+`BLZ_RENDERED`+counter count 1);
  dynamic slots **PASS** (`web slot create=2 destroy=1`; current sample A/B/C only);
  a11y self-check probe **PASS** with `accessibilityStatus: 4 (custom node attached but
  provider refused)` and `accessibilityNodeCount: 72`; deeplink hot `delivered=1`
  (cold `delivered=0`); 1-minute soak **PASS** (PID stable, RSS 305844→309380 kB, no new
  fault).
- API 22 local phone: HostApp AOT product smoke+benchmark **PASS**; hello-web JIT full round
  **PASS** via hdc fport (same HTTP/2/HTTP/3/SignalR/Blazor/auth/DataProtection checks);
  dynamic slots **PASS by explicit coordinates** (`create=2 destroy=1`, `[maui-capacity]`
  restore/replay markers; device-round green-button heuristic misclassified on 1080×2444);
  a11y self-check probe **PASS** with status 4 / nodeCount 72; deeplink hot `delivered=1`
  (cold `delivered=0`); 1-minute soak **PASS** (PID stable, no new fault); **Blazor A/B
  FAILED** for default and no-CSP at render because API 22 ArkWeb lacks .NET 11 WASM
  exception handling (`WebAssembly.compile(): invalid value type 'exn'`, needs
  `--experimental-wasm-exnref`); `BLZ_BOOT` succeeds, CSP is not the cause.
- Remaining local gaps: full Controls gallery/Appium suite, device clipboard ACL read
  (debug profile has no `ohos.permission.READ_PASTEBOARD`), restricted-permission grant/deny
  matrix, MTP device test host, and soak >1 minute. Test HAPs were uninstalled afterwards;
  only pre-existing unrelated `com.flectar.mail*` packages remain on the local devices.
- Results doc: `runtime-ohos/docs/plans/2026-12-31-ohos-local-pc-phone-test-results.md`;
  raw evidence directory `/tmp/opencode/local-device-tests-20261231/`. No tracked source or
  frozen release branch was changed.

## 2026-12-31 local follow-up: Appium/Controls, permissions, MTP, soak, ACL

- Installed Appium `3.9.1` and locally built `zhihu/appium-harmonyos-driver` `1.0.1` in an
  isolated `APPIUM_HOME`; verified sessions/source/screenshot/click/gesture/inputText and native
  permission dialog clicks on both local devices. Driver `harmonyos@1.0.1` running on
  `127.0.0.1:4723`; MAUI a11y provider remains status 4 so controls were driven by coordinates.
- Controls gallery smoke via HostApp cloud-signed HAPs: opened 15/16 required pages plus
  AbsoluteLayout on both API 26 PC and API 22 phone; CheckBox/Switch toggles, Slider drag,
  DatePicker/TimePicker pickers, Picker dropdown (API 26), ScrollView scroll and API 22 WebView
  content passed; observed failures/limitations: Entry text input caused API 22
  `APP_INPUT_BLOCK` kill and API 26 Not Responding dialog; HostApp AOT gallery row labels blank
  (rows still tappable); TableView has no gallery entry; API 26 WebView surface blank.
- Permission matrix probe (`test/perm-probe` copy, signed with `maui demo`): API 26 camera and
  location grant dialogs allowed and returned Granted; API 22 camera and location deny dialogs
  returned Denied; geocode returned 0 placemarks (even after location grant); Map
  `TryOpenAsync=False`; Notifications request Denied with no dialog and shell errors
  `Cannot read property ... of undefined` for `isNotificationEnabledSync` /
  `requestEnableNotification` / `publish` (`notificationManager` undefined); Push unavailable
  (no token API/entitlement). Details: `/tmp/opencode/local-device-tests-20261231/PERMISSION-MATRIX.md`.
- MTP device test host: xUnit v3 two-test HAP (SDK 12.0.100/workload 1.0.10,
  `net12.0-openharmony26.0`, externally signed) passed `dotnet test --no-build` **2/2** on API 26
  PC and **2/2** on API 22 phone.
- 5-minute soak (11 samples every 30 s): API 26 PC PID 20973 stable, RSS 303404→312052 kB
  (peak 315284), threads 64–73, no fault; API 22 phone PID 35869 stable, end RSS 238520 kB /
  threads 86, no fault (per-sample phone RSS unavailable because `awk` missing in sampler).
- API 22 Blazor WASM legacy-EH attempt (`WasmEnableExceptionHandling=false`,
  `WasmEnableSIMD=true`, clean publish/pack/sign) still failed: `BLZ_BOOT` ok, then runtime
  final-EH assert and `WebAssembly.compile(): invalid value type 'exn'`; `BLZ_RENDERED` absent.
- ACL: authenticated `connect-api-cli` via browser Huawei OAuth; `acl-eligible` listed
  `ohos.permission.READ_PASTEBOARD`; `acl-apply` with truthful reason returned `ret.code=0`;
  `acl-status` shows status 0 (`pending-review`), `acl-query` empty, browser console ACL page
  status **审核中** (updated 2026-12-31 15:17:34). Existing `maui demo prof` has both local
  UDIDs but no ACL; device clipboard ACL acceptance remains blocked pending review/new profile.
- Local test HAPs were uninstalled from both devices again; only pre-existing unrelated
  `com.flectar.mail*` packages remain. Evidence directory: `/tmp/opencode/local-device-tests-20261231/`
  (`appium-*`, `api2*-gallery*`, `PERMISSION-MATRIX.md`, `perm-probe/`, `mtp-device-test/`,
  `soak-extended/`, `blazor-legacyeh/`, `acl/`). No tracked source or frozen release branch
  was changed.

## 2027-01-01 x64 / KaihongOS 6.1 1.0.11 handoff regression (V0–V7 PASS)

- The synced 12.0 / `1.0.24` / Sdk `1.0.11` candidate (bundle `f8c5b334...`, Sdk nupkg
  `23eef502...`, x64 host `466297ea...`, arm64 host `44020cab...`, UI abc `0a72c956...`,
  headless abc `51ebc414...`, `INTERNET`+`GET_NETWORK_INFO`) was rebuilt and validated on the
  stock KaihongOS 6.1.2.00 x86_64/API 23 VMware VM using handoff
  `x64-regression-handoff-20270101.zip` (SHA256
  `ca8ae44d9b6f4da6c7b047f9d72ead6241bf7d7c58966f95a747c486aea317b5`; exact bundle, 27
  MAUI x64 slice DLLs, `libmsquic.so ff9d6417...`, probe source with documented 15-minute
  soak-wait patch, release-profile signing and target runner).
- Three release-profile-signed HAPs (`webfull`, `tlsdiag`, `maui`) passed
  `verify-x64-haps.py` and `verify-x64-kit.sh`; V0 PASS (exact host/abc/permissions/MAUI
  core DLL hashes, webfull `libmsquic.so`, tlsdiag UTC/Etc/UTC/Europe/Berlin tzdata).
- V1 PASS: `X64_HAP_TLS_DIAG_RESULT ok`, `cultures=860`, custom chain/TLS 1.3 pass,
  self/expired/wrong_host rejected, stock system `PartialChain`/`AuthenticationException`
  expected negative, CRL good/revoked, `zones=419`, Berlin `jan=01:00:00,jul=02:00:00`,
  `CREATEDUMP exit=255`, `PROCBLOCK dumpable_before=0`, `run_app exited: 0`.
- V2 PASS: webfull run1/run2 `passed=23 failed=0`, `dp-persist=ok(ok(new))` →
  `ok(ok(reused))`, `https-h3=ok(ok(http/3))`, `quic-loopback=ok(ok(loopback))`,
  `quic-kestrel=ok(ok(alpn=h3))`, diagnostics `quic=true,allowHttp3=true,isLinux=true,isOpenHarmony=true`.
- V3 PASS: MAUI `state=drawn`, `nodes=9`, `roles=button=1+group=5+text=2+textInput=1`,
  `announce=True`, `pixels:ok(fill=FF6B35FF,bg=FFFFFFFF)`, `display=1280x800@1.00`; system
  input `tapped`/`swiped:Left`/`button-clicked` and exact `entry-text:x64probe`; final
  `draws=16942`.
- V4 PASS: `[maui] accessibility provider status=1 (1=attached, ...)` and per-window action
  listener registered; webfull unaffected. V5 PASS: `subwindow-open:requested` →
  `subwindow-open:returned` → `subwindow:Failed:surface=:id=0:bounds=0x0:code=801`, guarded
  failure without crash. V6 PASS: 600 s post-input soak (601 s, `maui_pid=19092` alive,
  `draws` 2→16942), hilog 6751 lines with zero fatal/crash/ANR markers, capture JPEG/PNG
  1280x800 + layout (`x64hap-maui`, XComponent `[211,146][1068,645]`, TextInput `x64probe`)
  and result package complete.
- V7 PASS (optional supplemental probe): self-built release-profile-signed
  `x64hap-webview.hap` (SHA256
  `95a52c6ad97e16caecf3ac458d92f8afa630ba8280fd0f8ae998130128d44cb0`, same Sdk 1.0.11/host/
  UI abc/27 MAUI DLLs/`INTERNET`+`GET_NETWORK_INFO`) rendered offline `HtmlWebViewSource`
  (`V7-HTML-OK`/`V7_offline_HtmlWebViewSource`) and HTTPS `https://example.com/`
  (`Example_Domain`, `result=Success`, `final offline=ok;https=ok`); offline/online 1280x800
  images, layout Web content, a11y status=1 and 6709-line hilog with zero fatal markers.
- Evidence: updated external report
  `x64-1.0.11-regression-handoff-report.md` SHA256
  `fb95f363b512f320c16c3e13b35b37ab4c4f73b07db50723922501fc03aeb7e8`;
  V0–V6 result `x64-kit-results-20270101-175318.tar.gz` SHA256
  `81b9b9ef6262fc4556e9f9b1347714efddf9e5876ad82c83b722e50919033a8b`;
  V7 result `x64-v7-results-20270101.tar.gz` SHA256
  `f5d5b049c5390933207fc3981bb3c9c0fca0b85363264ffac9f88cd26f264343`; persistent archive
  `/storage/Users/currentUser/ohos-evidence/openharmony-workload-1.0.24-1.0.11-20270101/evidence/x64-handoff-20270101.tar.gz`
  SHA256 `fa917e927bfee0ffd0f33244900b3614708e7aa36db76eb6d571ddeb9c8d0a1a` (report,
  both result tars, extracted results and independent `VERIFICATION.md`).
- Notes: external tar did not include build-side provenance/HAP binaries, so V0/V7 HAP hashes
  are recorded from the report/build validation (V7 result tar includes DOM/screenshots/
  layout/status/hilog/bm-dump); V7 accessed `https://example.com/` via VM NAT outside the
  V0–V6 offline scope. Target missing `tr` caused a non-fatal origin-autodetect warning and
  fallback `(211,146)` (saved layout confirms exact origin and all inputs hit); platform
  `Ace SegmentButton getAccessibilityDescription` TypeError startup noise is pre-existing
  across all probes and unrelated to V5. Bounded x64 feasibility only, no x64 release/GA
  claim; official 11.0.2 packs remain expected 2027-01-12 and frozen/cleanup branches were
  not changed.

## 2027-01-01 x64 support preparation (API23 contract / asset set / merge set)

- `ohos-workload` `feature/openharmony-12` @ `8957b0c` (prep `ce8e9a6`, version bump
  `4cdc54d` `fix: bump 12.0 workload to 1.0.25 / Sdk 1.0.12 with x64 API23 guard`, then
  handoff/publish docs): active Sdk 1.0.12
  `OpenHarmony.MinApi.targets` fails closed for x64 API<23 (Sdk 1.0.11 restored as historical
  candidate; manifest/deps bumped 1.0.25 because workload install skips same-version pack
  replacement). Rebuilt local candidate bundle
  `openharmony-workload-1.0.25.tar.gz` (93,648,308 B, sha256
  `cc04d93dbf42ad62fb1992e1b75f78fec5b32e1a1223573332dc0917ac19d56a`) and Sdk 1.0.12 nupkg
  (47,877,616 B, sha256
  `eb2501143bddbb563cef3a2b00602fe7554ca6e3ee9e8a86a11a5cf44ed716c2`) archived at
  `/storage/Users/currentUser/ohos-workload-candidates/1.0.25-20270101-minapi/`;
  `verify-x64-workload-bundle.sh --require-x64` PASS, upgrade test 1.0.24/1.0.11 ->
  1.0.25/1.0.12 replaced Sdk 1.0.11 with 1.0.12, x64 `net12.0-openharmony22.0` build fails
  with the API23 guard error, x64 `net12.0-openharmony23.0` build passes 0 warnings/errors.
  x64 support matrix and platform-limit decisions added in
  `docs/openharmony-x64-support-matrix.md`; deterministic x64 asset set 2
  (`pack-x64-workload-assets.sh`, tarball sha256 `60fbd610...`, 18,153,454 B) published
  2027-01-01 as prerelease `springmin/runtime-ohos@ci-x64-workload-assets-2`
  (`https://github.com/springmin/runtime-ohos/releases/tag/ci-x64-workload-assets-2`; assets
  `ohos-x64-workload-assets-2.tar.gz` digest
  `sha256:60fbd610a33281efcfed47fee6069bb94f5688befcfa12019021a9b5d5578990` and
  `SHA256SUMS` digest `sha256:b906083653cff6d374ee828c11bad86b926c429515f406002a30bc685232cf14`)
  with fetcher pin/override support; `verify-x64-workload-bundle.sh` + bundle
  workflow clean-checkout x64 inputs (`sdk_band`, `x64_host_so_url`, `x64_runtime_nupkg_url`)
  and verification; durable V7 WebView probe in `test/x64-probes/webview/` + `--with-webview`
  + kit `webview` mode (public-network phase separate from offline `all`); local MAUI x64 pack
  deterministic nupkgs/`SHA256SUMS`/base-template provenance and synthetic fixture selftest.
  Offline selftests: 12.0 63/63, x64 probes 137/137, x64 bundle 40/40, MAUI pack 34/34;
  webview probe C# compiled with sdk12-x64-test2 workload (0 warnings/0 errors) and the full
  `--with-webview` build produced `x64hap-webview-unsigned.hap` 105,683,847 B with abc
  `0a72c956...` and payload-in-libs verified (local host build validation, not a device run).
- runtime-ohos focused merge prep: `feature/openharmony` @ `0ba80a4aa12` already matches
  feasibility for x64 code files (`3e6aa8b959c`, `04b86bc62b3`, `6de59b5d3b8`); local branch
  `prep/x64-focus-merge-20270101` @ `34287c3d404` = feature + cherry-pick `3c40df260f8`
  (workflow r9/1.0.23 pin), 1 file only, unmerged/unpushed; sdk-ohos has no x64 source delta;
  details in `2027-01-01-ohos-x64-focused-merge-set.md`. Frozen/prep/cleanup branches and
  release assets untouched.
- 2027-01-01 x86 VM regression handoff prepared for the 1.0.25/Sdk 1.0.12 candidate:
  `/storage/Users/currentUser/ohos-evidence/openharmony-workload-1.0.25-1.0.12-20270101/x64-regression-handoff-1.0.25.zip`
  (sha256 `9ff21909e4b22599ff397c11377d5bf5a8f015136278ab5a11d22852c0355306`, 130 files;
  copies in `Huawei Share/` and `Desktop/`). Package contains exact bundle
  `openharmony-workload-1.0.25.tar.gz`, MAUI libs, libmsquic, updated probe source including
  durable `webview/`, `scripts/build-x64-probes-1.0.12.sh`, updated `verify-x64-haps.py`
  (4 HAPs), `sign-hap-release.sh`, V0–V7 target driver (`run-x64-regression.sh` + kit scripts)
  and `README-HANDOFF.md`/`TEST-PLAN.md`. The bundled build script was validated locally end
  to end on a temp SDK copy (exact bundle/Sdk hashes, MinApi guard, API22 fail/API23 pass,
  four HAP builds, unsigned+release-sign verification, kit self-check); validation logs and
  provenance are archived beside the zip. `getent`/proxy DNS (`ghfast.top`, `github.com`)
  remains unreliable on this host, but direct GitHub HTTPS API/SSH works: pushed
  `ohos-workload feature/openharmony-12` @ `8957b0c`,
  `runtime-ohos feasibility/openharmony-x64-20261224` @ `e627454dcc6` (and
  `prep/x64-focus-merge-20270101` @ `34287c3d404`), and published
  `runtime-ohos@ci-x64-workload-assets-2` after explicit user confirmation. Direct curl
  download of the release asset was slow/connection-timeout on the device network; the
  release metadata and asset digest were verified via GitHub API (`gh release view`).

## 2027-01-02 x64 1.0.25 / Sdk 1.0.12 stock VM regression (V0–V7 PASS)

- Ran `x64-regression-handoff-1.0.25.zip` (sha256
  `9ff21909e4b22599ff397c11377d5bf5a8f015136278ab5a11d22852c0355306`) on stock
  KaihongOS 6.1.2.00 x86_64/API 23 VMware VM (`OpenHarmony-6.1.0.35`, kernel 6.6.101,
  `x86_64_system`) with exact candidate bundle
  `openharmony-workload-1.0.25.tar.gz` (`cc04d93d...`) / Sdk 1.0.12 nupkg (`eb250114...`).
  Report `x64-1.0.25-regression-report.md` sha256
  `a7565859531b81afe9b88aa40b1cb5789f7b8180235425cf25bde97cdeae0e4d`; result tar
  `x64-kit-results-20270102-064427.tar.gz` sha256
  `14e5a3617c8b1d114e6423c3de82de155d7b3d74013438c2f79ddd4e68462420` (2,739,638 B,
  69 tar entries / 61 regular files). Full submission ZIP
  `x64-1.0.25-regression-20270102.zip` sha256
  `07e64d0b89fef8a922276839b1ee63e9f890dcf111e5e4ff0b514858588bcf48` (399,349,062 B,
  96 zip entries, 85 extracted files) supplies the same report/result tar plus
  `x64-v7-1.0.25-screen.png` (sha256 `23ef4ab6...`, 1280x800 RGBA PNG; viewed: actual
  `x64hap-webview` example.com multilingual page), `regression-1.0.25-run.log`, and
  complete `build/` (provenance, build log, API22/23 logs, `dir-runtime-align.targets`,
  `x64-kit-1.0.25` + tar, handoff hash).
- V0 build-side+target-side + V1–V7 independently verified from raw data: Sdk nupkg
  host/abc hashes recomputed; API22 log exact `requires API 23 or later`, API23 log
  Build succeeded 0 warnings/0 errors; 4 signed HAP hashes match report/provenance/
  kit `SHA256SUMS`, kit tar matches extracted dir and kit scripts/docs match handoff,
  signed-HAP `verify-x64-haps.py` PASS; build log records 4 `verify-app success`;
  all 4 target installs succeeded and bm-dumps show `os_integration`/`release`;
  V1 TLS/TZ/CRL/TZDIR
  `zones=419` and createdump/`dumpable_before=0` boundary; V2 webfull twice
  `passed=23 failed=0` with `dp-persist` new→reused and HTTP/3/QUIC; V3 MAUI
  `state=drawn` (initial draws=6, final 14235), 9-node a11y roles, pixel `FF6B35FF`/
  `FFFFFFFF`, input `tapped`/`swiped:Left`/`button-clicked`/exact `entry-text:x64probe`;
  V4 a11y status=1 + per-window listener; V5 subwindow honest `code=801`; V6 601 s soak
  (PID 28622 alive), hilog 6906 lines / 0 fatal markers, three 1280x800 capture artifacts +
  layout; V7 durable WebView offline `V7-HTML-OK` / `V7_offline_HtmlWebViewSource` then
  HTTPS `https://example.com/` `Example_Domain` and `offline=ok;https=ok`.
- Independent verification archived at
  `/storage/Users/currentUser/ohos-evidence/openharmony-workload-1.0.25-1.0.12-20270101/evidence/x64-1.0.25-regression-20270102/`
  (`VERIFICATION.md`, report, result tar, extracted results, full ZIP under `full/` and
  complete extracted tree, `SHA256SUMS`); first partial submission tar
  `evidence/x64-1.0.25-regression-20270102.tar.gz` sha256
  `d0072554e6f97369796e5246da6479aa6a1022bc89a7471997befd7d9d20363e` kept as history.
- Deviations/limits: x86 build machine first hit NU1102 in the handoff build script API
  contract fixture on stock SDK runtime-pack metadata and reran with
  `DirectoryBuildTargetsPath` runtime alignment (candidate bundle/Sdk/probe/signing
  unchanged; supplied build log is the successful rerun, first failed log not provided;
  future handoff script should embed alignment targets); root-tap uiInput retried once
  before `tapped`; webfull console has QUIC teardown debug stacks while result is 23/23;
  local ARM64 `hap-sign-tool` 26.0.0.38 `verify-app` returns -106 extensionNum/
  merkleTreeExtension on these HAPs (tool compatibility; build-log verify-app success,
  target install success + release/os_integration bm-dumps and signed-HAP
  verify-x64-haps.py provide cross-evidence); hilog has 36 existing platform noise lines.
  V7 screenshot and build-side provenance/HAP/API logs are now independently verified
  from the full submission. Bounded x64 feasibility only; no x64 release/GA claim;
  release assets and frozen/cleanup branches untouched.


## 2027-01-02 x64 complete submission, future handoff fix, 11.0.2 checklist

- Complete x64 1.0.25 / Sdk 1.0.12 submission ZIP sha256
  `07e64d0b89fef8a922276839b1ee63e9f890dcf111e5e4ff0b514858588bcf48`
  (399,349,062 B, 96 entries, 85 files) archived under
  `.../evidence/x64-1.0.25-regression-20270102/full/` with complete extracted tree,
  updated `VERIFICATION.md`, nested `SHA256SUMS` (149 entries) and top-level `SHA256SUMS`
  (251 entries). Build-side Sdk host/abc recomputation, API22/23 logs, 4 signed HAP hashes,
  kit tar/dir equality, kit scripts/docs, signed-HAP `verify-x64-haps.py`, `verify-app
  success` build log, target install/release bm-dumps and V7 screenshot (`23ef4ab6...`,
  viewed actual example.com page) were independently checked. Evidence archive frozen
  complete: no further chasing of the first NU1102 failed log; delivered handoff ZIP
  `9ff21909...` unchanged. Local ARM64 `hap-sign-tool` `verify-app` -106 extension mismatch
  remains documented as tooling limitation.
- Future handoff build script fixed in `ohos-workload feature/openharmony-12` @ `b21d838`:
  repo copy `scripts/build-x64-probes-1.0.12.sh` embeds `Directory.Build.targets`
  (`KnownFrameworkReference` runtime-pack alignment identical to
  `test/x64-probes/Directory.Build.targets`) in the API22/API23 contract temp directory and
  unsets inherited `DirectoryBuildTargetsPath`; docs/README updated, `selftest-x64-probes.sh`
  expanded to 146/146, `selftest-12-workload.sh` 63/63, `selftest-repo-hygiene.sh` 25/25.
- Prepared `2027-01-02-ohos-11.0.2-release-checklist.md` (preparation only; official packs
  still absent, no pin changes): read-only branch hashes, preflight checks,
  `sdk-ohos/eng/ohos-install/versions.env` + `ohos-workload/scripts/selftest-packs.sh` T9/cut-kit
  mirror updates, candidate backport rules, 11.0.2 build/API20/23 cloud/API22/26/container
  gate, release/L7 gates. Recorded x64 merge/release order: official 11.0.2 formal
  build/validation -> L7 cleanup merge/revalidation -> runtime x64 focused merge
  `prep/x64-focus-merge-20270101` @ `34287c3d404` into `feature/openharmony` after user
  confirmation -> separate x64 workload release/tag decision (1.0.25/Sdk 1.0.12 unpublished,
  asset set 2 prerelease). No x64 merge into 11.0.2 branches. Frozen/cleanup branch hashes
  rechecked unchanged; no release/tag/upstream action.
- Fixed handoff script end-to-end rehearsal (2027-01-02): isolated SDK copy `12.0.100`,
  OHOS toolchain 26.0.0.38, full 506-entry tzdata extracted from archived x86 tlsdiag HAP,
  `DOTNET_SYSTEM_GLOBALIZATION_INVARIANT=1`; script `b21d838` ran 108 s: installed
  `openharmony 1.0.25/12.0.100` + Sdk 1.0.12; contract temp `Directory.Build.targets` sha
  `f3eb17b967ab...` equals x86 `build/dir-runtime-align.targets`; API22 fail/API23
  Build succeeded 0 warnings/0 errors (no NU1102); 4 HAPs built/signed/verified
  (`verify-x64-haps.py` PASS twice, 4 `verify-app success`), kit checksums and
  `verify-x64-kit.sh` PASS. Evidence
  `.../evidence/handoff-script-fix-validation-20270102/` (`VALIDATION.md`, log sha
  `2fb5b789...`, provenance `357a7e70...`, contract logs/targets, kit sums; `SHA256SUMS`
  verified, top archive `SHA256SUMS` 260 entries). Docs updated in `ohos-workload` @
  `79c7ce5`; delivered handoff ZIP `9ff21909...` unchanged.
- Added `2027-01-02-ohos-x64-release-gates.md` (medium-term gates): bare-metal/KVM,
  API26 generic x86_64 image, official/community x64 MAUI workload pack, and product
  acceptance of createdump/multi-window limitations. Read-only check 2027-01-02: local
  host HarmonyOS aarch64, no `/dev/kvm` (QEMU TCG only); no API26 generic image locally;
  `dotnet/maui#42384` open/0 comments; x64 remains bounded feasibility (no release/GA
  claim). No new device tests/downloads/external actions.

## 2027-01-02 KVM (WSL2 nested + Docker QEMU) x64 regression review

- Received and archived `x64-kvm-baremetal-kvm-20270102.zip` sha256
  `fdcb5455b6ad959d7017b4b1e5e749e33e7d18419a107aa0d4e57115adf97545`
  (29,320,736 B, 236 entries / 214 files; internal `SHA256SUMS` 213 entries pass) under
  `.../evidence/x64-kvm-6.1.2.00-20270102/` with `VERIFICATION.md`, original ZIP, complete
  extraction and `SHA256SUMS`.
- Environment independently checked from raw host capture: WSL2 Linux x86_64
  (`6.18.64.2-microsoft-standard-WSL2`, i7-12700H), `/dev/kvm`, `kvm_intel`/`kvm`,
  `nested=Y`, vmx 40; QEMU 10.0.13 Debian13 Docker with `--device /dev/kvm`,
  `-enable-kvm -machine q35 -cpu host -smp 4 -m 8192`, OVMF 4M, virtio, 1280x800 VNC,
  user-mode NAT. KVM acceleration real (not TCG), but not native Linux KVM host and not
  bare-metal. Official 6.1.2.00 ISO sha `cffc8420...` fresh-installed; 6.1.1.17 was old
  ISO `033d9fc7...` pre-trial; OTA failed.
- Main 6.1.2.00 round result tar sha `8bbf2845...`, log sha `6c9b0328...`:
  V0/V1/V2/V4/V5/V6/V7 PASS; **V3 strict FAIL** `entry-text:3x64probe` (layout text
  `3x64probe`, both KVM rounds; `uitest.log` No Error; root cause TBD; initial draws=2 is
  within `draws>=1`). V6 600 s soak epoch 601 s, PID 4723 alive, draws 15337, hilog 6178
  lines fatal 0, capture 1280x800 + layout, snapshot_display OK; V7 HTTPS PASS and
  screenshot sha `f379f13d...` viewed (example.com page). Pre-trial 6.1.1.17 V3 same
  failure, other V0–V7 PASS, hilog 6256/0; first locked-screen attempt log timeout/RC=1
  (no `10106102` text in log).
- Timing independently recalculated: VMware baseline 766 s; KVM 6.1.2.00 809 s (+43 s /
  +5.6%), 6.1.1.17 820 s (+54 s / +7.0%); 6.1.2.00 input step includes ~45 s exact-match
  wait; subtract-only 764 s (-0.3%) still not valid due V3 fail, different input scope,
  single run, `arm64-run`/Lean 100% CPU host background load, WSL2 nested+Docker, different
  install disks. Gate 1 (bare-metal/KVM timing/perf/soak) remains OPEN; bare-metal not
  run; need quiet native KVM + bare-metal rerun and investigate `3x64probe`.
- Docs updated: `ohos-workload/docs/openharmony-x64-kvm-6.1.2.00-validation.md`,
  support matrix, result template V3 acceptance (`draws>=1`), runtime release-gates doc,
  schedule §5l, ledger; no code/frozen-branch/11.0.2/handoff ZIP changes.
- V3 follow-up diagnostic prepared (2027-01-02): raw hilog shows
  `InputMethodAbility: textChange: text=3` before first physical `keyDown x` with no
  `keyDown 2003`; KVM Entry screen (277,509) is 23 px lower than VMware (277,486), after
  focus soft keyboard is visible; hypothesis to verify: `uitest inputText <x> <y>` click
  hits soft keyboard key `3`. Added `ohos-workload/docs/openharmony-x64-v3-entry-diagnostic.md`
  and target script `test/x64-probes/kit/diagnose-entry-input.sh` (`inputtext` vs `text`
  variants + keyboard screenshot/layout/hilog); selftest-x64-probes 150/150; docs commit
  `ohos-workload` `f145724`; no kit/system changes.

## 2027-01-02 KVM V3 entry diagnostic result (root cause confirmed)

- Received and archived `x64-v3-entry-diag-kvm-20270102.zip` sha256
  `28e92458d3235dbbf3179b1b7eead80d238309231d73aac49db02b47a2fa241b`
  (6,849,412 B, 66 entries; internal SHA256SUMS 61 entries pass) under
  `.../evidence/x64-v3-entry-diagnostic-20270102/` with `VERIFICATION.md`, original ZIP,
  complete extraction and SHA256SUMS.
- Raw results: same KVM 6.1.2.00/WSL2+Docker QEMU, official ISO `cffc8420...`, uitest
  6.0.2.3 (`a3b47a94...`), input devices unchanged. Default diagnostic window origin 211,146
  -> Entry (277,486): A `inputtext` tar sha `aa3fec9d...` and B `text` tar sha `6aed6aa1...`
  both exact `entry-text:x64probe` with layout TextInput `x64probe`; hilog begins with
  keyCode=2040 (x), no leading textChange=3. Raw `focus-keyboard.png` and annotated image
  viewed: soft keyboard key 3 bbox ~x=263..383, y=488..519; regression coordinate (277,509)
  is inside key 3; diagnostic coordinate (277,486) is above keys. Confirmed root cause:
  regression window 23 px lower -> `uitest inputText <x> <y>` coordinate click hit soft
  keyboard key 3 before key injection; `text` (focused injection) avoids coordinate click.
  Not MAUI product logic/ISO/IME/QEMU input-device regression. Residual: exact 23 px window
  shift trigger not reproduced in default-position diagnostic (default 211,146); original
  KVM V3 strict FAIL retained. Need clean full V0–V7 rerun using safe input path on quiet
  native KVM/bare-metal; gate 1 remains OPEN (perf/bare-metal too).
- Docs updated: `ohos-workload/docs/openharmony-x64-v3-entry-diagnostic.md`, KVM validation
  doc V3/root cause, support matrix, guide soft-keyboard caution; selftest 150/150;
  `ohos-workload` @ `8f190e6`; no code/kit/frozen/11.0.2/handoff-ZIP changes.

- Safe-input rerun prepared (2027-01-02): repo `ohos-workload/test/x64-probes/kit/run-x64-regression.sh`
  now uses focus click then `uiInput text x64probe` instead of coordinate `inputText <x> <y>`;
  selftest-x64-probes 153/153; overlay `x64-kvm-safe-input-rerun-20270102.zip` sha256
  `3aa07446f04b8563fa303679100ab827460ba0937650da6a9ef230e7e69e118e` (README + result
  template + overlay script/SHA256SUMS; applied to copy of archived kit verifies OK; HAPs
  unchanged; no old zip/evidence edits); `ohos-workload` @ `72bea31`. Gate 1 still OPEN
  pending quiet native KVM/bare-metal full V0–V7 rerun.


## 2027-01-02 KVM safe-input full V0–V7 rerun review

- Received/archived `x64-kvm-safe-input-1.0.25-20270102.zip` sha256
  `d2b015399d0d9835a32f0018891eeec29185e62a033700bc899f54ad1f05c141` (2,644,239 B,
  81 entries / 72 files; internal SHA256SUMS 70 entries pass) under
  `.../evidence/x64-kvm-safe-input-20270102/` with `VERIFICATION.md`, ZIP, complete
  extraction and SHA256SUMS.
- Result tar sha `26c8629597279d25bc6834579e67afc4080f3d6d024ad11ca90cb3b2d60d92fa`,
  log sha `4190cccc...`; extracted tree matches tar; overlay run script sha `54d36cf5...`
  matches handoff; verify-x64-kit output OK twice. Same WSL2 nested + Docker QEMU KVM,
  official ISO `cffc8420...`, origin 211,146/Entry 277,486; **V0–V7 all PASS**; V3 exact
  `entry-text:x64probe` via `uiInput text x64probe`, layout TextInput `x64probe`,
  `uitest.log` No Error, no 45 s wait; V1/V2/V4/V5/V6/V7 raw checks pass (V6 602 s soak,
  PID 4189 alive, draws 16671, hilog 6159 fatal 0, capture 1280x800+layout, snapshot_display
  OK; V7 offline+HTTPS PASS).
- Timing independently recalculated: 749 s vs VMware 766 s (-17 s/-2.2%, within suggested
  <=5%), stage 38/35/20/602/50 s. Caveats: WSL2 nested + Docker, host Lean `arm64-run`
  ~83% single core before run, after-run load 26.77, single run, no during-run host sample,
  no bare-metal. Gate 1: KVM functional/long-soak PASS; final performance/timing and
  bare-metal still OPEN. Original KVM V3 strict FAIL retained; old kit/HAP/handoff/frozen
  results unchanged. Docs `ohos-workload` @ `cf1775c` (new safe-input validation doc,
  support matrix, KVM validation/diagnostic docs, guide); runtime release-gates doc,
  schedule §5n, ledger updated.
