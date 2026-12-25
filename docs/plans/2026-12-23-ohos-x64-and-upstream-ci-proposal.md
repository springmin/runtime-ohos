# x64 verification and upstream CI/test-leg proposal (local prep)

**Date:** 2026-12-23
**Status:** proposal/checklist only; no x64 container run and no upstream CI change in this pass.
**Related:** `2026-12-22-ohos-longterm-platform-schedule.md` (L8/L9, stream F),
`2026-12-19-ohos-dockerharmony-api-matrix.md`,
`2026-12-21-ohos-openbsd-model-reassessment-api20-23-26.md` (C4/C14, N7).

## 1. x64 verification proposal

### Current state

- Runtime RID graph includes `openharmony-x64`; `IsOfficial=false` (community/OpenBSD model).
- Existing container matrix covers `hqzing/dockerharmony` arm64 release tags `6.0` (API 20),
  `6.1` (API 23), `7.0` (API 26) and the `main` tag is published for amd64 but is API 26 only.
- x64 runtime pack build / CLI / ICU / TZDIR / trust validation has **not** been run; there is
  no physical x64 OpenHarmony device requirement for userland/CLI validation (container-only is
  sufficient to establish userland support level).

### Proposed local/CI verification steps

1. Add an **x64 container leg** using `hqzing/dockerharmony:main` (API 26, amd64) on an x64
   runner (GitHub-hosted `ubuntu-24.04` or an x64 self-hosted runner), with the band-matched
   ICU 74.2 assets mounted at `/icu74` and `TZDIR` bundle at `/tz`.
2. Produce/obtain an x64 runtime CLI probe (`net12.0-openharmony26.0`, self-contained or with
   `Microsoft.NETCore.App.Runtime.openharmony-x64` pack) and run:
   - native ICU loader (`LoadICU=1`, `ICUVersion=74.2.0.0`, `u_strlen=2`, `ucol_clone=1`,
     direct and preload);
   - globalization CLI (`cultures=860`, culture/number/date/Turkish casing/normalization/IDN);
   - `TZPROBE` with `TZDIR=/tz` (`Europe/Berlin`, offset `02:00`, DST=True, 419 zones);
   - trust/X.509 fallback matrix with app/both CA bundle (API 26 container has no platform cert
     store; record fallback behavior);
   - `dotnet --info`/host RID and `System.Security.Cryptography.Native` linkage checks.
3. Build an x64 runtime pack in CI/runtime (If not yet available): validate the
   `openharmony-x64` native-libs/coreclr build and pack layout; record whether the pipeline is
   cross-build-only or runnable on the amd64 container.
4. Keep x64 scope explicit: **container/userland only**; no HAP/ArkUI/Ability/kernel/seccomp
   claims unless a physical/emulated x64 OpenHarmony target appears.

### Acceptance record to add when executed

- Container image digest, `uname -m` = x86_64, runtime pack/CLI hashes.
- Loader/CLI/TZDIR/trust results per probe; pass/fail table matching the arm64 matrix format.
- Link the evidence into the x64 support-level note; do not promote x64 to a release artifact
  without a separate product decision.

### arm64 native host toolchain note

The host is arm64 OpenHarmony; the native build currently lacks an arm64 NDK/ILCompiler host
asset path. Treat this as a separate assessment: either use the existing x64 cross host,
document the qemu/x64 cross path, or obtain an arm64 native host toolchain asset. Do not block
x64 userland validation on arm64 host tooling.

## 2. Upstream CI/test-leg proposal (L9)

### Current upstream coverage

- Upstream `dotnet/runtime` community CI only runs the OpenHarmony `clr.runtime+libs.native`
  cross-build leg; there is no PAL/native-libs smoke, x64/arm64 cross-build matrix,
  JIT/GC/Helix, or diagnostics matrix for OpenHarmony.
- Downstream fork has broader build/device/container evidence, but upstream maintainers need
  small, generic, low-maintenance legs that do not depend on fork-only assets or private
  devices.

### Smallest PR-ready proposal (draft for maintainer discussion)

1. **Compile-only target matrix leg (lowest risk):**
   - Extend the existing OpenHarmony cross-build community coverage to explicitly compile both
     `--targetarch arm64` and `--targetarch x64` native-libs/coreclr subsets; surface artifact
     hashes and fail on unsupported target lists.
   - This catches arch assumptions and target-OS regressions without requiring an OpenHarmony
     runtime/rootfs.
2. **PAL/header hygiene gate:**
   - Add a native-libs compile check that exercises `System.Native` and
     `System.Security.Cryptography.Native` with self-contained headers (note: the earlier
     `pal_signal.c`/`pal_err.c` `<pthread.h>` candidate was withdrawn as redundant on current
     main; pick real compile-hygiene gaps with evidence).
   - Include a lightweight compile-only check for PAL sources on a minimal sysroot.
3. **Optional runtime smoke leg (coordinate with maintainers):**
   - Run an existing native/PAL smoke subset in a public OpenHarmony rootfs/container on an
     arm64 or amd64 hosted runner (for example a DockerHarmony-style image), with explicit
     opt-in and no requirement for fork assets.
   - Keep this optional/non-blocking until maintainers approve the external image/rootfs
     dependency and runner cost.
4. **Downstream-only gates stay downstream:**
   - HAP/ArkUI/Ability, signed-device, ICU/TZDIR/trust asset bundles, static OpenSSL 3.5.10
     packaging, and fork-only direct-archive hooks remain out of upstream CI.

### Runner / workflow notes

- Prefer GitHub-hosted `ubuntu-24.04-arm`/`ubuntu-24.04` where possible; self-hosted runners
  may be used for experimental validation but should not be the only path in an upstream PR.
- Workflow sketch (for later PR preparation, not submitted):
  - `native-libs-compile` matrix: `targetarch: [arm64, x64]`, `targetos: openharmony`,
    compile-only via existing cross-build script;
  - `pal-header-gate`: compile `System.Native`/`System.Security.Cryptography.Native` on the
    minimal sysroot;
  - optional `ohos-rootfs-smoke`: containerized loader/CLI smoke on hosted arm64/x64.
- Target window: proposal 2027-01–02, PRs 2027-02–05; requires user confirmation before any
  upstream PR/issue/comment action.

## 3. CI execution (2026-12-23)

- Extended `ohos-workload/.github/workflows/ohos-dockerharmony-matrix.yml` on
  `feature/openharmony-12` (`92098ec`) with an `x64-environment` job on GitHub-hosted
  `ubuntu-latest` (x64): builds a static musl x86_64 probe, pulls
  `ghcr.io/hqzing/dockerharmony:main` for `linux/amd64`, checks the container architecture and
  runs the probe inside the OpenHarmony x64 userland.
- Dispatched the workflow on `feature/openharmony-12` with workload `1.0.22`/r8:
  run `51344032217` completed **success** — both the existing arm64 API 20/23/26 matrix and the
  new x64 DockerHarmony environment job passed.
- Scope limit remains explicit: an `openharmony-x64` runtime pack/CLI is not yet published, so
  full x64 managed CLI/ICU/TZDIR/trust probes remain pending that pack; the GitHub-hosted x64
  runner/container path itself is now proven green and ready for the full matrix.
- Follow-up CI validation on 2026-12-23: `interaction-regression` run `51347283098` and
  `pixel-regression` run `51347294961` both **success** on `maui-ohos` `feature/openharmony`
  @ `421cb81763`; `maui-core-build.yml` run `51347537039` **success** for the whole-repo
  `Microsoft.Maui.Core` + `Microsoft.Maui.Controls` net11 OpenHarmony TFM build (using the
  net11 workload bundle 1.0.15 with the `_MauiDotNetVersionMajor=11` override).
- Managed x64 automation entry (`ohos-workload` `eb39544`): added
  `scripts/dockerharmony/x64-managed-probe.sh` and wired it into the x64 job of
  `ohos-dockerharmony-matrix.yml`. The job downloads the pinned workload bundle, auto-detects
  `Microsoft.NETCore.App.Runtime.openharmony-x64` +
  `Microsoft.OpenHarmony.Runtime.*.openharmony-x64` runtime packs, and when present runs the
  loader, globalization CLI, TZDIR and trust probes inside DockerHarmony amd64 (the optional
  `x64_minimal_sdk_url` / `x64_minimal_sdk_sha256` inputs supply the x64 muxer+hostfxr). While
  the packs are absent the step reports `X64_MANAGED_PENDING runtime_pack=absent
  reason=no_openharmony_x64_runtime_packs_in_workload_bundle` and stays green. Push validation
  run `51351927334` on `eb39544` **success** (environment job passed; managed leg reported the
  pending status). Workload bundle defaults were refreshed to 1.0.22/r8 in the same workflow.


## 4. 2026-12-24 KaihongOS / x86 reassessment

KaihongOS desktop x86 6.1 (V6.1.2.00, released 2026-12-24) is based on OpenHarmony 6.1 LTS /
API 23 and runs as an `x86_64_system` target; independent verification installed a standard
OpenHarmony-signed Stage HAP on KaihongOS 6.1.1.11 x86_64. The full API/support assessment and
staged recommendation are in
`2026-12-24-ohos-x64-kaihongos-api-support-assessment.md`: start a bounded x86_64/KaihongOS
feasibility track (build/validate the `openharmony-x64` runtime pack/CLI in the existing amd64
DockerHarmony container, then validate API 23 x86_64 on a KaihongOS 6.1 VM/physical target),
while keeping arm64 API 20/23/26 as the primary release gate and making no x64 release claim yet.
The L9 upstream x64 compile-leg draft is in `2026-12-24-ohos-l9-l2-pr-ready-drafts.md`.

## 5. 2026-12-25 Stage 1 container validation

`runtime-ohos` feasibility workflow run `51731667021` **success** built x64 runtime packs and a
minimal SDK, built x64 OpenHarmony-style ICU 74.2 shared assets, and passed the DockerHarmony
amd64 managed probe (`X64_MANAGED_PROBE PASS`: loader direct/preload, CLI globalization/TZDIR,
trust app/both). The x64 managed leg is no longer pending for the container userland; it remains
feasibility-only (synthetic OpenHarmony managed pack + locally built ICU shared libraries) and
does not cover HAP/ArkUI/device validation or release GA. Details/hashes are in
`2026-12-24-ohos-x64-stage1-local-progress.md`.
