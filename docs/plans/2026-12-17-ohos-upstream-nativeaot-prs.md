# OpenHarmony NativeAOT upstream PRs

**Date:** 2026-12-17
**Scope:** runtime only, two single-topic PRs based on upstream `main` (`b769fe2de03b`).
**Validation:** `scripts/test-ohos-aot-upstream-candidates.sh`

| PR | Branch / commit | Files | Change |
| --- | --- | --- | --- |
| dotnet/runtime#139497 | `springmin/runtime-ohos:pr/ohos-aot-static-crypto-archive` @ `eee6ea716e7` | `src/coreclr/nativeaot/BuildIntegration/Microsoft.NETCore.Native.Unix.targets` (+4/-2) | Add optional `StaticOpenSslCryptoArchive`; when set, link the supplied direct archive and skip the `build-local.sh` build of `System.Security.Cryptography.Native`. |
| dotnet/runtime#139498 | `springmin/runtime-ohos:pr/ohos-ilcompiler-native-sources` @ `72339346ccb` | `src/installer/pkg/projects/Microsoft.DotNet.ILCompiler/runtime.Microsoft.DotNet.ILCompiler.proj` (+1/-1) | Include the native source tree (`System.Globalization.Native`, `System.Security.Cryptography.Native`, `build-local.sh`, `minipal`, `Common`) for non-mobile ELF hosts (`TargetsUnix` excluding `TargetsOSX`/`TargetsMobile`); review follow-ups `0e6947532ce` (all ELF hosts) and `72339346ccb` (exclude mobile/Android). |

## Validation

`scripts/test-ohos-aot-upstream-candidates.sh` evaluates the real MSBuild files with a stub
toolchain/host package and `dotnet msbuild`; it supports `--repo <checkout>` and
`--candidate 1|2|all`.

- Candidate 1 (`--candidate 1`): 9/9 checks pass. Default (`StaticOpenSslCryptoArchive` unset)
  links the build-local archive and runs `build-local.sh`; override links the supplied archive,
  omits the default archive, skips `build-local.sh`, and keeps `DirectPInvoke` plus
  `-lssl -lcrypto`; `StaticOpenSslLinking=false` leaves static archive inputs off.
- Candidate 2 (`--candidate 2`): 7/7 checks pass after the review updates. Non-mobile ELF hosts
  (`openharmony`, `linux`, `freebsd`) evaluate 189 `None` items with `Pack=true` and the five
  `native/src/...` package groups; `android`, `windows`, `osx`, and `ios` do not expand native
  source items.
- Negative controls: candidate 2 check fails on the unmodified branch-1 checkout, and candidate 1
  check fails on unmodified branch-2 checkout.

Both PRs are OPEN and mergeable; CLA passes. No workload/SDK/docs files are included in either PR.
