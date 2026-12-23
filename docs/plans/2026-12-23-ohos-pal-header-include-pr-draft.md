# PAL `<pthread.h>` self-contained include — upstream PR draft (local prep)

**Date:** 2026-12-23
**Status:** local candidate branch prepared; **no upstream PR/comment/branch/tag was created or
modified**. Upstream submission requires explicit user confirmation.
**Related:** `2026-12-22-ohos-pal-syscall-contract-audit.md` §5 item 2,
`2026-12-22-ohos-longterm-platform-schedule.md` (L2).

## 1. Scope and upstream verification

The PAL audit identified fork commit `a2477ccb0e4` ("Include `<pthread.h>` where pthread APIs are
used without it") as a generic, upstream-shaped header hygiene change. Read-only verification
against upstream `dotnet/runtime` `main` on 2026-12-23 (`9ab2f025191d4acbd4be4b390ee2054933a535a0`)
found:

| File | Current upstream `main` | Action |
| --- | --- | --- |
| `src/native/libs/System.Native/pal_signal.c` | no direct `<pthread.h>` include; uses `pthread_mutex_t`, `pthread_self`, `pthread_create`, `pthread_attr_*` | add `#include <pthread.h>` |
| `src/native/libs/System.Security.Cryptography.Native/pal_err.c` | no direct `<pthread.h>` include; uses `pthread_mutex_lock`/`pthread_mutex_unlock` in the error-string table path | add `#include <pthread.h>` |
| `src/native/libs/System.Security.Cryptography.Native/pal_hmac.c` | already includes `<pthread.h>` (line 9) | no change needed |

So the upstream candidate is **two files** (not the three-file fork commit): `pal_hmac.c` is
already fixed on current `main`.

## 2. Local candidate branch

- Branch: `runtime-ohos:prep/upstream-pal-pthread-includes` (local only)
- Base: local `upstream/main` @ `426a7e17bb8` (2026-12-19); rebase onto current upstream
  `main` (`9ab2f025...`) before opening a PR.
- Commit: `43c995ec554` — `Include <pthread.h> in PAL sources using pthread APIs`
- Diff:
  - `pal_signal.c`: add `#include <pthread.h>` in the system header block after `<errno.h>`;
  - `pal_err.c`: add `#include <pthread.h>` after the local includes.
- No platform `#ifdef`, no behavior change, no fork-only implementation detail.

## 3. Local validation

- `git diff --check` passed.
- Header-use inspection: `pal_signal.c` references pthread mutex/thread APIs; `pal_err.c`
  references pthread mutex APIs; both includes are directly required for self-contained C
  compilation on libc sysroots that do not provide them transitively.
- No runtime native build/test was run locally yet; before submission run the Linux/OpenHarmony
  native-libs build or rely on upstream CI once a PR is permitted.

## 4. Suggested upstream PR text (generic)

Title: `Include <pthread.h> in PAL sources that use pthread APIs`

Body:

> `pal_signal.c` and `pal_err.c` use pthread mutex/thread APIs without directly including
> `<pthread.h>`, relying on transitive headers that not every libc sysroot provides. Add the
> direct includes to make these PAL sources self-contained. `pal_hmac.c` already includes
> `<pthread.h>` on main. No behavior change.

## 5. Schedule / guardrails

- Target window: 2027-02–2027-04 (L2 generic fix PR window) after user confirmation.
- No upstream action was taken; do not push to `dotnet/runtime` or comment on an existing PR
  without confirmation.
- Keep the branch local until submission; the fork `feature/openharmony` history is untouched
  by this local-only branch.
