# x64 / KaihongOS Stage 1 local progress (2026-12-24)

**Branch:** `feasibility/openharmony-x64-20261224` (based on `feature/openharmony` `3831f51025c`)  
**Status:** x64 runtime packs + minimal SDK built and DockerHarmony amd64 container userland
probe green (run `51731667021`); x64 native host, x64 workload packs and a real API 23 x64 HAP
packaged/signed/verified locally (2026-12-25, `ohos-workload` `ba6e9fa`); signed HAP
installed/launched on the official KaihongOS 6.1.2.00 x86 image in a QEMU TCG VM (2026-12-26,
test-image-only timing accommodations; managed probe passed); **physical/KVM x86_64 and
release-grade stock-image validation still pending**; no release/support claim changes.
**Related:** `2026-12-24-ohos-x64-kaihongos-api-support-assessment.md`,
`2026-12-23-ohos-x64-and-upstream-ci-proposal.md`,
`2026-12-24-ohos-l9-l2-pr-ready-drafts.md`.

## What was executed

Local host: OpenHarmony arm64, 20 cores; OpenHarmony SDK native **26.0.0.38** at
`~/.harmonybrew/opt/ohos-sdk` (has `x86_64-linux-ohos` sysroot/libs and
`x86_64-unknown-linux-ohos-clang` wrappers). All x64 builds below are cross-built on the arm64
host and verified as ELF x86-64.

1. **Generalized OpenSSL static build script for x64**
   - `scripts/build-ohos-openssl-static.sh` now accepts `--arch arm64|x64` (default arm64),
     selects `x86_64-unknown-linux-ohos` / `linux-x86_64`, and pins `--libdir=lib`.
   - Built x64 OpenSSL **3.5.10 LTS + PIC** (`shared no-tests -fPIC`) into
     `/tmp/opencode/ohos-x64-assets/openssl`; static archives verified x86-64:
     - `libcrypto.a` sha256 `ae0e508b154e92848c3a081c8038fc702d76fea886fa64c77222dccaf10dbab4`
     - `libssl.a` sha256 `471fe561f53672eff952658267d792ceaf3fbe7e31d4bf5407471f0b28ea0b7e`
2. **Added ICU static build script for x64/arm64**
   - `scripts/build-ohos-icu-static.sh` builds host ICU tools (`--build` explicit for HarmonyOS
     hosts) then cross-builds static ICU **75.1** target libraries (`libicuuc.a`,
     `libicui18n.a`, `libicudata.a` etc.) for the selected arch.
   - Built x64 ICU assets into `/tmp/opencode/ohos-x64-assets/icu` (30M/9.3M/4.5M static libs);
     verified archive objects are x86-64.
3. **Built x64 direct NativeAOT crypto archive**
   - `scripts/build-ohos-aot-static-openssl.sh --arch x64 --openssl-dir ... --icu-dir ...`
     configured and built `System.Security.Cryptography.Native.OpenSsl-Static` for
     `net12.0-openharmony-x64` using the local x64 OpenSSL/ICU assets.
   - Staged `/tmp/opencode/ohos-x64-assets/aot-static`:
     - `libSystem.Security.Cryptography.Native.OpenSsl.a` sha256
       `903b1ef6c78ea61fc0cba5836e4c71e5c86098578d482c9943eaa71fe0a871aa`
     - no `opensslshim.c.o`; direct OpenSSL calls; `libssl.a`/`libcrypto.a` copied.
4. **Built x64 native libraries in the configured CMake tree**
   - Configured `artifacts/obj/native/net12.0-openharmony-aotstatic-x64` (OHOS_ARCH=x86_64).
   - `ninja` built x86-64 ELF shared libraries (each `NEEDED` only `libc.so`):
     - `System.Native/libSystem.Native.so` (sha256 `f761da24462020122596c837dae7ff281d3403858e1ecab1e1dff9c7c6674dd6`)
     - `System.Globalization.Native/libSystem.Globalization.Native.so` (sha256
       `10b786f47d8c2714be8e56084e2903dec08baca2478254373e915fef69d46454`)
     - `System.Security.Cryptography.Native/libSystem.Security.Cryptography.Native.OpenSsl.so`
       (sha256 `d3105f8a7f5e647b454a6b0aa600e7b9cb733bbb931e41182782f6e9cd1a2798`; contains
       `OpenSSL 3.5.10 1 Dec 2026`).

## Not yet done (next Stage 1 steps)

- Build x64 **CoreCLR/NativeAOT runtime packs** (`Microsoft.NETCore.App.Runtime.openharmony-x64`,
  `Microsoft.NETCore.App.Runtime.NativeAOT.openharmony-x64`, host/fxr/muxer/CLI) — this requires
  the full runtime build/pack pipeline on an x64 host or a supported cross-host flow; the local
  arm64 host currently only built native libs/assets.
- Package a minimal x64 SDK (dotnet muxer + hostfxr) and run `x64-managed-probe.sh` in
  DockerHarmony amd64; replace `X64_MANAGED_PENDING`.
- Obtain KaihongOS 6.1 x86 Public SDK/image/VM or physical target and validate API 23
  `x86_64_system`; record vendor permission/signing matrix.
- Keep changes on the feasibility branch until Stage 1 evidence is complete; no frozen branch or
  upstream change was touched.


## CI feasibility workflow (2026-12-25)

- Added `.github/workflows/ohos-x64-feasibility.yml` (also mirrored to
  `feature/openharmony` so it can be dispatched from the fork's default branch); it runs on the
  GitHub-hosted x64 prereqs container and:
  1. downloads OpenHarmony **6.1-Release Public SDK** (API 23) for the x64 toolchain/sysroot;
  2. builds x64 OpenSSL 3.5.10 LTS static PIC and x64 ICU 75.1 static assets;
  3. stages assets into the sysroot and runs
     `./build.sh clr+libs+packs -c Release -arch x64 -cross -os openharmony -bootstrap`
     with `DotNetBuildAllRuntimePacks=true` and `BuildHostTools=true`;
  4. uploads x64 shipping packs and logs as workflow artifacts.
- First run `51702468213` failed building OpenSSL on the image's SDK 6.0 x64 sysroot
  (`unable to find library -l:libunwind.a`); switching to the OpenHarmony 6.1 SDK fixed that.
- ICU script fix `f82894b20d6`: x64 target configure uses `x86_64-linux-musl` as host tuple so
  same-arch Ubuntu x64 hosts still detect cross-compiling instead of trying to execute OHOS
  binaries.
- Run `51703347051` (feasibility branch `f82894b20d6`): SDK install, x64 OpenSSL 3.5.10 PIC,
  x64 ICU 75.1 static and sysroot staging **passed**; the runtime build reached restore/native
  compilation and then failed at `ApiCompat.proj` restore because its `$(NetCoreAppCurrent)-
  $(TargetOS)` TFM became `net12.0-openharmony1.0` while `sfx-src.proj` uses the OpenHarmony
  linux-group TFM. Fix `9ca1fce6bc9` adds the `LibrariesOpenHarmonySfxTfm` override to
  `ApiCompat.proj`, `oob-src.proj`, `oob.proj`, `oob-trim.proj` and the DotNetApiDocs transport
  project.
- Follow-up run `51707462223` (head `9ca1fce6bc9`): all asset stages passed, then CoreCLR native
  compilation failed in `createdump` because `PAGE_SIZE` is not defined by the OpenHarmony x64
  musl headers and `memoryregion.h` only had the runtime-page-size fallback for non-x86 arches.
  Fix adds `defined(__x86_64__)` to the `CREATEDUMP_NEEDS_RUNTIME_PAGE_SIZE` fallback.
- Run `51709422335` (head `79fc87a8238`): asset stages and CoreCLR native compilation passed
  (including `createdump`); then `ILCompiler_publish` native link failed with undefined OpenSSL
  symbols from the direct crypto archive (`libSystem.Security.Cryptography.Native.OpenSsl.a`)
  because `StaticOpenSslLinking=true` was not set for the runtime-pack probe build. Workflow fix
  adds `/p:StaticOpenSslLinking=true`; next run should be checked before treating any x64
  runtime pack/CLI as available.


## 2026-12-25 x64 runtime pack success

- CI run **`51711864182`** (feasibility head `6e54b2e0ddb`, workflow with
  `/p:StaticOpenSslLinking=true`) completed **success** after 17m; all steps passed and
  `ohos-x64-feasibility-packs` artifact was uploaded.
- Downloaded artifacts (local: `/storage/Users/currentUser/ohos-x64-feasibility-51711864182`):
  - `Microsoft.NETCore.App.Runtime.openharmony-x64.12.0.0-dev.nupkg` (18M, sha256
    `15dec18e...8e523d`): x64 ELF `libcoreclr.so`, `libclrjit.so`, `libclrgc.so`,
    `libhostfxr.so`, `libhostpolicy.so`, `libmscordaccore/bi.so`,
    `libSystem.Native.so`, `libSystem.Globalization.Native.so`,
    `libSystem.Security.Cryptography.Native.OpenSsl.so` (contains OpenSSL 3.5.10).
  - `Microsoft.NETCore.App.Runtime.NativeAOT.openharmony-x64.12.0.0-dev.nupkg` (33M, sha256
    `0c013d0b...62b796`): `data/RuntimeList.xml`; direct crypto archive
    `libSystem.Security.Cryptography.Native.OpenSsl.a` (1,048,376 B; no `opensslshim.c.o`,
    direct `SSL_*`/`OPENSSL_*` symbols) and x64 native libs.
  - `Microsoft.NETCore.App.Host.openharmony-x64.12.0.0-dev.nupkg` (4M) with x64 `apphost` /
    `singlefilehost`; `Microsoft.NETCore.App.Ref.12.0.0-dev.nupkg` (5.7M);
    `Microsoft.NETCore.App.Crossgen2.openharmony-x64` (9.1M), `runtime.openharmony-x64.Microsoft.DotNet.ILCompiler`
    (11M), and `Microsoft.NETCore.App.Crossgen2.linux-x64` (41M) x64 tools.
- Remaining to run managed probes: package a minimal x64 SDK tarball from
  `artifacts/bin/openharmony-x64.Release/corehost/dotnet` + `libhostfxr.so` (not included in
  the current uploaded packs), build/provide `Microsoft.OpenHarmony.Runtime.*.openharmony-x64`
  managed runtime pack (or x64 sdk-ohos pack), then run `x64-managed-probe.sh` in
  DockerHarmony amd64.


## 2026-12-25 x64 managed probe failures and fixes

- First managed probe run **`51717090779`** (head `1d87d26d9bd`) failed with exit code 6:
  the probe extracted ICU 74 assets from the workload Sdk pack, whose `libhmicuuc.z.so` /
  `libhmicui18n.z.so` are **aarch64** and cannot be loaded in amd64 DockerHarmony.
- Added `scripts/build-ohos-icu-shared.sh` to cross-build upstream ICU 74.2 shared
  libraries for `x86_64-unknown-linux-ohos` (musl), rename them to the OpenHarmony
  `libhmi*.z.so` names, patch SONAME/NEEDED with `patchelf`, and include `libicudata.so.74`
  and the 6.1 SDK `libc++_shared.so`. The feasibility workflow gained a parallel
  `build-x64-icu74-shared` job and `x64-managed-probe.sh` gained `--icu-dir` plus full
  failure-output diagnostics (in `ohos-workload` branch `feasibility/x64-managed-probe`).
- Second managed probe run **`51725039214`** (head `f5cacffdfb9`) succeeded in both build
  jobs but still failed the probe with exit code 6: the first shared-ICU artifact contained
  only the two `libhmi*.z.so` files. `libicudata.so.74` was missed because ICU's
  `--with-data-packaging=files` stub lives under `target/stubdata`, and `libc++_shared.so`
  was looked up under `x86_64-unknown-linux-ohos` instead of SDK directory
  `x86_64-linux-ohos`. `libhmicui18n.z.so` therefore failed to resolve `libicudata.so.74`
  and `LoadICU` returned 0.
- Fixed both lookup paths in `build-ohos-icu-shared.sh` and verified with one-shot debug
  run **`51731246248`** (reusing run `51725039214` artifacts plus the local ICU stub):
  loader direct/preload, CLI globalization/TZDIR and trust app/both cases all passed.

## 2026-12-25 x64 managed probe end-to-end success

- End-to-end CI run **`51731667021`** (feasibility head `483ef628a64`) completed **success**.
  All three jobs passed: `build-x64` (OpenSSL 3.5.10 PIC + ICU 75.1 static assets, x64
  runtime build/packs, minimal SDK packaging), `build-x64-icu74-shared`, and
  `x64 DockerHarmony managed probe`.
- Downloaded x64 ICU 74.2 shared artifact
  (`/storage/Users/currentUser/ohos-x64-feasibility-51731667021/icu-shared`):
  - `libhmicuuc.z.so` (x86-64 ELF, SONAME `libhmicuuc.z.so`, NEEDED
    `libicudata.so.74`, `libc++_shared.so`, `libc.so`) sha256
    `ec116131160091e310133a3552ff12672e0b1de474c42c6858dc4eb6805dd239`
  - `libhmicui18n.z.so` (x86-64 ELF, SONAME `libhmicui18n.z.so`, NEEDED
    `libhmicuuc.z.so`, `libicudata.so.74`, `libc++_shared.so`, `libc.so`) sha256
    `59dcc1831a5a4cb2c61eda4f474e7311a062838a7fd7149b8b7b07618e15bed4`
  - `libicudata.so.74` (ICU files-packaging stub, SONAME `libicudata.so.74`) sha256
    `61669d408253cb9ef30644ce56b6974c0dac9953c2ea865b35eda7ec40786712`
  - `libc++_shared.so` (OpenHarmony 6.1 SDK x86-64, SONAME `libc++_shared.so`) sha256
    `42489b7105d0593aae882b0e63439302d68e40ddef9fb137a9c921736687f6e3`
  - Minimal x64 SDK tarball sha256 from the managed-probe log:
    `8f3898228b61b2982b1d28e360a19f0647283379512f5a4001aa98df4e38b171`
- Managed probe evidence (`ghcr.io/hqzing/dockerharmony:main` id
  `sha256:2099678263889c38c7d99f000017f2ababe641857ee5d7552a960a71ad97837e`):
  - `RESULT mode=direct LoadICU=1 ICUVersion=74.2.0.0 pcref=libhmicuuc.z.so u_strlen=2 ucol_clone=1`
  - `RESULT mode=preload LoadICU=1 ICUVersion=74.2.0.0 pcref=libhmicuuc.z.so u_strlen=2 ucol_clone=1`
  - `GLOBPROBE current=en-US invariant=False cultures=860 svCmp=1 num=1.234,50 curEur=True dateOk=True tr=True norm=True idn=xn--mnchen-3ya.example icu_data=/icu`
  - `TZPROBE tzdir=/tz tzid=Europe/Berlin tzoffset=02:00:00 tzdst=True tzzones=419`
  - `TRUST-CASE app passed` / `TRUST-CASE both passed`
  - `X64_MANAGED_PROBE PASS`
- Scope/limits: this is DockerHarmony amd64 **container userland** validation with
  feasibility-only `Microsoft.OpenHarmony.Runtime.26.0.openharmony-x64` synthesized from
  arch-neutral managed ref assemblies and locally built OpenHarmony-style ICU 74.2 shared
  libraries. It is not a device system-image test (no HAP/ArkUI/Ability/kernel/seccomp),
  not a real x64 SDK/workload pack, and not a release GA claim.
- `ohos-workload` probe script commits `ff49d0b` / `bc4fa6d` were fast-forwarded onto
  `feature/openharmony-12`; the feasibility workflow now checks out that branch. Remaining
  Stage 1/2 work: real `Microsoft.OpenHarmony.Runtime.*.openharmony-x64` / x64 SDK pack,
  KaihongOS 6.1 x86 API 23 VM/physical validation (Stage 0/2), and keeping arm64 API 20/23/26
  as the primary release gate.


## 2026-12-25 KaihongOS 6.1 x86 image inspection (Stage 0 partial)

- Downloaded and verified the official KaihongOS 6.1 community image via
  `developer.kaihong.com/freedownload?resourceId=2121197641378353154`:
  `KaihongOS桌面版（x86）6.1社区版安装镜像包.zip（V6.1.2.00）` (4,410,122,543 bytes).
  Extracted `kaihong-installer-V6.1.2.00.iso` (4,416,864,256 bytes) SHA256
  `cffc8420e6a0357ccb252349dd99e5f7f9af7479405500f691b37da3734507d2` (matches version log;
  CRC32 `4be49973`).
- ISO contains `PAYLOAD/SYSTEM.SQUASHFS` -> `system.img` (ext4) and a Debian/Calamares
  LiveCD `LIVE/FILESYSTEM.SQUASHFS`. System image parameters:
  - `const.ohos.apiversion=23`, `const.ohos.fullname=OpenHarmony-6.1.0.35`,
    `const.ohos.releasetype=Release`, security patch `2026/02/01`
  - `const.product.model=x86_64_system`, `const.build.product=x86_64_system`,
    `const.product.manufacturer=Kaihong`, `const.product.brand=Kaihong`,
    `const.product.software.version=KaihongOS 6.1.2.00`
  - `const.product.devicetype=pc` (model/build says `x86_64_system`, to recheck on boot)
- Real x86_64 ICU 74.2 system libraries:
  - `/system/lib64/platformsdk/libhmicuuc.z.so` sha256 `e16c75ac...bc4fba`
  - `/system/lib64/platformsdk/libhmicui18n.z.so` sha256 `bf931a31...a58957`
  - `/system/usr/icu/icudt74l.dat` sha256 matches OpenHarmony 6.1 (`479aa495...ddb759`)
  - `NEEDED libc++.so` (`/system/lib64/chipset-sdk-sp/libc++.so`) / `libc.so`
- **ICU vendor gap:** KaihongOS `libhmicui18n.z.so` has 1,227 `nm -D` entries vs 1,245 on
  OpenHarmony 6.1 arm64 and lacks 17 APIs required by the .NET PAL (`ucol_open/closeElements`,
  `ucol_next/previous/getOffset/getVersion`, `udatpg_*`, all eight `usearch_*`). A one-shot x64
  runtime probe with these real system libs (run `51767747261`, temporary branch/workflow since
  removed) aborted at `GlobalizationNative_LoadICU`: `Cannot get symbol ucol_closeElements_74
  from libicui18n`. The same runtime passes with locally built upstream ICU 74.2 shared libs
  (run `51731667021`), so resolving this needs a decision: bundle OpenHarmony-style ICU 74.2
  libs in x64 workload/HAP, align KaihongOS ICU exports, or add a scoped runtime fallback.
- `/vendor`, `/sys_prod`, `/chip_prod` are empty mountpoints in `system.img`; vendor/signing/
  permission and HAP validation still require a booted VM/physical target. Host is arm64/no
  KVM, so QEMU installation was not attempted.


## 2026-12-25 x64 ICU 74.2 bundling implemented (option 1)

- Selected option 1 for the KaihongOS ICU export gap and implemented it in `ohos-workload`
  commit **`c088fc5`** (fast-forwarded to `feature/openharmony-12`, branch
  `feat/x64-icu-bundle`):
  - `OpenHarmony.Icu.targets` across SDK packs 1.0.3/1.0.6/1.0.7/1.0.8/1.0.9 selects
    `icu/<release>/x86_64/` when `OpenHarmonyAbi=x86_64`, rejects x86_64 API < 23, and
    validates the manifest's ELF machine against the ABI (62 x86_64, 183 arm64-v8a)
    before staging.
  - `scripts/sync-icu-assets.sh` adds the x86_64 layout
    (`ICU_X64_ASSET_ROOT`, `ICU_REQUIRE_X64=1`) with
    `libhmicuuc.z.so`, `libhmicui18n.z.so`, `libicudata.so.74` and `icudt74l.dat`;
    tracked x86_64 manifests were added for SDK packs 1.0.3 and 1.0.9
    (`ec116131...dd239`, `59dcc183...15bed4`, `61669d40...86712`, data
    `479aa495...dd759`).
  - Published pinned asset tarball `ohos-icu-assets-x64-1.tar.gz` (15,409,687 B, sha256
    `f5dd2cbe5785511f94c431b88be0526905f8035c07691452128d56fbeab2de5b`) on
    `runtime-ohos` prerelease `ci-x64-icu74-shared`, and wired both arm64/x64 tarballs into
    `.github/workflows/ohos-workload-bundle.yml` (with `ICU_REQUIRE_X64=1`).
  - Validation: `selftest-icu-assets.sh` 12/12 on both bands; `selftest-p1-contracts.sh`
    132/132 including M1c x86_64 staging/API/ABI checks; `pack-local-workload.sh` SDK 1.0.9
    nupkg contains all x86_64 ICU assets; CI `ohos-workload-selftest` run **`51772204349`**
    **success**.
- This bypasses the missing 17 KaihongOS system ICU APIs by carrying the complete
  OpenHarmony-style ICU 74.2 libraries in the signed `libs/x86_64/` payload (host preloads
  them before loader search). Remaining after this step was x64 native host/runtime workload
  packs, HAP packaging/signing, and KaihongOS VM/physical Stage 2 install/run; the host,
  workload pack and HAP packaging part was completed next.

## 2026-12-25 x64 native host, workload packs and real HAP packaging/signing

- `ohos-workload` commit **`ba6e9fa`** on `feature/openharmony-12` (also pushed to
  `feat/x64-icu-bundle`) completes the x64 workload/packaging inputs:
  - `scripts/build-host.sh` accepts `--arch arm64|x64` / `--version <sdk-pack>`; for SDK pack
    `1.0.9` it built/signed `hosts/x86_64/libopenharmonyhost.so` (ELF64 x86-64 DYN, 404,304 B,
    sha256 `09ec86391c0207acf80445a22c116a29dbabe3f715cf431ddfc765d209d25bd0`, `.codesign`;
    NEEDED only `libace_napi.z.so`, `libace_ndk.z.so`, `libnative_drawing.so`,
    `libc++_shared.so`, `libc.so`). The binary stays git-ignored.
  - `manifests/12.0.100/.../WorkloadManifest.json` now lists
    `Microsoft.OpenHarmony.Runtime.26.0.openharmony-x64` `1.0.2`,
    `Microsoft.NETCore.App.Runtime.openharmony-x64` `12.0.0-dev`,
    `Microsoft.AspNetCore.App.Runtime.openharmony-x64` `12.0.0-dev` and adds `openharmony-x64`
    to workload platforms; `OpenHarmony.PlatformItems.targets` adds `openharmony-x64` to the
    CoreCLR/NativeAOT/net12 AspNetCore runtime-pack RID lists.
  - Tracked metadata for all three x64 packs. `prepare-packs.sh` mirrors the freshly built
    net12 managed assemblies into the managed runtime pack, extracts the feasibility x64 BCL
    nupkg via `OPENHARMONY_X64_RUNTIME_NUPKG` (optional `OPENHARMONY_X64_RUNTIME_SHA256`;
    local nupkg 18,170,577 B, sha256
    `15dec18e79048858c1d0e6f65185b012a848b846ae931ab754caaabb8c8e523d`) and derives the
    managed-only x64 ASP.NET Core pack with `scripts/mirror-aspnetcore-pack-x64.py`.
    `prepare-servicing-packs.sh` carries x64 host/packs (`X64_HOST_SO`, `RUNTIME_X64_NUPKG`).
    `pack-local-workload.sh` and `pack-workload-bundle.sh` now fail closed on incomplete x64
    payloads or missing x86_64 ICU assets.
  - Validation locally: `selftest-12-workload.sh` 45/45, `selftest-icu-assets.sh` 12/12 both
    bands, `selftest-p1-contracts.sh` 132/132, `selftest-host-icu.sh` 9/9,
    `selftest-hap-targets.sh` 138/138, `lint-packs.sh`, `selftest-repo-hygiene.sh` 25/25,
    `selftest-tasks.sh` 9/9 (with `DOTNET_SYSTEM_GLOBALIZATION_INVARIANT=1` for the host
    dotnet) and `check-no-absolute-paths.sh` pass.
- Built local feasibility bundle `openharmony-workload-1.0.22.tar.gz` (92,937,978 B, sha256
  `c19853b3d4bcd43598507bc4ab84493814f2b22207144bbc73171b4abc8656cc`; not published; not the
  r8 release asset `0aa27cf2...7dd7221`). Installed into a fresh copy of the minimal 12.0 SDK
  (`sdk12-x64-test2`): workload `1.0.22/12.0.100`, Sdk pack `1.0.9` carrying
  `hosts/x86_64/libopenharmonyhost.so` + x64 ICU 74.2 assets, and all three x64 runtime packs
  installed cleanly.
- Published pinned feasibility-only asset tarball `ohos-x64-workload-assets-1.tar.gz`
  (18,248,743 B, sha256
  `317f33c464a629a3986a4ac332a496794277b228ba0ebcdee425058da3a6c503`) on
  `runtime-ohos` prerelease `ci-x64-workload-assets`, containing the x64 host
  (`hosts/x86_64/libopenharmonyhost.so`) and x64 BCL nupkg
  (`Microsoft.NETCore.App.Runtime.openharmony-x64.12.0.0-dev.nupkg`) for durable
  clean-checkout materialization (not a release). `ohos-workload` commit `42c62c3` adds
  `scripts/fetch-x64-workload-assets.sh` (downloads/verifies the tarball + both payload
  hashes, stages the host into Sdk pack `1.0.9`, prints the nupkg path); `selftest-12-workload`
  now 46/46. The same prerelease pins `x64-minimal-sdk.tar.gz` (190,066 B, sha256
  `8f3898228b61b2982b1d28e360a19f0647283379512f5a4001aa98df4e38b171`) for x64 managed probe
  reproducibility.
- Built/signed a real x64 HAP from a plain console project with
  `net12.0-openharmony23.0`, `-r openharmony-x64`, `-p:OpenHarmonyAbi=x86_64`,
  `-p:OpenHarmonyHapPackage=true`, `-p:OpenHarmonyHapSigning=true`,
  `-p:OpenHarmonyRuntimeMode=jit`, `OpenHarmonySdkRoot=<OpenHarmony SDK 26.0.0.38>`:
  - signed `x64hap-test.hap` 99,306,320 B sha256
    `d1aa0df07728fb8c4d482f06e05f341a5d9d2b09195d7aa4be927827fd32837f`; unsigned
    `x64hap-test-unsigned.hap` 97,452,186 B sha256
    `72fc64b32735572211c37108beba98131e38f1e219841a35da7236fb33a3537a`;
  - 221 entries; 208 files under `libs/x86_64/`; 18 x86-64 ELF files (ELFCLASS64, machine 62) all
    carrying a `.codesign` section; payload-in-libs marker `entries=207`, `payloadEntries=189`,
    `payloadBytes=24050372`, `zipEntries=189`; `resources/rawfile/dotnet.zip` 9,238,929 B with
    189 entries; runtime natives excluded from the zip and staged in `libs/x86_64/`;
  - x64 ICU 74.2 bundled: `libhmicuuc.z.so`, `libhmicui18n.z.so`, `libicudata.so.74` in
    `libs/x86_64/`, `icudt74l.dat` 31,981,568 B sha256 `479aa495...ddb759` in
    `resources/rawfile/icu/`; `runtime-mode.txt`=`jit`; `module.json` minAPIVersion `60000020`
    (API 20 floor unchanged) and targetAPIVersion `60101024` (API 23);
  - `hap-sign-tool verify-app` **success** (OpenHarmony debug profile/test keystore).
  - Staged HAP payload was executed with `qemu-x86_64` against the official KaihongOS
    6.1.2.00 x86 image's extracted musl loader (`/system/lib/ld-musl-x86_64.so.1`): using the
    HAP's `libs/x86_64/` and `icudt74l.dat`, `x64-hap-ok culture=en-US cultures=860` succeeded
    both with the HAP-bundled `libc++_shared.so` and with KaihongOS's own
    `libc++_shared.so`. Negative control using KaihongOS's system ICU
    (`/system/lib64/platformsdk/libhmicuuc.z.so` + `libhmicui18n.z.so`) aborted with
    `Cannot get symbol ucol_closeElements_74 from libicui18n`, reconfirming the bundled ICU
    74.2 requirement.
  The emulated VM install/launch part was subsequently completed under QEMU TCG on
  2026-12-26 (see next section); physical/KVM stock-image validation is still pending.
  Clean-checkout bundle CI still needs the x64 host/BCL inputs wired explicitly (pinned asset
  available at `runtime-ohos@ci-x64-workload-assets`); arm64 API 20/23/26 remains the primary
  release gate and 11.0.2 stays frozen. No release claim.

## 2026-12-26 KaihongOS 6.1 x86 QEMU TCG Stage 2 VM run (emulated)

- Booted the official KaihongOS 6.1.2.00 x86 system/vendor/sys_prod/chip_prod images under
  QEMU 11.1.4 TCG (no KVM) with `-machine q35 -m 4G -smp 8 -cpu max`, a custom GPT virtio disk
  and a 4 GiB resized data partition. Host-screen sleep was suppressed with
  `hdc shell power-shell wakeup` / `power-shell timeout -o 7200000` (otherwise the background
  QEMU is frozen when the host screen turns off).
- Disposable test-image accommodations (not product changes; official ISO images untouched):
  root vendor init service `/vendor/etc/init/x64test.sh` (copies hdcd permission list) driven
  by `/etc/init/zz-x64test.cfg`; `appfwk.para`
  `persist.sys.abilityms.timeout_unit_time_ratio = 9`; one-byte `libappkit_native.z.so`
  `Watchdog::ReportEvent` -> `ret` patch to suppress TCG-induced `THREAD_BLOCK_3S/6S` kills
  during the slow first-run 32 MB ICU rawfile copy. Full method/gotchas are in
  `2026-12-26-ohos-x64-qemu-tcg-kaihongos-stage2.md`.
- Fresh-data boot13 installed the release-signed HAP via `bm install` (BMS completed install
  06:23:49 guest time; a 60 s CLI timeout caused an overlapping retry and `aa start` hit BMS
  disposed rule `10106105 target application is under control` while the update was in
  progress; use >=300 s install timeout and wait for completion).
- Boot14 (reused installed data image) confirmed the bundle with `bm dump`
  (`installed=1 attempts=1`), launched `EntryAbility` with `aa start` (success, app PID 3396,
  uid 20020058), and found the probe result at guest 06:41:26:
  - `/data/app/el2/100/base/mauidemo.dotnet.springmin.com/haps/entry/temp/x64hap-result.txt`:
    `X64_HAP_RESULT ok culture=zh-Hans-CN cultures=860 framework=.NET 12.0.0-dev os=Linux 6.6.101 #1 SMP PREEMPT_DYNAMIC Thu Dec 17 12:03:06 UTC 2026`
  - Guest syslog: `OHOS_DOTNET: ICU data ready ... (1 file(s) updated)` (copied
    `icudt74l.dat` 31,981,568 B), `payload-in-libs: running from .../entry/libs/x86_64`,
    `managed app x64hap-vm2.dll started (UI shell)`, `globalization: invariant=0 icu=1 data=app
    icu_data=.../files/icu/`, `trust: mode=both ... app=0 system=1`, `runtime-mode=jit`,
    `OHOS_DOTNET probe: 1=OK 2=OK 3=OK 4=OK`, ArkUI surface frame drawn `857x499`,
    `run_app exited: 0`; no `THREAD_BLOCK_*`/`LIFECYCLE_TIMEOUT` kill for the app in that run.
- Extended clean-install probes (boot15/16): uninstall `rc=0`, `bm install` timeout 300 s
  `rc=0`, `bm dump` ok, `aa start` success on attempt 1; both apps wrote results/status and
  `run_app exited: 0`:
  - NativeAOT HAP `x64hap-aot-release.hap` (51,125,655 B, sha256
    `15ffcf4f...ee7e5`; `libx64hap-aot.so` 7,724,224 B, `runtime-mode=aot`):
    `X64_HAP_AOT_RESULT ok culture=zh-Hans-CN cultures=860 framework=.NET 12.0.0-dev ... dynamicCode=False`;
    status shows `runtime-mode=aot`, `OHOS_DOTNET jitfort: skipped runtime-mode=aot`,
    `aot dlopen now=ok`, `aot=1`, `aot entry rc=0`, `run_app exited: 0`. On the arm64 host,
    x64 NativeAOT HAP cross-build succeeded by invoking the matching x64 `tools/ilc` package
    under `qemu-x86_64` with runtime-pack `libclrjit.so` staged as
    `libclrjit_unix_x64_x64.so` (`IlcToolsPath` override; local feasibility workaround, no
    product change; matching host ILCompiler package should remove it).
  - TZDIR/trust probe HAP `x64hap-tz-release2.hap` (99,639,289 B, sha256
    `9e1e5c26...cb484`; tzdata 2026.6 646-file zip; custom root CA bundle, `trust mode=both`):
    `X64_HAP_TZ_TRUST_RESULT ok ... cultures=860`,
    `TRUSTPROBE env cert_file=.../trust-ca.pem cert_dir=/system/etc/security/certificates`,
    `chain custom ok=True`, `chain system ok=True`, `chain self ok=False [UntrustedRoot]`,
    `chain expired ok=False [NotTimeValid]`,
    `TZPROBE tzdir=.../files/tzdata tzid=Europe/Berlin tzoffset=jan=01:00:00,jul=02:00:00 zones=419`;
    host status `TZDIR=.../files/tzdata`, `trust: mode=both ca=.../trust-ca.pem ... app=1 system=1`,
    `run_app exited: 0`. Trust chain was offline/local only (no network/TLS socket or external
    communication); system-root positive fixture was injected only into the disposable system
    image.
- 2026-12-26 boot17-boot19 extended QEMU TCG probes (clean uninstall/install/start on the same
  disposable test images; full details in
  `2026-12-26-ohos-x64-qemu-tcg-kaihongos-stage2.md`):
  - **ASP.NET Core** signed HAP `x64hap-web-release.hap` (116,529,450 B, sha256
    `d37fae4dce6b3268c38160dd8dd98329d4e12f043fdfabeac100cbb5cfd54cd0`): minimal Kestrel
    loopback app returned `X64_HAP_ASPNET_RESULT ok url=http://127.0.0.1:37625 ping=pong
    echo=echo-ok sha=b5b36be420f09d78b9f09e7d7ed85540cb99a58ed3a5ac04df8101bde218aa08
    framework=.NET 12.0.0-dev`; host `run_app exited: 0`. Not the full `hello-web` suite.
  - **Real TLS/SslStream + trust/TZ** signed HAP `x64hap-tlsdiag-release3.hap` (99,684,880 B,
    sha256 `a81810cec26b9e12eaa167768c4ec1b7d047cc223fe21ddd57b6176ee086b1`): local loopback
    `SslStream` TLS 1.3 handshake custom/system `ok=True detail=Tls13`; self/expired/
    wrong_host rejected with `AuthenticationException`; chain custom/system True, self
    `UntrustedRoot`, expired `NotTimeValid`; `TZPROBE tzdir=.../files/tzdata
    tzid=Europe/Berlin tzoffset=jan=01:00:00,jul=02:00:00 zones=419`; host `trust: mode=both
    ... app=1 system=1`, `run_app exited: 0`. Loopback-only; no public network contact.
  - **MAUI/x64 graphics/UI** signed HAP `x64hap-maui-release2.hap` (107,685,978 B, sha256
    `09231a2161cf40eb76be382698fca94ac78592908c9542c780872e64798059dc`) built from net12
    proposal-branch prebuilt MAUI slice assemblies + x64 runtime pack: clean install/start,
    `X64_HAP_MAUI_RESULT state=drawn draws=2 events=surface:state=Created,frame:first,
    run:starting-host,window-built,window-created,app-started,window-activated,
    drawn:rect=420x140,settled,lifecycle:Background,lifecycle:Foreground last_extra=Foreground
    framework=.NET 12.0.0-dev pid=4523`; host `window 'main' registered`, surface
    `857x499`, `canvas 857x499 ready`/`canvas presented (857x499)`,
    `window created (Window), content=ContentPage`,
    `accessibility provider status=1`. Prebuilt slice feasibility only; no official x64 MAUI
    workload pack and no screenshot/pixel readback (`snapshot_display` JPEG write failed).
  - **createdump** staged as signed `libs/x86_64/createdump.so` and launched with `-d -n -f`,
    but app sandbox procfs is `hidepid=invisible,gid=3009`: `/proc/<parent>/mem` is ENOENT and
    `/proc/self/mem` denied, so `createdump` exits 255 with `Invalid process id:
    open(/proc/3809/mem) FAILED No such file or directory (2)` and writes no dump. Scoped
    platform limitation; not a pass.
  - x64 Sdk template fix carried into active Sdk pack `1.0.10` (pack bump from 1.0.9;
    manifest/dependencies `1.0.23`; published fork prerelease
    `ci-openharmony-workload-12-r9` with bundle `openharmony-workload-1.0.23.tar.gz`
    93,586,518 B sha256 `3c29d3d0e7586805687e6d2e59c0ac00b54547261b2954ec431fc18e5a43052b`,
    installed into minimal 12.0 x64 SDK replacing 1.0.9 with 1.0.10, workload list
    `openharmony 1.0.23/12.0.100`): `Index.ets` `resolvePayloadDir` includes `x86_64`,
    rebuilt `modules.ui.abc` 650,452 B sha256 `c846762b...dcc96`, provenance refreshed;
    `selftest-12-workload.sh` 52/52, `selftest-x64-probes.sh` 91/91,
    `selftest-build-arkts-shell.sh` 220/0, `selftest-host-trust.sh` 9/9,
    `lint-packs.sh` 147/21 OK, BundledVersions --check OK. Boot20 verified
    `BaseDirectory=/data/storage/el1/bundle/entry/libs/x86_64` and
    `set_app_context: unchanged snapshot, replay skipped`; boot21-boot24 with 1.0.10 HAPs
    repeat it. Historical packs/r8 not rewritten.
  - Offline ASP.NET static web assets package:
    `scripts/fetch-aspnetcore-internal-assets.sh` stages
    `Microsoft.AspNetCore.App.Internal.Assets.12.0.0-dev.nupkg` from pinned dotnet12
    `12.0.0-alpha.1.26624.101` (source sha256 `fe7e3747...b9ccff`, derived 649,829 B
    sha256 `3603ccdf...f9dfe`) into `.feed-extra`; `pack-workload-bundle.sh` requires it for
    12.0 x64 bundles and includes it in the release feed.
  - Expanded application coverage (boot21-boot24, new 1.0.10 shell):
    - ASP.NET Core signed HAP `x64hap-webfull-release4.hap` (122,295,578 B, sha256
      `7eaba6bb11e51b725dd5a65aed9d62bb2a31576b95bb3e53816ae59f21b215df`): boot24 two
      runs separated by force-stop returned `X64_HAP_WEB_FULL_RESULT ok passed=18 failed=0`
      with `static-web-assets=ok(len=250527)`, `razor-page=ok`, `dp-persist=ok(new)` then
      `ok(reused)` (files/dp-keys + dp-token.txt), plus Kestrel/MVC/Razor/Blazor/SignalR/
      WebSocket/cookie auth/DataProtection/h2c/HTTPS HTTP1+HTTP2/diagnostics
      (`quic=false`); loopback only. HAP sandbox needs explicit
      `ContentRootPath=AppContext.BaseDirectory`/`WebRootPath=wwwroot` and explicit files
      path for DataProtection because `LocalApplicationData` is empty.
    - MAUI signed HAP `x64hap-maui-release3.hap` (107,685,323 B, sha256
      `61b9f8e021325f95b3f22c319e5a681f84caca2cae3318125c1302ba9e63a382`): draw/canvas
      present/accessibility provider status + per-window action listener + `tapped` from
      `uitest uiInput click`; snapshot JPEG failed, QEMU monitor screendump uninitialized
      VGA, `uitest dumpLayout` timed out (no pixel readback).
  - Durable probes and CI build gate: `ohos-workload/test/x64-probes/` contains
    `web-full`, `tls-diag`, `maui-graphics`, offline cert/CRL fixtures, `build-probes.sh`;
    `selftest-x64-probes.sh` is 91 checks (wired into the selftest workflow) and
    `ohos-dockerharmony-matrix.yml` has an `x64-probe-build` job (pinned Linux .NET 12 SDK
    `12.0.100-alpha.1.26615.101` sha256 `776828e6...3a5731`, workload 1.0.23, OpenHarmony
    7.0 public SDK `26.0.0.38` tar sha256 `6bf6ae1e...317a4c42`, Java
    `app_packing_tool.jar`/`hap-sign-tool.jar` shims + JDK 17) building/uploading
    `ohos-x64-probe-haps`; runs `51901483510` (artifact `17893952543`),
    `51903861961` (artifact `17895485116`, 100,573,966 B) and final run `51913767488`
    (artifact `17899081147`, 100,573,795 B) succeeded.
  - boot25-boot29 expanded application coverage:
    - `x64hap-webfull-release5.hap` (122,306,553 B, sha256
      `bc4dfa76bb962a288c83f3d1836365ae63277e8a89e31824ce2560d2d42fc689`, boot25):
      `X64_HAP_WEB_FULL_RESULT ok passed=19 failed=0` with all boot24 checks plus
      `http-proxy=ok(hits=1)` (explicit `SocketsHttpHandler` + `WebProxy`, absolute-form
      loopback proxy forwarding to Kestrel), static assets `len=250527`,
      `dp-persist=ok(new)`, h2c/HTTPS/diagnostics (`quic=false`); loopback only.
    - `x64hap-tlsdiag-release6.hap` (99,716,137 B, sha256
      `34ad5071e214501ebe2da958f982a01cbe5c664e315cc283e91a3a7ac27b5b8f`, boot26):
      `REVOCATION ok=True chain_good=True status_good=[] tls_good=True:Tls13
      chain_revoked=False status_revoked=[Revoked] tls_revoked=False:AuthenticationException...
      crl_requests=good=1,revoked=1` via loopback CRL HTTP server (127.0.0.1:58080) with
      distinct CDP URLs per leaf and `X509ChainPolicy` `CustomRootTrust` +
      `X509RevocationMode.Online` for chain and `SslStream`; boot25 reused one CDP URL and
      exposed per-URL CRL caching. Existing TLS/trust/TZDIR/createdump unchanged.
    - `x64hap-maui-release6/7.hap` (107,711,726/107,711,727 B, sha256
      `41a9c59a...d70e86` / `938445a9...54e9d`, boots26-29): a11y shadow nodes
      (`nodes=9;roles=button=1+group=5+text=2+textInput=1;button=82,390;entry=66,340;display=1280x800@1.00;announce=True`),
      app-side pixel readback `pixels:ok(fill=FF6B35FF,bg=FFFFFFFF)` via
      `OH_Drawing_BitmapGetPixels`, calibrated `uitest` tap `tapped`, swipe `swiped:Left`,
      Button `button-clicked`, Entry `entry-text:x64probe` (plus `uiInput text` char-by-char;
      complete `x64typedx64probe` boot26, partial `tyx64probe` at 30 s TCG timeout boot29).
      Touch-calibrated window content offsets `(211,169)` boot26 and `(259,217)` boot29;
      boots27/28 showed launching before desktop settle leaves `bootstrap0` focused
      (`Focus window: 9`) and input ignored, boot29 waited for `Focus window == com0 WinId`
      (`21`). `Application.OpenWindow` requested shell subwindow `sub-1`, shell
      `SubWindow.ets` failed with `Cannot read property getWindowProperties of undefined`
      (`subwindow:Failed:...code=-1`). Capture paths unavailable: `uitest dumpLayout`
      broadcast timeout + a11y UI-test ability permission check failure, `uitest screenCap`
      `Failed to get display pixelMap`, `snapshot_display` JPEG write failure with
      devmode=true, QEMU monitor VGA uninitialized. Non-fatal shell chrome warnings:
      `getBundleInfoForSelfSync of undefined`, `window decor`/`setWindowTitle` Capability not
      supported.
- Remaining limits: QEMU TCG emulation with harness timing patches; physical/KVM stock-image
  validation; createdump/dump artifact blocked by app-sandbox procfs; public-network TLS
  beyond loopback and QUIC/HTTP3 (no x64 libmsquic); presented-surface screenshot readback
  unavailable on this QEMU image (app-side pixel readback works); shell subwindow/multi-window
  failure (`SubWindow.ets` `getWindowProperties` undefined); official x64 MAUI
  workload/package; long-running behavior. No x64 release/feed/GA claim; arm64 API 20/23/26
  remains the primary release gate and 11.0.2 stays frozen.
