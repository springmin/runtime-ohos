# x64 / KaihongOS Stage 1 local progress (2026-12-24)

**Branch:** `feasibility/openharmony-x64-20261224` (based on `feature/openharmony` `3831f51025c`)  
**Status:** local native/asset groundwork + scripts started; **no x64 runtime pack/CLI or KaihongOS
VM/physical validation yet**; no release/support claim changes.  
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
