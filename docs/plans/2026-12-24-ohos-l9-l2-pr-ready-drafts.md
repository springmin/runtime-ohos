# L9 / L2 upstream PR-ready drafts (local prep)

**Date:** 2026-12-24  
**Status:** draft only. No upstream PR, branch, tag, comment or check was opened/modified.
Upstream PRs `dotnet/arcade#17948`, `dotnet/runtime#139424`, `dotnet/sdk#57618` and
`dotnet/dotnet-buildtools-prereqs-docker#1863` remain open/blocked as of the 2026-12-24 recheck
(`2026-12-22-ohos-upstream-pr-monitor.md`).  
**Related:** `2026-12-23-ohos-x64-and-upstream-ci-proposal.md`,
`2026-12-22-ohos-pal-syscall-contract-audit.md`,
`2026-12-23-ohos-pal-header-include-pr-draft.md`,
`2026-12-22-ohos-longterm-platform-schedule.md` (L2/L9).

## 1. L9 draft — OpenHarmony x64 compile leg in runtime-community CI

### Scope and rationale

The only upstream OpenHarmony community leg currently builds
`clr.runtime+libs.native` for `openharmony_arm64` in
`eng/pipelines/runtime-community.yml`. A compile-only x64 leg catches architecture/toolchain
assumptions (including the `openharmony-x64` RID and x86_64 NDK sysroot) without requiring a
physical device, runtime rootfs, Helix queue, or fork assets. It also directly supports the
2026-12-24 KaihongOS desktop x86 / OpenHarmony 6.1 API 23 assessment (see
`2026-12-24-ohos-x64-kaihongos-api-support-assessment.md`).

**Draft PR title:** `Add OpenHarmony x64 compile leg to runtime-community CI`  
**Draft base:** `dotnet/runtime` `main` (after `dotnet/dotnet-buildtools-prereqs-docker#1863`
lands/rebuilds the OpenHarmony container; otherwise stack as a follow-up to avoid conflicting
edits to `eng/docker/openharmony/build-ohos-assets.sh`).  
**Draft kind:** CI/build infrastructure only; no runtime ABI or platform policy change.

### Proposed upstream file changes

1. **`eng/docker/openharmony/build-ohos-assets.sh`**
   - Generalize the existing arm64-only wrappers/OpenSSL/ICU build to build both target arches:
     - arm64: existing `aarch64-linux-ohos-*`, OpenSSL `linux-aarch64`, ICU
       `--host=aarch64-linux-gnu`, output `/opt/ohos-assets/arm64/{openssl,icu}`;
     - x64: `x86_64-linux-ohos-*` wrappers using `clang/clang++ --target=x86_64-linux-ohos
       --sysroot=...`, OpenSSL `linux-x86_64` with the x86_64 wrapper prefix, ICU with
       `--host=x86_64-linux-gnu` (same amd64 host ICU build), output
       `/opt/ohos-assets/x64/{openssl,icu}`.
   - Keep the existing OpenSSL pin (`3.5.10` LTS + `-fPIC` / shared build per #1863) and verify
     both `libcrypto.a`/`libssl.a` and ICU archives for both arches.
   - Update the asset verification block to check both `/opt/ohos-assets/arm64` and
     `/opt/ohos-assets/x64`.

2. **`eng/docker/openharmony/Dockerfile`**
   - Update the default env paths to the arm64 asset directory (or keep legacy symlinks so
     existing local commands do not break) and document the x64 path in `README.md`.
   - Keep the same published prereqs image digest flow; rebuilding the image is a prerequisite,
     not part of the runtime repo PR itself.

3. **`eng/pipelines/common/platform-matrix.yml`**
   - Add an opt-in `openharmony_x64` entry mirroring `openharmony_arm64`:

   ```yaml
   - ${{ if containsValue(parameters.platforms, 'openharmony_x64') }}:
     - template: xplat-setup.yml
       parameters:
         jobTemplate: ${{ parameters.jobTemplate }}
         helixQueuesTemplate: ${{ parameters.helixQueuesTemplate }}
         variables: ${{ parameters.variables }}
         osGroup: openharmony
         archType: x64
         targetRid: openharmony-x64
         platform: openharmony_x64
         shouldContinueOnError: ${{ parameters.shouldContinueOnError }}
         container: openharmony
         jobParameters:
           runtimeFlavor: ${{ parameters.runtimeFlavor }}
           buildConfig: ${{ parameters.buildConfig }}
           helixQueueGroup: ${{ parameters.helixQueueGroup }}
           hostedOs: linux
           crossBuild: true
           ${{ insert }}: ${{ parameters.jobParameters }}
   ```

4. **`eng/pipelines/runtime-community.yml`**
   - Keep the existing `openharmony_arm64` job (pointing its `OHOS_CMAKE_ARGS` at the arm64
     asset paths if the layout changes) and add an analogous compile-only job for
     `openharmony_x64`:
     - `OHOS_NDK_HOME=/opt/ohos-sdk/linux`
     - `OHOS_ASSETS=/opt/ohos-assets/x64`
     - `OHOS_CMAKE_ARGS` pointing at x64 `openssl`/`icu` static archives (`libcrypto.a`/`libssl.a`
       and ICU include/lib).
     - `buildArgs: -s clr.runtime+libs.native -c Release -cmakeargs "$(OHOS_CMAKE_ARGS)"`
       (same path-change condition as the arm64 job).
   - Do not add Helix/tests or runtime execution to this PR; keep it compile-only and
     non-blocking for device-only contracts.

### Preflight and acceptance

- After #1863 is available, build/rebuild the container with the x64 asset script and run the
  exact x64 command in the container:
  `./build.sh clr.runtime+libs.native -os openharmony -arch x64 -cross -c Release -cmakeargs
  "<x64 OHOS_CMAKE_ARGS>"`.
- Verify `System.Native` and `System.Security.Cryptography.Native` x64 artifacts/objects are
  produced from the x86_64 NDK sysroot and no arm64-only path is assumed.
- PR CI: new `openharmony_x64 AllSubsets_OHOS` compile job green; existing arm64 job and
  Linux shim check unchanged.
- Maintainer question/policy: confirm that adding x64 assets to the shared OpenHarmony prereqs
  image is acceptable (it increases image build time/size) and that a compile-only x64 leg is the
  right upstream scope; optional runtime smoke stays downstream until approved.

**Draft PR body (short):**

> Adds an opt-in `openharmony_x64` compile-only leg to runtime-community CI for
> `clr.runtime+libs.native`, alongside the existing arm64 leg. The OpenHarmony cross-build
> container now produces both arm64 and x64 target-side static OpenSSL/ICU assets using the
> OpenHarmony NDK's x86_64 sysroot. No tests, device/rootfs dependency, or runtime behavior is
> added. Depends on the OpenSSL 3.5.10/PIC container update from
> `dotnet/dotnet-buildtools-prereqs-docker#1863`.

## 2. L2 draft — PAL/syscall follow-up disposition

**Decision:** no standalone L2 code PR should be opened now.

- The 2026-12-22 PAL/syscall audit found no new generic runtime code defect; the active tree
  already has the OpenHarmony guards/fallbacks, and the `<pthread.h>` header candidate was
  withdrawn (`2026-12-23-ohos-pal-header-include-pr-draft.md`).
- `src/native/libs/System.Native/pal_process.c` currently has no fork delta against
  `upstream/main`; the shared OpenHarmony/Android `/proc/self/fd` + `getdents64` handle-inheritance
  walker is already upstream-shaped, and
  `src/libraries/System.Diagnostics.Process/tests/ProcessHandlesTests.Unix.cs`
  (`HighNumberedFd_NotLeakedAfterLoweringRLimit`) already covers the high-fd fallback contract
  when `close_range()`/`fdwalk()` are unavailable.
- Adding a production-test hook to force the `/proc/self/fd` path on Linux would add complexity
  without product value; instead, portable coverage belongs in CI/runtime-smoke legs (L9).
- If a real generic PAL bug appears, prepare a single-topic PR with a failing test first; keep
  OpenHarmony-only seccomp/sandbox evidence downstream. The optional x64/arm64 runtime smoke leg
  remains a maintainer discussion item and is not part of the L9 compile-only PR above.

## 3. Next external action (requires user confirmation)

Nothing in this document has been sent upstream. When the user confirms, the L9 x64 compile PR
can be opened after #1863's container update; until then keep this as a draft and continue
monitoring the four open upstream PRs.
