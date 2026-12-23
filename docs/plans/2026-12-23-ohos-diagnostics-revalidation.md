# OpenHarmony diagnostics revalidation (createdump / EventPipe / attach)

**Date:** 2026-12-23
**Status:** document reconciliation + revalidation checklist; no new device run in this pass.
**Related:** `2026-12-22-ohos-longterm-platform-schedule.md` (L3, stream E),
`2026-12-21-ohos-openbsd-model-reassessment-api20-23-26.md` (D7/N2),
`aspnetcore-ohos/docs/plans/2026-12-07-ohos-aspnetcore-completion.md` (createdump),
`docs/ohos-glibc-runner-setup.md`.

## 1. The conflicting evidence

- **Historical success (aspnetcore, 2026-12-08):** `run-device.sh --mode jit --dump` started the
  host listener on port 5090; the app's hand-written `DiagClient` streamed status and the
  `createdump -f <path>` output; on device it reported `Dump successfully written` and a
  2,044,538,880-byte minidump with heap in 8.1 s. `createdump` dumps its parent process and
  accepts no target PID; AOT is excluded because NativeAOT has no CoreCLR/DAC and the HAP does
  not stage `createdump`.
- **Current platform-limitation record (runtime, 2026-10-05 / 2026-12-20 / 2026-12-21):**
  device sandbox (`ptrace`/`process_vm_readv` restrictions) prevents on-device
  ptrace/createdump/debugger/SOS core dumps; the supported fallback is an external glibc x64
  runner + hilog/host logs + optional in-process crash report. The aspnetcore runtime-pack doc
  explicitly says the 2026-12-08 success must be revalidated before promising on-device dumps.

The likely reconciliation is scoped rather than all-or-nothing: the 2026-12-08 run used an
**app-internal JIT/DiagClient invocation** (`createdump` executed in the app context, not an
external debugger attaching to the app), while the runtime limitation notes describe
**external attach/ptrace/debugger/SOS dumps** on the current image. That distinction is a
hypothesis until re-tested on the current API 26 image and signing/domain conditions.

## 2. Support matrix (current claim boundary)

| Capability | Mechanism | Current status | Evidence | Revalidation / fallback |
| --- | --- | --- | --- | --- |
| JIT app-internal `createdump -f` | app/DiagClient starts `createdump`; parent dump | **Unverified / conflicting** (2026-12-08 pass, later limitation note) | aspnetcore completion §createdump; runtime D7/N2 | Re-run on API 26 current image, record signing domain, env, dump size/validation; if pass, scope claim to JIT app-internal only |
| JIT crash-time minidump (`DOTNET_DbgEnableMiniDump=1`) | runtime signal/abort handler calls createdump | **Unverified** | same createdump path; no current device result | Test crash/abort with output under `TMPDIR`/filesDir; if fail, keep external runner only |
| AOT dumps | NativeAOT has no CoreCLR/DAC; HAP does not stage `createdump` | **Unsupported** | aspnetcore completion §createdump; reassessment D7 | Keep unsupported; use external runner/native crash logs |
| `dotnet-dump collect -p` external attach | diagnostics IPC / ptrace | **Unsupported on current sandbox** | runtime N2/D7; platform limitations | Do not claim; external glibc runner per `docs/ohos-glibc-runner-setup.md` |
| `dotnet-dump analyze` | offline analysis of a dump | **No dump source on device**; analysis on external runner possible | reassessment D7 | Use external dump path until revalidation succeeds |
| SOS / `dotnet-sos` / `dotnet-stack` external attach | ptrace/process_vm_readv / diagnostics IPC | **Unsupported on current sandbox** | runtime N2/D7 | External runner only |
| EventPipe / `dotnet-trace` | in-process diagnostics IPC or custom EventPipe session | **Unverified**; may avoid ptrace but IPC/tmp/socket policy needs test | no current device evidence | Test `dotnet-trace`/EventPipe session on API 26 with `TMPDIR`; fallback hilog/host log |
| `dotnet-counters` / profiler attach | EventPipe/IPC/profiler attach | **Unverified/unsupported as attach** | same sandbox boundary | External runner / hilog fallback |
| External glibc x64 runner | glibc dotnet + dotnet-dump/SOS, panic dumps, ptrace | **Supported fallback** | `docs/ohos-glibc-runner-setup.md` | Keep as the supported diagnostics procedure |

## 3. Revalidation procedure (API 26 device; runs when device access is scheduled)

Record for every run: device model/UDID, OS build (`param get const.ohos.apiversion` + version),
SDK/runtime build SHA, HAP signing/domain (debug/release), `DOTNET_*` env, and whether the output
file is readable from app `filesDir`/host export.

1. **JIT createdump smoke**
   - Run `aspnetcore-ohos` `run-device.sh --mode jit --dump` (or the current equivalent) and
     capture `Dump successfully written`, size, and file header; validate with `dotnet-dump
     analyze` on the external glibc runner if a dump is produced.
   - Try both the signed debug profile and the normal install profile to see whether
     signing/domain changes the result.
2. **JIT crash-time minidump**
   - Set `DOTNET_DbgEnableMiniDump=1`, `DOTNET_DbgMiniDumpType=4`,
     `DOTNET_DbgMiniDumpName=<writable path>`; trigger a controlled crash in a test JIT app;
     check file creation and hilog diagnostics.
3. **External attach expectations**
   - From shell/external host, run `dotnet-dump collect -p <pid>` / `dotnet-stack` /
     `dotnet-sos install`; record permission/seccomp error (expected failure) and confirm no
     misleading success.
4. **EventPipe / diagnostics IPC**
   - Start a JIT app with `DOTNET_EnableDiagnostics=1` (default) and test a short
     `dotnet-trace collect` or in-process `EventPipe` session; record whether `/tmp` socket
     restrictions require `TMPDIR` and whether events arrive.
5. **AOT negative control**
   - Confirm AOT HAP has no `createdump`/CoreCLR/DAC and reports unavailable rather than
     crashing.
6. **Fallback smoke**
   - Confirm external glibc runner steps from `docs/ohos-glibc-runner-setup.md` remain the
     documented path (no device change).

## 4. Decision rules

- If step 1 passes on the current image: update support matrix wording to **"JIT app-internal
  `createdump -f` verified (scoped); external attach/SOS/ptrace unsupported"**, and update
  `aspnetcore-ohos/docs/ohos-runtime-pack.md` + runtime D7/N2 with the dated evidence.
- If step 1 fails: mark the 2026-12-08 result as **obsolete/environment-specific** and remove
  any promise of on-device dumps; keep external glibc runner + hilog/host logs as the only
  supported procedure.
- EventPipe/crash-report fallback remains optional generic work (2027-03–06) only if the
  support/product need is confirmed; do not add fork-only public ABI.
- No runtime code changes are proposed by this pass.

## 5. 2026-12-23 local device probe (blocked before app run)

- Local `hdc` target `127.0.0.1:44041` is reachable and reports `const.ohos.apiversion=26`,
  device model `HAD-W32`, `HarmonyOS localhost` / kernel `HongMeng Kernel 1.13.0` (UDID
  `8CC049C5...18054`).
- The existing `demo.example.com` installation on the device is the HostApp-style build
  (installed 2026-12-22); installing the archived `ohos-workload/test/hello-web/out/hello-web-jit.hap`
  fails with `code:9568263 error: install version downgrade`. The archived HAP's `DiagClient`
  did not connect when starting the installed `demo.example.com` package.
- To avoid removing an existing installed app without confirmation, this pass did **not**
  uninstall `demo.example.com`. Revalidation remains pending until either:
  1. a fresh JIT hello-web HAP is built/signed with a distinct bundle name (or the existing
     bundle's install is approved for replacement), then steps 1-6 above are run; or
  2. a device/OS image is chosen that already has the test HAP available.
- This does not change the documented resolution rule: keep external glibc runner + hilog as
  the safe default until the scoped JIT createdump path is revalidated.
