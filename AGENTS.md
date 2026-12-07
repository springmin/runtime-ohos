# AGENTS.md — OpenHarmony .NET runtime fork (`runtime-ohos`)

**Scope:** `springmin/runtime-ohos`, a downstream fork of `dotnet/runtime` adding OpenHarmony support for HarmonyOS devices.
**Integration branch:** `feature/openharmony` (default remote HEAD). **Release lines:** `release/ohos-11.0.x`.
**Updated:** 2026-12-05. `main` is the fork baseline, not a pristine upstream mirror.

This is a C# / C++ / C / MSBuild monorepo built with Arcade. **It is not a Rust project** — no Cargo/clippy/rustfmt.

## Structure (only what matters for the port)

- `src/coreclr/` — CoreCLR runtime: `jit/`, `gc/`, `vm/`, `pal/`, `nativeaot/`, `System.Private.CoreLib/`.
- `src/libraries/` — ~218 packages: implementation in `src/`, contract in `ref/`, tests in `tests/`.
- `src/native/` — `libs/System.Native`, `libs/System.Security.Cryptography.Native`, `corehost/`, `eventpipe/`, `minipal/`.
- `src/mono/` — Mono; OpenHarmony does not use it.
- `eng/` — Arcade build; OHOS wiring lives mainly in `eng/build.sh`, `eng/native/configureplatform.cmake`, `eng/RuntimeIdentifier.props`, `eng/Subsets.props`, `eng/targetingpacks.targets`, and the portable RID graph.
- `src/tests/`, `src/installer/`, `src/tasks/`, `docs/`.

## Read first

- `.github/copilot-instructions.md` — upstream PR, CI, publication-authorization and AI-disclosure rules. Still authoritative.
- `.github/instructions/conventions.instructions.md` — scope, comments, duplication, naming, generated-file rules. Area files under `.github/instructions/` win over the general one.
- `.github/skills/build-and-test/SKILL.md` — **mandatory before any build/test**.
- `docs/area-owners.md` — who must sign off on an upstream PR.
- `docs/plans/scans/2026-10-14/review-lessons.md` — the review-derived checklist this file summarizes.
- Subdirectory `AGENTS.md` files: `src/libraries/`, `src/mono/`, `src/tests/`, `src/tools/`, `eng/common/`.

`docs/plans/` is a dated design/porting archive, not current spec. Read the specific plan you need; the index is huge and partly about sibling repositories.

## Fork-only work vs upstream work

`feature/openharmony` is the integration branch: it carries downstream-only fixes, merge commits and release plumbing. **Never open an upstream PR from it wholesale.** Prepare upstream PRs on focused `pr/ohos-*` branches based on `dotnet/runtime` main, one concern per PR. A fresh clone has only `origin`; add/fetch an `upstream` remote before basing or scanning upstream PR work (`scripts/ohos-conventions-scan.sh` defaults to `upstream/main`).

Known downstream-only changes — keep them out of upstream PRs and mark the commit subject `[fork-only]`:

- The `TARGET_OPENHARMONY` **LINUX alias** in `OperatingSystem.IsOSPlatform` (`417ab220532`) that makes on-device MSBuild treat OpenHarmony as Unix. Upstream PR #136211 was closed after review: the fix belongs in MSBuild's Unix detection, not CoreLib (`IsOSPlatform("linux")` must stay false upstream; `IsLinux()` stays true because `TARGET_LINUX`/the Linux PAL is used).
- NativeAOT static-OpenSSL staging: `scripts/build-ohos-aot-static-openssl.sh`, `OpenHarmonyStaticOpenSsl*` workload properties (`docs/plans/2026-11-04-ohos-nativeaot-static-openssl.md`).
- Dynamic app-local OpenSSL: frozen fork-only candidate, not a GA path and not for upstream (`docs/plans/2026-11-30-ohos-dynamic-openssl-decision.md`).
- The library TFM/sfx/shims mapping for the fork's pack layout (`LibrariesOpenHarmonySfxTfm` in `src/libraries/Directory.Build.props`, `src/libraries/Directory.Build.targets`, `src/libraries/shims/Directory.Build.props`). Upstream #136186 was closed for exactly this special case — keep it downstream.
- Fork CI/images (`ghcr.io/springmin/...`), `release/ohos-*` branches, install/codesign docs, and `docs/plans/**`.

## Upstream review rules (MANDATORY)

Distilled from the PR reviews on #132827, #132953, #134670, #135321, #135808, #135863, #136185, #136186, #136194, #136198, #136206, #136211, #136212 and #137328. Treat these as hard requirements for anything that may go upstream.

### Identity and naming

- Write **OpenHarmony** in code, comments, docs and PR text. Never use “HarmonyOS” or “HarmonyOS (OpenHarmony)” as the platform name; HarmonyOS is only a factual device/NDK context.
- Use the long-form identifiers consistently: `TARGET_OPENHARMONY`, `TargetsOpenHarmony`, `IsOpenHarmony()`, `CLR_CMAKE_TARGET_OPENHARMONY`, `OSPlatformName = "OPENHARMONY"`. Do not reintroduce `TARGET_OHOS`, `TargetsOhos`, `IsOhos`, or an `ohos` RID.
- Keep `ohos` only for external toolchain contracts: `ohos.toolchain.cmake`, `CMAKE_SYSTEM_NAME=OHOS`, `OHOS_NDK_HOME`, `OHOS_*` env vars, `aarch64-linux-ohos`. Add one short comment saying it is a toolchain contract; no verbose explanation.
- RID: `openharmony` / `openharmony-<arch>`, independent, top-level `#import: ["any"]`, **no** `linux` or `linux-musl` inheritance. Edit only `src/libraries/Microsoft.NETCore.Platforms/src/PortableRuntimeIdentifierGraph.json`; `runtime.json` is frozen.
- `TargetOS` is `openharmony` directly, like `freebsd`/`haiku`. Do not add `__PortableTargetOS` or a portable-OS remap for OpenHarmony.
- Platform checks use `OperatingSystem.IsOSPlatform("openharmony")` or `IsOpenHarmony()`, not string comparisons. Add `OPENHARMONY` to `OSPlatformName`; do not add a LINUX alias upstream (see fork-only section).
- RID/package identity must not pretend to be Linux. At the C/C++ compile level it is acceptable (and reviewed) to map the NDK's `OHOS` to Linux+musl (`CLR_CMAKE_HOST_LINUX_MUSL`, `TARGET_LINUX`, `TARGET_OPENHARMONY`); this is a local, documented decision, not an RID inheritance.

### Scope and design

- Prefer the existing platform precedent over new OpenHarmony-specific machinery: Android for seccomp/ifaddrs/bionic behavior, FreeBSD/Haiku for TFM/packaging, the shared `CommandLineHelpers` OS parser for `openharmony -> Linux`. Do not clone a second OHOS-only path.
- One concern per PR. No drive-by refactors, renames, whitespace noise, unrelated deletions, or bundling of contested changes. Split independent fixes out (the precedent is #134670 split from #132827).
- OpenHarmony is **CoreCLR + NativeAOT only**. Do not add Mono dependencies, Mono packs, Mono RIDs, or Mono subsets for it.
- No OpenHarmony-specific platform TFM or shims special case. Use the standard `$(NetCoreAppCurrent)-$(TargetOS)` flow like FreeBSD.
- Simplest solution wins. No speculative fallback, no dead code, no unused declarations, no diagnostic logging on hot or failure paths. Delete helpers/macros/strings left unused by a change.
- Comments explain current behavior and why, not history. No dates, lab notes, “what changed” narration, or comments that just restate code. One line when one line suffices; make the comment match the real condition.
- No new public API without an approved proposal; keep it `internal` until approved. Do not suppress warnings (`NoWarn`, `#pragma warning disable`) without a documented exit condition and no alternative.
- Consider NativeAOT parity for CoreCLR changes. Mono and CoreCLR native conventions differ; do not assume shared rules.

### Native / platform red lines

- OpenHarmony seccomp uses `SCMP_ACT_TRAP`: trapped syscalls are killed with `SIGSYS`, they never return an errno. Do **not** install a SIGSYS recovery handler or add errno-based fallbacks for these. Guard with `TARGET_OPENHARMONY` and use a bounded alternative.
- `close_range` is trapped on OpenHarmony. Use the `/proc/self/fd` + `getdents` walker, reusing the Android implementation where possible; track removal in dotnet/runtime#137191. `get_mempolicy`/`mbind` are also trapped — compile the NUMA paths out on OpenHarmony.
- In a `vfork`ed child, no `malloc`, no stdio, no allocation. Use stack buffers and async-signal-safe calls.
- Macros generated with `#cmakedefine01` (e.g. `HAVE_CLOSE_RANGE`) must be tested as `#if HAVE_X`, never `!defined(HAVE_X)` — the latter is always false and breaks other platforms.
- Executable-code allocation failure is not recoverable. Do not add a post-`Commit` fallback that just fails later; fail early/cleanly. For the double-mapping sandbox case, detect that the backing file cannot be made executable and disable W^X before allocation. Keep fallback paths silent; no disruptive logging.
- OpenSSL: do not add custom static plumbing, `-Wl,--exclude-libs`, or a sibling `dlopen` fallback. Use the existing `-portablebuild=false -staticLibLink` / `StaticOpenSslLinking` knobs. No OpenSSL binaries are redistributed by this repo. A HAP resolves app-provided libs through the normal `libs/<abi>` soname lookup.
- CMake workarounds need an upstream bug link and a removal condition (e.g. the `WHOLE_ARCHIVE` workaround until CMake 4.5). Keep `runtimeinfo` as a linked target; do not disable `NATIVE_LIBS_EMBEDDED` beyond the narrow Android precedent.
- Packs: map `openharmony` to Linux in the shared parser, use `_targetOS` and the shared RID lists, keep runtime packs ReadyToRun (not IL-only), and do not break Mono `browser-wasm`.
- Crossgen2: update the full supported-OS set consistently; never add an OS token that `GetTargetOS` does not support.

### Process and review etiquette

- Answer a whole review round in one push; do not push one commit per comment. Never force-push, squash pushed commits, or rewrite a PR branch unless explicitly instructed.
- Verify before claiming. Build the touched subset, run the relevant tests, and state exactly what ran and what did not. Do not use CI to discover whether the code builds; batch fixes into one push.
- A reviewer question is not a change request. Clarify intent before deleting code — the OpenSSL sibling fallback was removed on a misread and had to be restored (#136194).
- One area owner's approval is not whole-PR approval. A multi-area PR needs sign-off from every affected area owner; split by area if that stalls.
- Do not rerun CI to decide whether a failure is unrelated. Use Build Analysis / `ci-analysis` / `create-kbe`; reruns are forbidden in Agent Merge.
- New CI legs belong in the `runtime-community` pipeline unless there is a specific reason for the main pipeline.
- Upstream issues, PRs and comments require explicit authorization. Include the AI-generated disclosure, and verify every AI-drafted reply against the pushed code and CI state.

## Build and verify (OpenHarmony)

The primary runtime build is a **cross-build from Linux**; on-device self-hosted runners are for repro/validation, not the main build. Use the pinned container image and exact environment from `.github/workflows/ohos-cross-build.yml`; it stages ICU/OpenSSL into the NDK sysroot. Do not reconstruct the environment by hand.

```bash
# Restore + build the runtime (subset defaults to clr.runtime in CI)
./build.sh clr.runtime -c release -arch arm64 -cross -os openharmony -restore
./build.sh clr.runtime -c release -arch arm64 -cross -os openharmony

# Faster native-only loop
./build.sh libs.native -c release -arch arm64 -cross -os openharmony -restore

# Pre-submission gates
bash scripts/ohos-conventions-scan.sh --base origin/main feature/openharmony
python3 src/coreclr/scripts/jitformat.py -r . -o linux -a x64   # JIT C++ formatting
markdownlint "**/*.md"                                          # MD009 only
```

- `OHOS_NDK_HOME` must point at the OpenHarmony NDK; the build uses its `native/build/cmake/ohos.toolchain.cmake`. ICU and OpenSSL must be visible in the sysroot or passed via the workflow's `-cmakeargs`.
- For a touched C file, also compile it directly with the OHOS clang (`--target=aarch64-linux-ohos`, `-Werror`) to catch `-Wunused-macros` / `-Wunused-function` before pushing (the #136194 precedent).
- `shim-ohos-check.yml` proves the shared crypto shim is static OpenSSL with no global crypto lock; `shim-linux-check.yml` proves the OHOS-only guards did not regress Linux. Run or mimic both when touching `System.Security.Cryptography.Native` or `eng/native/configure*`.
- Build outputs go to `artifacts/`. The repo-local SDK bootstraps into `.dotnet/` via `./dotnet.sh`; never use the system `dotnet`.
- A baseline build is required before incremental builds/tests; missing it causes “missing testhost”/shared-framework errors.
- If multiple agents share the checkout, commit only your paths with `sh scripts/commit-paths.sh -m "<msg>" -- <path>...`; it refuses to sweep in concurrently staged work.

## Tests and formatting

```bash
# CoreCLR test tree (NEVER `dotnet test` on src/tests)
src/tests/build.sh -h
src/tests/run.sh x64 checked

# Library tests
cd src/libraries/<Pkg>/tests && dotnet build /t:Test
#   single method: /p:XunitMethodName=Ns.Class.Method
#   single class:  /p:XUnitOptions="-class Ns.Class"
#   outer loop:    /p:TestScope=outerloop
```

Warnings-as-errors is ON by default (`TreatWarningsAsErrors=false` to disable). `LangVersion=preview`, `AnalysisLevel=preview`. Analyzer severities live in `eng/CodeAnalysis.src.globalconfig`; do not scatter per-file suppressions. Use `DOTNET_` env vars, never `COMPlus_`.

## Inherited hard rules and gotchas

- **Never edit `eng/common/`** — synced from dotnet/arcade (OHOS support went through dotnet/arcade#17608). **Never hand-edit generated files** (`*_generated.h`, `corinfoinstructionset.h`, `crsttypes_generated.h`, `WasiPoll*.cs`, `XmlValueConverter.cs`, etc.).
- **`runtime.json` is frozen**; only the portable RID graph may carry OpenHarmony. Do not modify layout-critical structs (`host_interface.h`, `sbuffer.h`, `Thread.Mono.cs`) or add config switches to sections marked “DO NOT ADD ANY MORE CONFIG SWITCHES”.
- Library solutions are generated by `src/libraries/GenerateLibrariesSln.ps1`; there is no single root `.sln`. Shared managed source lives in `src/libraries/Common/`, included via `$(CommonPath)`/`$(CommonTestPath)`, not project references.
- `src/libraries/System.Private.CoreLib` is the runtime’s core library; each runtime (CoreCLR/Mono) has its own copy. CoreCLR runtime tests are under `src/tests/`; library tests are under `src/libraries/<Pkg>/tests/`.
- CI upstream is Azure DevOps (`eng/pipelines/`); the fork adds GitHub Actions: `ohos-cross-build.yml`, `shim-ohos-check.yml`, `shim-linux-check.yml`, `ohos-runtime-repro.yml`, `csc-*.yml`, `maui-core-build.yml`.
- Port tracking: dotnet/runtime#132866. Review-derived compliance report: `docs/plans/2026-09-23-ohos-pr-review-compliance.md` (R1–R11).
