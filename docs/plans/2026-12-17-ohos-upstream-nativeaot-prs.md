# OpenHarmony NativeAOT upstream PRs

**Date:** 2026-12-17 (updated 2026-12-20 after #139497 closure)
**Scope:** runtime only. Upstream bases remain based on upstream `main` (`b769fe2de03b`);
the 2026-12-19 redesign was pushed to the fork branches and updated the existing #139497 branch,
with no upstream base modification, rebase, merge, or new PR. #139497 was **closed** on
2026-12-20T07:30:06Z (`https://github.com/dotnet/runtime/pull/139497`) and its runtime-pack
archive reuse / static OpenSSL policy remain downstream/fork-only. Its downstream consequence
is the opened Arcade PR `https://github.com/dotnet/arcade/pull/17948`.
**Validation:** `scripts/test-ohos-aot-upstream-candidates.sh`

| PR | Branch / commit | Files | Change |
| --- | --- | --- | --- |
| dotnet/runtime#139497 (**CLOSED** `2026-12-20T07:30:06Z`, downstream-only; remote head `8f2db71594bc` tree-matches local `c47a26c39bb`) | local `pr/ohos-aot-static-crypto-archive` @ `c47a26c39bb` (preserves `eee6ea716e7`, then redesign commit) | `src/coreclr/nativeaot/BuildIntegration/Microsoft.NETCore.Native.Unix.targets` (+8/-2 net from `b769fe2de03b`) | For `StaticOpenSslLinking=true` on OpenHarmony (`_originalTargetOS == openharmony`), link the runtime-pack `libSystem.Security.Cryptography.Native.OpenSsl.a` and skip `build-local.sh`; other Unix targets keep the existing build-local archive. No new public property. With PR closed, this behavior remains in the fork; upstream generic static linking uses merged #139498 `build-local.sh` path. |
| dotnet/runtime#139498 (MERGED `8208034bef8b`, 2026-12-18; fork branch deleted) | `springmin/runtime-ohos:pr/ohos-ilcompiler-native-sources` @ `72339346ccb` | `src/installer/pkg/projects/Microsoft.DotNet.ILCompiler/runtime.Microsoft.DotNet.ILCompiler.proj` (+1/-1) | Include the native source tree (`System.Globalization.Native`, `System.Security.Cryptography.Native`, `build-local.sh`, `minipal`, `Common`) for non-mobile ELF hosts (`TargetsUnix` excluding `TargetsOSX`/`TargetsMobile`); review follow-ups `0e6947532ce` (all ELF hosts) and `72339346ccb` (exclude mobile/Android). |

## 2026-12-19 redesign per review

jkotas's latest #139497 review set two constraints:

1. Avoid diverging regular CoreCLR and NativeAOT: if the shared crypto shim is built with
   `FEATURE_DISTRO_AGNOSTIC_SSL=0` on OpenHarmony, the NativeAOT crypto archive must be built
   with `FEATURE_DISTRO_AGNOSTIC_SSL=0` too, not a separate dlopen-shim archive.
2. `FEATURE_DISTRO_AGNOSTIC_SSL_STATIC` is fork-only and must not be required to make an
   upstream change meaningful.

The local redesign keeps history intact:

- **Upstream PR branch** (`pr/ohos-aot-static-crypto-archive`): the original
  `eee6ea716e7` commit added the fork-specific `StaticOpenSslCryptoArchive` property; the new
  follow-up commit `c47a26c39bb` removes that public property and instead uses the runtime-pack
  archive on OpenHarmony. On OpenHarmony the archive is already built with the same
  `FEATURE_DISTRO_AGNOSTIC_SSL=0` direct calls as CoreCLR's shared crypto library, so the target
  does not need `build-local.sh` and does not need a workload-supplied replacement path. Linux
  and other Unix targets retain the existing build-local behavior. The net diff has no new
  property and never mentions `FEATURE_DISTRO_AGNOSTIC_SSL_STATIC`.
- **Fork `feature/openharmony`** (`ba87efd5e8f`):
  - `System.Security.Cryptography.Native/CMakeLists.txt`: OpenHarmony leaves
    `FEATURE_DISTRO_AGNOSTIC_SSL=0` for both shared and static targets, sharing `objlib` instead
    of creating `objlib_static`; `FEATURE_DISTRO_AGNOSTIC_SSL_STATIC` remains only as an
    explicit fork-only legacy split knob.
  - `build-native.sh` / `build-native.proj`: OpenHarmony selects direct OpenSSL
    (`FEATURE_DISTRO_AGNOSTIC_SSL=0`, `FEATURE_DISTRO_AGNOSTIC_SSL_STATIC=0`,
    `CMAKE_STATIC_LIB_LINK=1`) by default; `-linkstaticopenssl` stays accepted for the SDK full
    build as a compatibility switch with the same mode; the fork-only `-aotstaticopenssl` /
    `OPENHARMONY_AOT_STATIC_OPENSSL` path is removed.
  - `scripts/build-ohos-aot-static-openssl.sh` uses the normal OpenHarmony direct configuration
    (`-linkstaticopenssl`) to stage the archive with matching PIC static OpenSSL libraries.
  - `Microsoft.NETCore.Native.Unix.targets`: without an explicit override, OpenHarmony
    `StaticOpenSslLinking=true` links `$(IlcFrameworkNativePath)libSystem.Security.Cryptography.Native.OpenSsl.a`
    and skips `build-local.sh`. `StaticOpenSslCryptoArchive` is demoted to a fork-only
    compatibility override for a separately matched archive.
  - `.github/workflows/ohos-nativeaot-gate-probe.yml` links the pinned OpenSSL 3.5.10 LTS
    static libraries with `StaticOpenSslLinking=true` in the consumer E2E and asserts the
    NativeAOT runtime-pack archive no longer contains `opensslshim.c.o`.

No workload/SDK/docs files are included in either upstream PR. Both fork branches were pushed
for this redesign (`springmin/runtime-ohos@feature/openharmony` and
`springmin/runtime-ohos@pr/ohos-aot-static-crypto-archive`; the latter's remote commit
`8f2db71594bcf578c9cb27de33690916ac9d4a42` has the same tree as local `c47a26c39bb`).

## Downstream-only decision (2026-12-20, PR closed)

- jkotas's latest #139497 review asked what problem the PR solves now that #139498 makes
  `StaticOpenSslLinking` work through `build-local.sh` on OpenHarmony, and why OpenHarmony
  should special-case the runtime-pack archive.
- Reply posted at
  `https://github.com/dotnet/runtime/pull/139497#discussion_r4990385635`: acknowledged
  #139498 covers the generic correctness path; explained the remaining benefit is only
  avoiding a redundant local rebuild for our fork/downstream direct-archive pack
  configuration; clarified the change itself only affects `_originalTargetOS == openharmony`;
  and offered to close the PR and keep the runtime-pack reuse fork-only.
- PR closed on 2026-12-20T07:30:06Z (initial close `02:02:15Z`; accidentally reopened by
  `springmin` at `02:10:46Z` and re-closed at `07:30:06Z`). The fork retains the direct-archive build configuration
  (`build-native.sh`, `System.Security.Cryptography.Native` CMake/build changes) and the
  fork-only `Microsoft.NETCore.Native.Unix.targets` runtime-pack archive reuse hook /
  `StaticOpenSslCryptoArchive` override. Upstream static linking relies on #139498's generic
  `build-local.sh` path. No upstream Arcade PR depends on #139497; the Arcade one-line
  removal PR was opened as `https://github.com/dotnet/arcade/pull/17948` on 2026-12-20 UTC.
- The local/remote PR branch `pr/ohos-aot-static-crypto-archive` (`c47a26c39bb` /
  `8f2db71594bc`) is **archived and preserved** as history; it is not deleted or rewritten
  and has no active release dependency.

## Validation

`scripts/test-ohos-aot-upstream-candidates.sh` evaluates the real MSBuild files with a stub
toolchain/host package and `dotnet msbuild`; it supports `--repo <checkout>` and
`--candidate 1|2|all`.

- Candidate 1 (`--candidate 1`) on fork `feature/openharmony`: **15/15 checks pass**. Linux
  links the build-local archive and runs `build-local.sh`; OpenHarmony links the runtime-pack
  archive, omits the build-local archive, skips `build-local.sh`, and keeps `DirectPInvoke` plus
  `-lssl -lcrypto`; `StaticOpenSslLinking=false` uses only the default runtime-pack archive;
  the fork override `StaticOpenSslCryptoArchive` still links the supplied archive, omits the
  pack/build-local archives, and skips `build-local.sh`.
- Candidate 1 on the upstream PR worktree (`/tmp/opencode/rt-pr-redesign`): **11/11 checks
  pass**, including the explicit check that the upstream target has no fork-only
  `StaticOpenSslCryptoArchive` property. Candidate 2 on that old `b769fe2de03b` base still
  reports the known pre-#139498 failure because the split ILCompiler project there predates the
  merged #139498 follow-up; fork `--candidate all` passes **17/17**.
- Local native rebuild with the updated `scripts/build-ohos-aot-static-openssl.sh`
  (`/tmp/opencode/ohos-aot-static-openssl-redesign`, OpenSSL 3.5.10 LTS PIC):
  - direct archive 1,071,596 B, SHA-256
    `a9d2370bf9027d51b31f6cbbedd58833ec4a8f05a08eabf59ed0712a3d5ec37b` — byte-identical to
    the pre-redesign staged direct archive; no `opensslshim.c.o` member, 569 undefined OpenSSL
    symbols, 0 `local_*(EVP|SSL|X509)` symbols;
  - shared `.so` from the same objdir: 5,105,472 B, `NEEDED` only `libc.so`, contains
    `OpenSSL 3.5.10 1 Dec 2026`;
  - CMake cache: `FEATURE_DISTRO_AGNOSTIC_SSL=0`, `FEATURE_DISTRO_AGNOSTIC_SSL_STATIC=0`;
    no `objlib_static` directory; `build.ninja` has no `opensslshim.c` reference;
    `OPENHARMONY_AOT_STATIC_OPENSSL` is absent.
- Logs: `/tmp/opencode/redesign-aot-static-build.log`,
  `/tmp/opencode/redesign-openssl-so-build.log`.

Status: #139498 was approved and **merged** on 2026-12-18 at
`8208034bef8bd7ab4e3f759798ee1ebac8d94be5`; its fork PR branch is deleted. #139497 was
**closed** on 2026-12-20T07:30:06Z and is recorded as downstream/fork-only; its fork branch
remains at remote commit `8f2db71594bcf578c9cb27de33690916ac9d4a42` (tree-identical to local
`c47a26c39bb`). The reply at `discussion_r4990385635` offered to close it; the Arcade
unsupported-list removal PR was opened as `https://github.com/dotnet/arcade/pull/17948` on
2026-12-20 UTC with a one-line diff against `dotnet/arcade@main` `5d88130fdd1a`. Current red
checks on #139497 were unrelated Helix test failures/cancel, not caused by the patch.
