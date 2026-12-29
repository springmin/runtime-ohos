# Post-Arcade rollout, #17948 review replies, and upstream/fork prep

**Date:** 2026-12-20
**Post-merge update (2026-12-29):** `dotnet/arcade#17948` merged 2026-12-27 at
`2b0d61eb66f76dd74841d6e7a6449eed87cfdf30`; merged props content SHA
`52b3c1289e99533b0c55786566b70302bd0018570ab1133e28a15fb4cc852b40` already matches
runtime/sdk/aspnetcore vendored files (maui intentional `browser`/`wasm` difference);
rollout check re-run **11 PASS / 0 FAIL**. 2026-12-29 status comment posted on
`dotnet/runtime#132866` (`#issuecomment-8169913300`) after user confirmation.
**Scope:** preparation/rollout record while `dotnet/arcade#17948` waited for review/CI (now
merged); no upstream PR/comment action was taken by this document itself.

## 1. Post-Arcade-merge rollout check

When `dotnet/arcade#17948` merges and its `eng/common` sync reaches the
consumer repositories, run the read-only checker from `runtime-ohos`:

```sh
sh /storage/Users/currentUser/Sources/runtime-ohos/scripts/check-arcade-removal-rollout.sh
```

Optional overrides:

```sh
SOURCES_ROOT=/path/to/parent \
ARCADE_PROPS=/path/to/arcade/eng/common/native/NativeAotSupported.props \
sh scripts/check-arcade-removal-rollout.sh
```

The script checks:

1. `runtime-ohos`, `sdk-ohos`, `aspnetcore-ohos`, `maui-ohos` vendored
   `eng/common/native/NativeAotSupported.props` have no OpenHarmony rejection
   entry (`TargetOS != openharmony`, `TargetsOpenHarmony != true`, or
   `TargetRid`/`PortableTargetRid`/`RuntimeIdentifier` OpenHarmony prefix checks).
2. Each repository's `check-nativeaot-gate-removal.sh` passes.
3. `arcade/eng/common/native/NativeAotSupported.props` (if present) has no
   OpenHarmony rejection entry.
4. The fork-only runtime direct-archive hook and build configuration remain
   present in `Microsoft.NETCore.Native.Unix.targets` and `build-native.sh`.

Current run result (2026-12-20): **11 PASS / 0 FAIL** (`rollout check OK`); post-merge
re-run (2026-12-29) remains **11 PASS / 0 FAIL**.
Note: `maui-ohos` keeps its legitimate `browser`/`wasm` differences, so the
script checks semantic OpenHarmony rejection patterns rather than comparing
all four files byte-for-byte.

### Manual follow-up after Arcade merge (completed 2026-12-29)

- [x] Confirmed merged Arcade props SHA `52b3c1289e99533b0c55786566b70302bd0018570ab1133e28a15fb4cc852b40`
  matches runtime/sdk/aspnetcore vendored files; no further history-preserving sync commit
  needed.
- [x] Re-ran the checker above: **11 PASS / 0 FAIL** (`rollout check OK`).
- [x] Did not modify frozen 11.0.2/service branches during the 12.x rollout.
- [x] Updated runtime monitor, schedule tracker, fork-only ledger and Arcade PR draft record
  to mark `dotnet/arcade#17948` merged.

## 2. `dotnet/arcade#17948` review reply templates

PR: https://github.com/dotnet/arcade/pull/17948

### A. Scope / other OS unchanged

```markdown
This PR is intentionally a one-line removal only. `NativeAotSupported.props`
still rejects the same unsupported OS/arch pairs as before; the 18-case
MSBuild property matrix confirmed that only OpenHarmony target cases change
from empty to `NativeAotSupported=true`. Linux, FreeBSD, Windows, macOS,
Android and iOS inputs are unchanged, and unsupported OS/arch inputs remain
rejected.
```

### B. Why no runtime static-OpenSSL PR dependency

```markdown
OpenHarmony-specific static OpenSSL archive reuse and the 3.5.10 LTS PIC
direct-archive pack policy are downstream/fork-only. Upstream OpenHarmony
static linking uses the generic `build-local.sh` path enabled by merged
dotnet/runtime#139498. This Arcade change does not depend on any fork-only
runtime change or on the closed dotnet/runtime#139497.
```

### C. OpenHarmony has no app-visible system OpenSSL

```markdown
To be precise: OpenHarmony has no app-visible/system OpenSSL. The platform's
OpenSSL (`libssl_openssl`/`libcrypto_openssl`) is an inner API, not an NDK or
app-visible library. Applications/downstream tooling supply OpenSSL; upstream
generic static linking uses the existing `build-local.sh` path.
```

### D. Other open PRs are not gates

```markdown
`dotnet/runtime#139424`, `dotnet/sdk#57618`, and
`dotnet/dotnet-buildtools-prereqs-docker#1863` are independent follow-ups:
target-OS list alignment and the OpenSSL 3.5.10/PIC prereqs image update.
OpenHarmony is already recognized by merged `dotnet/runtime#137328` and
`dotnet/sdk#56732`; the existing prereqs image #1786 covers the upstream
community build leg. None of them blocks this one-line Arcade removal.
```

### E. If a check fails on CI

```markdown
This PR only changes the `NativeAotSupported` property condition for
`TargetOS=openharmony`. Could you point to the failing job/leg? If it is a
known unrelated baseline failure, a rerun or maintainer confirmation would be
appreciated. I will keep the branch unchanged unless a related failure needs
a fix.
```

### F. If main has moved and a refresh is requested

```markdown
I refreshed the branch by merging current `dotnet/arcade@main` into the
original removal commit, preserving history and keeping the diff to the
single-line removal. No force-push or unrelated changes were made.
```

## 3. Other upstream PRs — status check (2026-12-20 UTC)

### `dotnet/runtime#139424` — open, waiting for reviewer

- Title: Align Crossgen2Tasks target OS lists with SDK
- State: OPEN, no new activity since 2026-12-17; prior review by `am11` asked
  to align with the full list; applied in `04b1b8a19a23`.
- Current status: waiting for maintainer re-review/approval; checks show
  unrelated Wasm/build-monitor failures. Do not edit or ping repeatedly.

### `dotnet/sdk#57618` — open, waiting for review

- Title: Align ReadyToRun target OS list with runtime
- State: OPEN, no reviewer/comment since 2026-12-16; checks show unrelated CLI
  test failures. Waiting; no action needed.

### `dotnet/dotnet-buildtools-prereqs-docker#1863` — open, blocked on mirror/rebuild

- Title: OpenHarmony: OpenSSL 3.5.10 LTS + PIC build, mirror/notice cleanup
- State: OPEN; no maintainer reply since 2026-12-16.
- Mirror check on 2026-12-20: `openssl-3.5.10.tar.gz` at
  `https://netcorenativeassets.blob.core.windows.net/resource-packages/external/OpenHarmony/openssl-3.5.10.tar.gz`
  still returns HTTP 404; `openssl-3.3.1.tar.gz` already exists.
- Red checks remain unrelated `android-graph`/`crossdeps-graph` apk-tools
  failures; wait for the mirror upload, image rebuild/digest, and upstream CI
  recovery. No additional ping needed now.

## 4. Fork cleanup audit (optional item 6)

- **`pr/ohos-aot-static-crypto-archive`**:
  - local branch head `c47a26c39bb70a9c32013ed026b49908c432dd59`
  - remote branch head `8f2db71594bcf578c9cb27de33690916ac9d4a42`
  - `dotnet/runtime#139497` is closed (`2026-12-20T07:30:06Z`).
  - Keep the branch as archived history; do not delete or rewrite it, and keep
    references in historical docs valid. No active script depends on it.
- **Arcade prepared/active branches**:
  - `fix/nativeaot-openharmony-removal-upstream` head
    `42f4020043f5443d80d60d657cce4fd19629ef0e`; diff vs main is the single
    OpenHarmony line removal.
  - `fix/nativeaot-openharmony-cross` head
    `53d0803cc300abfdfaa7b2dbad911be242edc908`; same single-line diff.
  - Fork `main` is `5d88130fdd1a32c9d6bb3adb512a338301b24092` (current upstream
    main at validation time).
- **Runtime fork direct-archive implementation**:
  - `Microsoft.NETCore.Native.Unix.targets` retains the OpenHarmony
    runtime-pack archive path and fork-only `StaticOpenSslCryptoArchive`
    override.
  - `build-native.sh` retains OpenHarmony `FEATURE_DISTRO_AGNOSTIC_SSL=0` /
    `FEATURE_DISTRO_AGNOSTIC_SSL_STATIC=0` / static-lib-link configuration.
  - Both are verified by `scripts/check-arcade-removal-rollout.sh`; keep them
    through future upstream syncs.

## 5. Upstream status check (2026-12-22)

- `dotnet/arcade#17948`: open, mergeable clean, all 10 check-runs success, no comments/reviews
  yet; awaiting maintainer review/merge. One-line diff unchanged. After merge, sync
  `eng/common` and rerun `scripts/check-arcade-removal-rollout.sh`.
- `dotnet/runtime#139424`: open; head includes full target OS list requested by `am11`; CI
  red tests are unrelated `Wasm.Build.Tests`/Helix monitor failures; needs maintainer rerun.
- `dotnet/sdk#57618`: open; build legs pass; failures are locale/timing/signal-sensitive CLI
  tests + Helix monitor; needs maintainer rerun/triage.
- `dotnet/dotnet-buildtools-prereqs-docker#1863`: open; mirror `openssl-3.5.10.tar.gz` still
  404; graph legs red on pre-existing Alpine `apk-tools-static` 404/codeflow; wait for mirror
  upload and image rebuild/digest.
- `dotnet/runtime#139497` remains closed and downstream-only; do not reopen or create new
  upstream PRs/branches/tags without explicit user confirmation.
