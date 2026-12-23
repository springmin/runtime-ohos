# PAL `<pthread.h>` upstream candidate — withdrawn (2026-12-23)

**Status:** **withdrawn; no upstream PR was opened.** The local candidate branch
`prep/upstream-pal-pthread-includes` (commit `43c995ec554`, based on local `upstream/main`)
was deleted after read-only verification against current upstream `main`.
**Related:** `2026-12-22-ohos-pal-syscall-contract-audit.md`,
`2026-10-14` scan report `docs/plans/scans/2026-10-14/report-na-native-libs.md` item 11.

## Why it was prepared

The PAL audit originally carried forward fork commit `a2477ccb0e4` ("Include `<pthread.h>`
where pthread APIs are used without it") as a possible generic upstream header-hygiene PR for
`pal_signal.c` and `pal_err.c` (the fork commit also touched `pal_hmac.c`).

## Why it was withdrawn

Read-only verification of `dotnet/runtime@main` `9ab2f025191d4acbd4be4b390ee2054933a535a0`
on 2026-12-23 showed both proposed includes are redundant:

| File | Current upstream `main` include chain | Result |
| --- | --- | --- |
| `src/native/libs/System.Native/pal_signal.c` | includes `<minipal/thread.h>`; `minipal/thread.h` includes `<pthread.h>` under `#ifndef HOST_WINDOWS` | direct include redundant |
| `src/native/libs/System.Security.Cryptography.Native/pal_err.c` | includes `pal_err.h`; `pal_err.h` line 8 includes `<pthread.h>` (since `45a9548644f`, 2022) | direct include redundant |
| `src/native/libs/System.Security.Cryptography.Native/pal_hmac.c` | already includes `<pthread.h>` on main from merged PR `dotnet/runtime#134058` (2026-10-01) | already fixed upstream |

The 2026-10-14 scan report had already flagged `pal_signal.c` as a redundant include; the
current check extends that to `pal_err.c`. Opening the PR would fix no current upstream build
failure and would likely receive an "unnecessary code" objection under the prior OpenHarmony
PR review practice (`#136194`).

## Interaction with prior and open PRs (read-only check)

- `dotnet/runtime#134058` (merged 2026-10-01, approved by `jkotas`/`vcsjones`) fixed
  `pal_hmac.c` only; no file conflict, and it is the reason `pal_hmac.c` is already covered.
- `dotnet/runtime#139424` (open) touches `CommandLineHelpers.cs` and
  `ResolveReadyToRunCompilers.cs`; no overlap.
- `dotnet/runtime#137763` (open, `Decode OpenSSL errors with the loaded layout`) modifies
  `pal_err.c` near the same include block; the withdrawn candidate avoids any overlap.
- Other open PRs (`dotnet/sdk#57618`, `dotnet/arcade#17948`,
  `dotnet/dotnet-buildtools-prereqs-docker#1863`) are in other repositories.

## Fork cleanup

Commit `11ecd9874c2` (`native: drop redundant pthread.h includes from PAL sources`) removes the
two redundant includes from `feature/openharmony`. `pal_hmac.c` keeps its upstream-present
`<pthread.h>` include. The three scanned files now match upstream `main` exactly; the
`ds-portable-rid.c` comment remains the only fork delta in the audited native areas.

No upstream PR/comment/branch/tag was created, and no further `<pthread.h>` upstream candidate
should be opened from this item.
