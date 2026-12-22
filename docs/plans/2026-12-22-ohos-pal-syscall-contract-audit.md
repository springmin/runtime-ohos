# OpenHarmony PAL / syscall contract audit (2026-12-22)

**Baseline:** runtime-ohos `feature/openharmony` @ `162ca35b42d` (working tree includes this
audit).
**Sources:** `2026-09-01-ohos-syscall-audit.md` (device/seccomp evidence through Addendum 5),
`2026-10-05-ohos-platform-limitations.md`, current source guard scan.
**Standard:** upstream-quality audit — each guard is classified as POSIX/musl inherited,
Linux-specific (verified/fallback), or OpenHarmony-specific requirement; platform-only
workarounds stay minimal and documented. No blanket `TARGET_LINUX` removal.

## 1. Summary

- **No new generic runtime code change is required from this audit**. The previously identified
  real syscall hazards are already handled in the active tree: `close_range` and
  `get_mempolicy`/NUMA are guarded for OpenHarmony; `inotify_init1` is allowed and its old guard
  was removed; `rseq`/`clone3`/`openat2`/`epoll_pwait2`/`signalfd4`/`io_uring_setup` either have
  musl/runtime fallbacks or are irrelevant/denied in the app domain.
- **Documentation correction found:** `Addendum 3` of `2026-09-01-ohos-syscall-audit.md` says
  the `close_range` fallback is a per-fd `fcntl` sweep. Current `System.Native/pal_process.c`
  implements `SetCloexecForOpenFds()` using `/proc/self/fd` + `getdents64` (shared with Android)
  and iterates only open descriptors. Addendum 6 records the correction.
- **Current fork delta in the scanned native areas** (vs `upstream/main` merge base) is tiny:
  `pal_signal.c` adds `#include <pthread.h>` (generic build fix candidate; the same fork commit
  `a2477ccb0e4` also adds `<pthread.h>` to `pal_err.c`/`pal_hmac.c` in
  `System.Security.Cryptography.Native` because the OHOS NDK sysroot does not provide the
  transitive include), and `ds-portable-rid.c` adds a comment. The OpenHarmony guards (including
  `pal_process.c`, `pal_interfaceaddresses.c`, `numasupport.cpp`) are present in the current
  tree; keep them minimal and upstreamable rather than adding platform-wide `TARGET_LINUX`
  replacements.
- **Upstream-ready follow-ups from this audit are tests/CI and header hygiene fixes**, not new
  platform behavior: add runtime community CI coverage for the existing PAL/native paths (L9),
  add/adjust PAL or Process handle-inheritance tests if maintainers accept them, and upstream
  the `<pthread.h>` self-contained include change (fork commit `a2477ccb0e4`, three files:
  `pal_signal.c`, `pal_err.c`, `pal_hmac.c`) if it is still absent from `main` at PR time.
  That is a generic one-topic make-headers-self-contained change suitable for upstream review.

## 2. `TARGET_LINUX` source-file audit (23 C/C++/H/S files)

`git grep -l 'TARGET_LINUX' -- '*.c' '*.cpp' '*.h' '*.mm' '*.S'` returns 23 files. Build/config
files (18 cmake/props files) are listed separately in §3; they do not change runtime ABI.

| # | File | TARGET_LINUX use | Classification / OpenHarmony status | Action |
| --- | --- | --- | --- | --- |
| 1 | `src/coreclr/gc/unix/gcenv.unix.cpp` | cgroup memory limit/usage (`/proc/self/statm`), cache sysfs heuristic, ARM64 VA probe (`MAP_FIXED_NOREPLACE`), NUMA branch gated by `g_numaAvailable` | Linux paths verified available in app policy in prior audit; NUMA disabled via `numasupport.cpp`; mmap/proc/statm work. Cache sysfs read is best-effort with heuristic fallback. | Keep; add/retain GC memory/VA probe regression in runtime/container tests. No new OHOS guard needed. |
| 2 | `src/coreclr/gc/unix/numasupport.cpp` | `get_mempolicy`/`mbind` paths | Already explicitly excluded with `!defined(TARGET_OPENHARMONY)` (verified SIGSYS prevention) | Done; keep exclusion. |
| 3 | `src/coreclr/inc/crosscomp.h` | platform/arch definitions (`TARGET_LINUX` inherited alongside `TARGET_OPENHARMONY`) | Intentional Linux/musl platform identity model; no syscall/path behavior | No change; document inheritance as deliberate. |
| 4 | `src/coreclr/minipal/Unix/doublemapping.cpp` | `memfd_create` fallback/syscall and double mapping | `memfd_create` allowed on device; W^X/double mapping behavior documented in platform limitations; no extra syscall | Keep; rely on existing device/W^X evidence; no new guard. |
| 5 | `src/coreclr/nativeaot/Runtime/eventpipe/ep-rt-aot.cpp` | `/proc/self/cmdline` read for diagnostics command line | `/proc/self/cmdline` available; path read only; failure returns empty string | Keep; optional test in runtime/container smoke. |
| 6 | `src/coreclr/nativeaot/Runtime/unix/PalUnix.cpp` | ELF build-id/PT_LOAD via `dl_iterate_phdr`, pthread Tls key, thread attach | Generic Linux/ELF paths; no blocked syscall added (pthread/ELF supported) | Keep; covered by existing NativeAOT E2E; no change. |
| 7 | `src/coreclr/vm/cdacstress.cpp` | stress-only Linux process/thread paths | Diagnostic stress mode, not production path | N/A for release; no change. |
| 8 | `src/coreclr/vm/riscv64/asmhelpers.S` | RISC-V asm | Not applicable to OpenHarmony arm64 release | N/A; no change. |
| 9 | `src/coreclr/vm/threadstatics.cpp` | ARM64 musl TLS workaround excluded for `TARGET_OPENHARMONY` | Explicit `!defined(TARGET_OPENHARMONY)` added; current device runs | Done; keep guard. |
| 10 | `src/mono/mini/mini-arm.h` | Mono ARM header | Not in .NET 12 OpenHarmony release path | N/A; no change. |
| 11 | `src/native/corehost/hostpolicy/deps_format.cpp` | host RID fallback list includes `linux-musl`/`linux` for `TARGET_LINUX_MUSL` | `HOST_RID_PLATFORM`/`openharmony` entry precedes fallback; RID graph carries openharmony; no blocked syscall | Keep; verify host RID fallback in existing host tests when `deps_format` changes. |
| 12 | `src/native/eventpipe/ds-portable-rid.c` | `PORTABLE_RID_OS "openharmony"` branch | Explicit `TARGET_OPENHARMONY` branch (comment-only fork delta) | Done; no change. |
| 13 | `src/native/external/llvm-libunwind/include/__libunwind_config.h` | LLVM libunwind target LINUX definition | Generic ELF/unwind configuration; unwinding works on device (`libunwind` path) | Keep; no change. |
| 14 | `src/native/libs/System.Native/pal_io.c` | `memfd_create` kernel-version guard; `statfs` f_type locking check | `memfd_create` allowed; `statfs`/fstatfs available; no seccomp-trapped syscall | Keep; include in PAL/container smoke. |
| 15 | `src/native/libs/System.Native/pal_threading.c` | low-level futex wait/wake via `SYS_futex` | `futex` is in app allowlist (`@priority`); runtime start/threading verified on device | Keep; no new guard; existing threading tests cover. |
| 16 | `src/native/libs/System.Native/pal_time.c` | `CLOCK_BOOTTIME`/`CLOCK_REALTIME_COARSE` boot-time computation | Clocks available in runtime; no blocked syscall observed | Keep; optional clock probe regression. |
| 17 | `src/native/libs/System.Security.Cryptography.Native/openssl.c` | ARM32 distro-agnostic 32-bit time_t path | `TARGET_ARM` + `TARGET_LINUX` only; arm32 parked; not OpenHarmony arm64 | N/A/keep; no change. |
| 18 | `src/native/libs/System.Security.Cryptography.Native/opensslshim.c` | ARM32 OpenSSL gmtime/time_t path; dlopen shim has separate `TARGET_OPENHARMONY` branches | `TARGET_ARM` Linux path N/A; OpenHarmony-specific sibling-path loading is explicit and documented | Keep; no new `TARGET_LINUX` change. |
| 19 | `src/native/libs/System.Security.Cryptography.Native/opensslshim.h` | ARM32 32-bit time_t declarations | N/A for arm64 OpenHarmony | N/A; no change. |
| 20 | `src/native/libs/System.Security.Cryptography.Native/pal_x509.c` | ARM32 path; plus explicit `TARGET_OPENHARMONY` hook/rebuild-chain integration | Platform integration explicit; default backend stays OpenSSL; API20/23/26 fallback tested | Keep; no new syscall guard. |
| 21 | `src/native/minipal/descriptorlimit.c` | `TARGET_LINUX_MUSL` skips raising RLIMIT_NOFILE (Alpine debug workaround) | Musl inheritance; `prlimit64` allowed in app policy; runtime works with current descriptors | Keep; document as intentional musl behavior; add a descriptor-limit smoke test if a bug is reported. |
| 22 | `src/tests/native/eventpipe/ep-rt-test.c` | EventPipe native test | Test-only; generic Linux path | No product change. |
| 23 | `src/tests/native/eventpipe/ep-rt-tests.c` | EventPipe native test | Test-only; generic Linux path | No product change. |

## 3. Build/config TARGET_LINUX surface (18 files, non-ABI)

`eng/native/{configurecompiler,configureplatform,configuretools}.cmake`,
`src/coreclr/dlls/mscoree/coreclr/CMakeLists.txt`, `src/coreclr/gc/unix/configure.cmake`,
`src/coreclr/jit/CMakeLists.txt`, `src/coreclr/nativeaot/Runtime/CMakeLists.txt`,
`src/coreclr/pal/src/CMakeLists.txt`, `src/coreclr/pal/src/configure.cmake`,
`src/coreclr/pal/tests/palsuite/.../CMakeLists.txt`, `src/native/corehost/CMakeLists.txt`,
`src/native/corehost/apphost/static/CMakeLists.txt`,
`src/native/external/{libunwind,libunwind/src,libunwind,zlib-ng}.cmake`,
`src/native/libs/{CMakeLists.txt,System.Native/extra_libs.cmake,configure.cmake}`,
`src/native/libs/System.Net.Security.Native/extra_libs.cmake`,
`src/native/libs/System.Security.Cryptography.Native/CMakeLists.txt`.

Verdict: OpenHarmony is recognized as a Linux/musl-derived target plus explicit
`CLR_CMAKE_TARGET_OPENHARMONY` conditions (crypto static archive paths, gcc_s/pthread/rt link
exclusion, crossgen2/ILCompiler build, native libs subsets). No blanket replacement needed;
changes remain small and upstreamable per component.

## 4. OpenHarmony-specific handling (current active tree)

| File/area | Handling | Evidence / status |
| --- | --- | --- |
| `pal_process.c` `close_range` / fd inheritance | `TARGET_OPENHARMONY`/Android use `/proc/self/fd` + `getdents64` (`SetCloexecForOpenFds`), no trapped `close_range` | Old Addendum 3 describes fcntl sweep; **current code is getdents64 enumeration — Addendum 6 corrects it**. O_EXEC/FD inheritance process gates exercised by `hello-web /exec` on JIT+AOT devices and Process handle tests. |
| `numasupport.cpp` | Excludes NUMA `get_mempolicy`/`mbind` paths on OpenHarmony | Verified SIGSYS prior audit; runtime boots with GC on device. |
| `pal_process.c` / `pal_io.c` | `inotify_init1` guard removed; FileSystemWatcher uses inotify normally | Device acceptance 2026-09-13 (ASP.NET reload); no whitelist request needed. |
| `pal_interfaceaddresses.c` | Inline `ethtool_cmd_speed` composition for OHOS/Android UAPI headers (no inline helper) | Present in current tree and `upstream/main` ref; compile/device network enumeration works. No extra fork patch needed. |
| `pal_signal.c` | Adds `#include <pthread.h>` | Current fork diff vs `upstream/main` merge base is one generic include; candidate one-line upstream cleanup if still needed on current `main` (verify before PR). |
| `threadstatics.cpp` | Excludes ARM64 musl TLS workaround on OpenHarmony | Already upstream-shaped guard; ARM64 runtime works on device. |
| `pal_time.c` / `Threading` / `Process` path | `/proc`/`/sys` critical paths, futex, timer fds, inotify, memfd verified usable | Prior device probes + standard runtime/Web/MAUI validation. |

## 5. Upstream-ready follow-ups (do not block current fork)

1. **CI/test additions (L9):** propose runtime community CI legs running existing native/PAL
   smoke and x64/arm64 cross-build coverage; include `System.Native` handle-inheritance/Process
   tests and `System.Globalization.Native` loader tests in downstream first, then upstream if
   maintainers accept runner requirements.
2. **Generic header include candidate:** fork commit `a2477ccb0e4` ("Include <pthread.h> where
   pthread APIs are used without it") adds self-contained `<pthread.h>` includes to
   `System.Native/pal_signal.c`, `System.Security.Cryptography.Native/pal_err.c`, and
   `System.Security.Cryptography.Native/pal_hmac.c` (OHOS NDK lacks the transitive include).
   Verify against current `upstream/main`; if still absent, submit as a single-topic upstream PR
   (owner: runtime-upstream; target window 2027-02–2027-04 under long-term schedule L2/L9).
3. **Generic test candidate:** add/confirm a runtime test for fd inheritance fallback behavior
   where it can run without seccomp (e.g., force the `/proc/self/fd` path in a test build), so
   the `/proc/self/fd` + `getdents64` logic has portable CI coverage. Keep platform seccomp
   assertions downstream.
4. **Documentation:** update support matrix to state clearly that `/etc/os-release` is absent,
   `close_range`/`get_mempolicy`/`rseq`/`openat2`/`epoll_pwait2` behavior, and that app-domain
   seccomp addendum 5 is authoritative over shell-domain probes. Add `pal_time` clock probe and
   descriptor-limit smoke only if regressions appear.

## 6. Verification / evidence

- Prior device evidence: `2026-09-01-ohos-syscall-audit.md` Addenda 1–5 (syscall table,
  inotify correction/acceptance, close_range notes, shell vs app seccomp policy).
- Current source scan: 23 C/C++/H/S files and 18 build/config files with `TARGET_LINUX`; active
  `TARGET_OPENHARMONY` guards listed in §4.
- Current fork delta in scanned native areas vs `upstream/main` merge base: `pal_signal.c`
  (+`<pthread.h>`) and `ds-portable-rid.c` (comment) plus broader files outside this audit
  (OpenSSL/X.509/CMake/workload policy); keep D work focused on generic PAL/syscall behavior.
- No code changes were made in this pass because no new generic bug was found; the only doc
  correction is `2026-09-01-ohos-syscall-audit.md` Addendum 6.
