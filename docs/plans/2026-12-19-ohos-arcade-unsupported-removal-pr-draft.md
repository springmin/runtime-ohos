# Draft: dotnet/arcade NativeAotSupported OpenHarmony removal PR

**Status:** **MERGED** 2026-12-27T22:42:57Z by `jkotas` at
`2b0d61eb66f76dd74841d6e7a6449eed87cfdf30`
(https://github.com/dotnet/arcade/pull/17948, opened 2026-12-20 UTC).
Post-merge verification (2026-12-29): merged props SHA-256
`52b3c1289e99533b0c55786566b70302bd0018570ab1133e28a15fb4cc852b40`; rollout checker
**11 PASS / 0 FAIL**.
`dotnet/runtime#139497` was closed on 2026-12-20T07:30:06Z and its OpenHarmony
direct-archive reuse and static OpenSSL policy are handled downstream/fork-only;
no upstream runtime PR dependency remains.
**Draft date:** 2026-12-19 (branch refreshed and validated 2026-12-20; PR opened 2026-12-20).

## Branch

- Fork: `springmin/arcade`
- Branch: `fix/nativeaot-openharmony-removal-upstream`
- Commit: `42f4020043f5443d80d60d657cce4fd19629ef0e` (merge of current main into the original one-line removal commit `d2322583044d296a5ec4a8e563e003f8b987040d`; parents `d2322583` + `5d88130f`)
- Base: `dotnet/arcade@main` `5d88130fdd1a32c9d6bb3adb512a338301b24092` (verified current on 2026-12-20 UTC; previously `4ce75c140abb`)
- Diff: one line removed in `eng/common/native/NativeAotSupported.props`:

```diff
       '$(TargetOS)' != 'solaris' and
-      '$(TargetOS)' != 'openharmony'
```

No fork-only properties or other changes are included. Opened as
`dotnet/arcade#17948` on 2026-12-20 UTC with head `42f4020043f5443d80d60d657cce4fd19629ef0e`
and base `5d88130fdd1a32c9d6bb3adb512a338301b24092` (1 changed file).

## Suggested PR title

`NativeAotSupported: remove OpenHarmony unsupported entry`

## Suggested PR body

```markdown
OpenHarmony NativeAOT is now functional, so remove the temporary
`'$(TargetOS)' != 'openharmony'` entry added by #17723 from the
`NativeAotSupported` unsupported-OS list.

### Context

- `dotnet/runtime#132953` added the OpenHarmony build infrastructure and RID.
- `dotnet/runtime#136185` added NativeAOT and pack integration.
- `dotnet/runtime#139493` (ICU loader) and `dotnet/runtime#139498` (ILCompiler
  native sources for non-mobile ELF hosts) are merged.
- OpenHarmony-specific static OpenSSL archive reuse and the OpenSSL 3.5.10 LTS
  PIC direct-archive pack policy remain downstream/fork-only. Upstream OpenHarmony
  NativeAOT static linking uses the generic `build-local.sh` path enabled by
  merged `dotnet/runtime#139498`, so this Arcade change does not depend on any
  fork-only runtime change.
- `dotnet/arcade#17907` was closed in favor of removing OpenHarmony from the
  unsupported list entirely rather than extending the denylist.

### Validation

- Branch is based on current `dotnet/arcade@main` (`5d88130fdd1a`); merging main into the
  original removal commit preserved history and the diff remains only the one-line removal
  in `eng/common/native/NativeAotSupported.props`.
- Property evaluation with `NativeAotSupported.props` after the one-line removal:
  `NativeAotSupported=true` for `TargetOS=openharmony`, `TargetsOpenHarmony=true`,
  `TargetRid=openharmony-arm64`, `PortableTargetRid=openharmony.26-arm64`, and
  `RuntimeIdentifier=openharmony-arm64`. An 18-case matrix confirmed that only the
  OpenHarmony target cases changed from empty to `true`; other supported OS/arch
  inputs remain unchanged and unsupported OS/arch inputs remain rejected.
- Active consumer branches (runtime/sdk/aspnetcore/maui) have no
  OpenHarmony-specific `NativeAotSupported=false` overrides or
  `-p:NativeAotSupported=false` build arguments.
- Merged upstream prerequisites: OpenHarmony build infrastructure/RID
  (`#132953`), NativeAOT and pack integration (`#136185`), ICU loader (`#139493`),
  ILCompiler native sources (`#139498`), and target OS / RID recognition
  (`#137328`, `dotnet/sdk#56732`).

### Related

- `dotnet/runtime#139424` and `dotnet/sdk#57618` are independent ReadyToRun /
  Crossgen2 target-OS list cleanups; OpenHarmony is already recognized by merged
  `dotnet/runtime#137328` and `dotnet/sdk#56732`, so they do not gate this
  removal.
- `dotnet/dotnet-buildtools-prereqs-docker#1863` tracks the upstream OpenSSL
  3.5.10/PIC prereqs image follow-up; the existing `#1786` image covers the
  upstream OpenHarmony community build leg and does not gate this one-line
  removal.
- Static OpenSSL direct-archive build policy is downstream-only and is not part
  of this PR.

### Downstream fork validation (extra context, not a prerequisite)

- `springmin/runtime-ohos` OpenHarmony allpacks + consumer PublishAot run
  `50489877861` passed; `springmin/sdk-ohos` standard product build run
  `50494228448` passed (SDK tarball SHA-256
  `a3c25061558d325aaafb9b270a69e32e9c222de4b493ed72969f2503e7a0f0af`).
- Fresh-artifact clean-machine NativeAOT matrix passed, with AArch64 output
  linking only `libc.so` and statically embedding OpenSSL 3.5.10 LTS.
- These runs use the fork-only OpenHarmony direct-archive configuration and are
  provided only as downstream evidence; they are not required for the
  `NativeAotSupported` property change.

> [!NOTE]
> This PR was authored with AI assistance (agent tooling) under the author's direction.
```

## Post-submission checklist

1. ~~Confirm `dotnet/runtime#139497` is closed and recorded as downstream-only; no
   upstream runtime PR dependency remains.~~ Done: closed `2026-12-20T07:30:06Z`.
2. ~~Confirm `dotnet/arcade@main` still has the OpenHarmony entry and the branch
   still applies cleanly; merge if main moved, preserving history and the
   one-line diff.~~ Done: main `5d88130fdd1a` merged into branch; diff one line.
3. ~~Re-check the `NativeAotSupported` property matrix and gate-guard scripts.~~
   Done: 18/18 matrix assertions PASS; four repos' gate-guard scripts PASS.
4. ~~Open a single one-line PR after explicit user confirmation.~~ Done:
   https://github.com/dotnet/arcade/pull/17948.
5. ~~Follow up on maintainer review/CI answers.~~ Done: reviewed and **merged**
   2026-12-27T22:42:57Z by `jkotas` at `2b0d61eb66f76dd74841d6e7a6449eed87cfdf30`
   without needing another refresh; one-line diff preserved.
6. ~~After merge, let Arcade `eng/common` sync flow to the consumer repos; keep
   the OpenHarmony gate-guard checks and leave frozen 11.0.2/service branches
   untouched.~~ Done: merged upstream props content SHA
   `52b3c1289e99533b0c55786566b70302bd0018570ab1133e28a15fb4cc852b40` matches runtime/sdk/
   aspnetcore vendored files (maui keeps its documented `browser`/`wasm` difference);
   `scripts/check-arcade-removal-rollout.sh` passes 11/11; frozen branches untouched.
