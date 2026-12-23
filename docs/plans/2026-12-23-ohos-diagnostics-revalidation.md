# OpenHarmony diagnostics revalidation (createdump / EventPipe / attach)

**Date:** 2026-12-23
**Status:** reconciliation + support matrix; CI device run `51343797080` revalidated step 1 (scoped JIT app-internal `createdump -f`), CI run `51351989683` ran host CLI probes for steps 2-4, and follow-up CI run `51355806403` passed the AOT negative control (step 5) on the current API 26 image (results in §7).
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
| JIT app-internal `createdump -f` | app/DiagClient starts `createdump`; parent dump | **Verified (scoped)** on current API 26 image (2026-12-23 CI run `51343797080`: 2,049,306,624-byte dump, `DUMP` header, exit=0, `hello-web jit device round PASS`) | aspnetcore completion §createdump; runtime D7/N2; CI run `51343797080` | Keep scope to app-internal JIT; external attach/SOS/ptrace remains unsupported |
| JIT crash-time minidump (`DOTNET_DbgEnableMiniDump=1`) | runtime signal/abort handler calls createdump | **Failed on host CLI/shell runner; HAP-sandbox unverified** (2026-12-23 CI run `51351989683`: failfast/segv createdump `open(/proc/<pid>/mem) FAILED Permission denied (13)`, no dump; HAP env injection not available) | `ohos-workload/test/diagnostics-probe`; CI run `51351989683` | Keep external runner only for crash-time dumps; HAP-sandbox crash-time path remains unverified |
| AOT dumps | NativeAOT has no CoreCLR/DAC; HAP does not stage `createdump` | **Unsupported**; AOT negative control passed (AOT HAP contains no `createdump`/`libcoreclr`/`libmscordaccore`; `DiagClient` reported `createdump missing` without crash) | aspnetcore completion §createdump; reassessment D7; CI run `51355806403` | Keep unsupported; use external runner/native crash logs |
| `dotnet-dump collect -p` external attach | diagnostics IPC / ptrace | **Unavailable via diagnostics IPC on current host** (2026-12-23 CI probe: `DiagnosticsClient.WriteDump` `ServerNotAvailableException`, no `dotnet-diagnostic-*` socket observed) | CI run `51351989683`; runtime N2/D7 | External glibc runner per `docs/ohos-glibc-runner-setup.md` |
| `dotnet-dump analyze` | offline analysis of a dump | **No dump source on device**; analysis on external runner possible | reassessment D7 | Use external dump path until revalidation succeeds |
| SOS / `dotnet-sos` / `dotnet-stack` external attach | ptrace/process_vm_readv / diagnostics IPC | **Unsupported/tools not installed; diagnostics IPC unavailable** (2026-12-23 probe) | CI run `51351989683`; runtime N2/D7 | External runner only |
| EventPipe / `dotnet-trace` | in-process diagnostics IPC or custom EventPipe session | **Unavailable via diagnostics IPC** (2026-12-23 probe: `StartEventPipeSession` `ServerNotAvailableException` with custom TMPDIR and default `/tmp`; no diagnostics socket observed; in-process EventPipe not tested) | CI run `51351989683` | Fallback hilog/host log; external runner |
| `dotnet-counters` / profiler attach | EventPipe/IPC/profiler attach | **Unsupported/unavailable as attach** (same diagnostics IPC failure, 2026-12-23) | CI run `51351989683` | External runner / hilog fallback |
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

- Step 1 passed on the current image (2026-12-23, see §6): support matrix wording is **"JIT
  app-internal `createdump -f` verified (scoped); external attach/SOS/ptrace unsupported"**,
  and `aspnetcore-ohos/docs/ohos-runtime-pack.md` + runtime D7/N2 carry the dated evidence.
- If a later image fails step 1 again: mark the pass **obsolete/environment-specific** and remove
  any promise of on-device dumps; keep external glibc runner + hilog/host logs as the only
  supported procedure.
- Steps 2-4 failed in the host CLI/shell runner probe (2026-12-23 run `51351989683`): keep the
  external glibc runner + hilog fallback for crash-time/external attach/EventPipe; HAP-sandbox
  crash-time/EventPipe remain unverified until env injection or a platform-supported path exists.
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
- This local probe was superseded by the CI device run `51343797080` on the same API 26 device
  (§6), which verified the scoped JIT app-internal `createdump -f` path; the follow-up host CLI
  probes in §7 confirmed crash-time minidump and diagnostics IPC/EventPipe limitations. External
  attach/SOS/ptrace and remaining diagnostics paths still use the external glibc runner + hilog
  fallback.

## 6. 2026-12-23 CI revalidation result (step 1 passed, scoped)

- **Run:** `springmin/aspnetcore-ohos` `ohos-aspnetcore-device` workflow run `51343797080`
  succeeded on device `127.0.0.1:44041` (UDID `8CC049C5...18054`, HAD-W32, current API 26
  image), `mode=jit`, `dump=true`, bundle `demo.example.com`, Huawei-signed `hello-web-jit.hap`.
- **Observed:** health OK; `/`, h2c HTTP/2, TLS+HTTP/2, HTTP/3 (`http_version=3`), `/sha1`,
  `/exec`, MVC `/api/ping`, Razor `/razor`, Blazor `/blazor/render` and `/blazor` negotiate,
  SignalR `/hub` WebSocket, `/ws` echo and `/diagnostics` all passed. `createdump` reported
  `Dump successfully written` with `exit=0`; the dump downloaded byte-exact
  (`2049306624 of 2049306624`) with header `DUMP`; the job ended
  `hello-web jit device round PASS`.
- **Scope:** this resolves the 2026-12-08 vs current-limitation conflict as a **JIT app-internal
  `createdump -f`** path (parent dump via the app's DiagClient), not external attach/SOS/ptrace
  and not AOT (NativeAOT has no CoreCLR/DAC and does not stage `createdump`).
- **Follow-up (2026-12-23):** steps 2-5 were probed/recorded in §7 (host CLI crash-time
  minidump and diagnostics-IPC/EventPipe failed; AOT negative control passed); step 6 fallback
  procedure remains documented. Keep the external glibc runner + hilog procedure as the
  documented default for steps 2-4.

## 7. 2026-12-23 CI probe results (steps 2-6)

**Runs:** `springmin/aspnetcore-ohos` `ohos-aspnetcore-device` workflow run `51351989683`
(`probe_diagnostics=true`, `mode=aot`, `diag_status=true`) for the host CLI probes, followed by
run `51355806403` (`mode=aot`, `diag_status=true`) for the AOT negative control; device
`127.0.0.1:44041` (HAD-W32, current API 26 image), host .NET 11.0.101/runtime 11.0.1 on
OpenHarmony arm64. The host CLI probes live in `ohos-workload/test/diagnostics-probe/` and run
outside the HAP app sandbox on the non-sandboxed runner; they are repeatable through the
workflow inputs `probe_diagnostics` and `diag_status` added in `fe03616427`. Run `51351989683`
also exposed an AOT negative-control ICU mismatch on the runner's 11.0.1 workload (which
predates the host ICU preloader); `run-device.sh` now builds the `--diag-status` HAP invariant
(`1826c55`) so the negative control isolates createdump/DAC absence, and the fresh AOT HAP
passed in `51355806403`.

- **Step 2 (JIT crash-time minidump): FAIL on host CLI/shell runner.** With
  `DOTNET_DbgEnableMiniDump=1`, `DOTNET_DbgMiniDumpType=4`, `DOTNET_DbgMiniDumpName=<work>/crash-%p.dmp`
  under `TMPDIR=<work>/tmp`, both `Environment.FailFast` and a SIGSEGV crash failed in
  `createdump`: `open(/proc/<pid>/mem) FAILED Permission denied (13)` / `Failure took 0ms`; no
  dump file was produced (`PROBE_RESULT crash_minidump=fail`). This is a host/shell-domain
  restriction, not a failure of the HAP app-internal createdump verified in §6; the HAP-sandbox
  crash-time path remains unverified because `aa start` has no environment injection.
- **Step 3 (external attach): FAIL, diagnostics IPC unavailable.** `DiagTool env` and
  `DiagTool dump` (`DiagnosticsClient.GetProcessEnvironment` / `WriteDump`) both raised
  `ServerNotAvailableException: Unable to connect to Process <pid>...`; no `dotnet-diagnostic-*`
  socket was observed under the custom `TMPDIR` or default `/tmp`. `dotnet-dump` / `dotnet-stack`
  / `dotnet-sos` tools are not installed on the host; the equivalent `DiagnosticsClient` probe
  records the expected attach failure, and the external glibc runner remains the fallback.
- **Step 4 (EventPipe / diagnostics IPC): FAIL, diagnostics IPC unavailable.** With a custom
  writable `TMPDIR` and with default `TMPDIR` unset, `StartEventPipeSession` for the `DiagProbe`
  EventSource raised `ServerNotAvailableException: Unable to connect to Process <pid>...`; no
  `.nettrace` data was produced (`PROBE_RESULT eventpipe_tmpdir=fail`,
  `PROBE_RESULT eventpipe_default_tmpdir=fail`). The failure is not solely a `/tmp` permission
  issue because both directories were writable; the diagnostics IPC listener is not reachable
  in this host CLI/runtime environment. In-process EventPipe without diagnostics IPC was not
  tested.
- **Step 5 (AOT negative control, run `51355806403`): PASS.** The fresh AOT HAP payload contains `libs/arm64-v8a/libhello-web.so` (plus host/`libmsquic`/`libc++_shared` and payload metadata) and no `createdump`/`libcoreclr`/`libmscordaccore`; it was built invariant (`-p:InvariantGlobalization=true`) to isolate the negative control from the 11.0.1 runner workload's ICU setup. With `--diag-status`, health/HTTP3/WebSocket checks passed, `DiagClient` reported `{"type":"dump","status":"createdump missing","exists":false}`, and the job ended `AOT negative control: createdump unavailable without crash` / `hello-web aot device round PASS`.
- **Step 6 (fallback smoke): DOCUMENTED.** `docs/ohos-glibc-runner-setup.md` was reviewed and
  remains the documented external glibc runner path for attach/dump workflows; no device change
  was made (the glibc runner workflow is not registered/running in this pass).
