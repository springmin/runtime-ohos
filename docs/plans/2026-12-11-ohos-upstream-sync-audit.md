# Upstream PRs vs. local OpenHarmony branches: sync audit

**Date:** 2026-12-11
**Question:** are the active branches using the upstream-merged fixes, or are
there local bypasses like the `eng/common` #17608 case (a shim instead of the
merged Arcade change)?

## 1. Branch containment

| Local branch | Upstream base | Missing upstream commits |
| --- | --- | --- |
| runtime `release/ohos-11.0.2` | `upstream/release/11.0` | **0** |
| aspnetcore `release/ohos-11.0.2` | `upstream/release/11.0` | **0** |
| sdk `release/ohos-11.0.102` | `upstream/release/11.0.1xx` | **0** |
| runtime `feature/openharmony` (12.0) | `upstream/main` | 40 |
| sdk `feature/openharmony` (12.0) | `upstream/main` | 9 |

The 11.0.2 branches contain every commit from their upstream servicing
branches. The 12.0 branches are behind main; that is normal unsynced state, not
a workaround.

## 2. #17608 (fixed)

`dotnet/arcade#17608` was merged 2026-09-23. It was missing from the 11.0.2
`eng/common`, where the build used a `uname` shim. It is now synced to all
active product branches; `init-os-and-arch.sh` reports
`os=openharmony arch=arm64` on the real `HarmonyOS` host without the shim.

## 3. #17723 (missing on 11.0.2, but not a removable workaround)

`dotnet/arcade#17723` (merged 2026-10-26) adds
`'$(TargetOS)' != 'openharmony'` to
`eng/common/native/NativeAotSupported.props`.

- The **12.0** branches have it.
- The **11.0.2** branches do not; they hardcode `NativeAotSupported=false`:
  - runtime `eng/Subsets.props`: `'$(TargetsOpenHarmony)' != 'true'` on
    `UseNativeAotForComponents`;
  - aspnet `Directory.Build.props`: `TargetOsName`/RID-prefix condition;
  - sdk `Directory.Build.props`: `OSName == openharmony` condition.
- The sdk and aspnet cross builds set **`TargetOS=linux`**, so #17723's
  `TargetOS` check does not catch them. The 12.0 branches have #17723 **and
  still keep the hardcodes**, which confirms the hardcodes are not stale.
- Action: sync #17723 to 11.0.2 for consistency/defense in depth, but do **not**
  remove the cross-build hardcodes without a build test.

## 4. Local-only patches with no merged upstream solution

### 4.1 GSSAPI stub

`src/native/libs/System.Net.Security.Native/pal_gssapi_ohos_stub.c` makes
Negotiate/GSSAPI report "not supported" because the OHOS sysroot has no
krb5/gssapi. Upstream `release/11.0` has no OpenHarmony GSSAPI handling; the
upstream PR **#135840 was closed, not merged**. This is a necessary fork-only
workaround, not a duplicate of a merged fix. Upstreaming it (or reviving
#135840) is the only way to remove the local patch.

### 4.2 SignalR/Kestrel temporary VMR port

The aspnet 11.0.2 branch carries:

- `2f5c3039e1` — cherry-pick of upstream main `7f76fd3b4a` (negotiated
  identity binding);
- `34c4948985` — temporary VMR GA hotfixes for SignalR auth refresh and the
  Kestrel literal hash;
- `44f80ac5d8` — test adaptation for #70452.

None of these are in `upstream/release/11.0`; the backport PR **#70527 was
closed, not merged**. The main-line fix exists, so this is a **backport gap**,
not a duplicate of a merged release-branch PR. Replace the temporary port when
an official release/11.0 backport lands.

### 4.3 OHOS AOT static OpenSSL

`OHOS_AOT_STATIC_OPENSSL` / `build-ohos-openssl-static.sh` are fork-only. There
is no upstream equivalent; upstream does not package a static OpenSSL for
OpenHarmony AOT. This is a product/packaging decision, not a bypass.

## 5. Host-only workarounds (not upstream code)

These are build-environment workarounds and do not belong in upstream PRs:

- `RIDGRAPH_SDK_VERSION=11.0.100` because the local `.dotnet` has the final SDK,
  not the pinned `11.0.100-preview.6...`;
- ICU `configure --build=aarch64-unknown-linux-gnu` because `config.guess` does
  not know HarmonyOS;
- MSBuild server/static-graph/tool-restore settings for the OHOS host;
- NDK `lld` `libxml2.so.16` `LD_LIBRARY_PATH`;
- `fetch_verified` cached-download reuse for the local build.

`DOTNET_EnableWriteXorExecute=0` in device scripts is redundant with the
upstream code default (`clrconfigvalues.h` defaults to 0 for
`TARGET_OPENHARMONY`); it can be dropped from launch scripts.

## 6. Conclusion

- No upstream **release-branch** commits are missing on 11.0.2.
- The only **merged-upstream Arcade change** still missing on 11.0.2 is
  #17723; the local `NativeAotSupported=false` hardcodes are still required for
  the cross build and are not removable by syncing it.
- The remaining local-only solutions are GSSAPI (upstream #135840 closed) and
  the SignalR/Kestrel temporary port (upstream #70527 closed); these are
  backport/workaround gaps, not stale copies of merged PRs.
- #17608 is fully resolved on the active branches.
