# Upstream-first cleanup: local validation and PR gate

**Date:** 2026-12-11
**更新:** 2026-12-22（§1-5 为 2026-12-11 快照；#17723/#17907 后续、#17948、GSSAPI skip 与当前上游状态见 §6 与文末 2026-12-22 注记）
**Scope:** #17723, GSSAPI (#135840/#136194), SignalR/Kestrel (#70527/#70737)
**Rule:** prefer the merged upstream solution; keep only a documented, minimal
local exception when the upstream change does not cover the 11.0.2 servicing
branch.

## 1. #17723 — local sync done, not pushed

`dotnet/arcade#17723` merged 2026-10-26, approved by `akoeplinger`; it adds
`'$(TargetOS)' != 'openharmony'` to `eng/common/native/NativeAotSupported.props`.

Local commits on the 11.0.2 branches (not pushed yet):

| Repo | Commit |
| --- | --- |
| runtime `release/ohos-11.0.2` | `e531101d22b` |
| aspnetcore `release/ohos-11.0.2` | `3be9cf7d6e` |
| sdk `release/ohos-11.0.102` | `babecf57b8` |

The cross-build hardcodes remain:

- runtime `eng/Subsets.props` `TargetsOpenHarmony != true`;
- aspnet `Directory.Build.props` `TargetOsName`/RID guard;
- sdk `Directory.Build.props` `OSName == openharmony` guard.

Local evaluation with the real props (MSBuild 11.0.101):

| TargetOS | NativeAotSupported |
| --- | --- |
| `openharmony` | empty/false |
| `linux` | **true** |

This confirms the cross build (`TargetOS=linux`, `OSName=openharmony`) is not
covered by #17723; 12.0 has #17723 **and** keeps the same hardcodes.

## 2. SignalR/Kestrel — upstream codeflow already replaced the temporary port

- `#70527` closed by maintainer **BrennanConroy** on 2026-11-12.
- The manual backport had an unresolved **P2**: the client sent the refresh
  token only in `X-SignalR-Connection-Token`, while the frozen release/11.0
  server read only `Request.Query["id"]` -> `400 missing_connection_token`.
- The official path was the automatic VMR/codeflow:
  - `#70737` merged `release/11.0` on 2026-11-23;
  - `#70578` added the Kestrel literal-`#` rejection on `main`;
  - `#70587`/source updates followed.

Local diff vs `upstream/release/11.0`:

| Path | Diff |
| --- | --- |
| `UserIdentitySnapshot.cs` | **identical** |
| `HttpConnection.cs` | **identical** |
| SignalR tree | 4 files, +59/-1 (other fork work: auth-scheme guard/test) |
| Kestrel tree | 28 files, +1091/-132 (fork `EnableChunkedExtensions` + tests) |

The temporary port is now a **historical commit only**; the content is
upstream. No SignalR cleanup commit is required. The remaining SignalR diff is
not the temporary port (it is the local auth-scheme guard/test and test
un-quarantine); the Kestrel diff is the fork-only `EnableChunkedExtensions`
feature.

## 3. GSSAPI — upstream closed the stub PR, then chose "skip the library"

- `#135840` **closed by the author** (springmin) on 2026-10-21:
  "Superseded by #136194".
- `#136194` merged to **main** (not `release/11.0`), 30 review comments,
  approved by `am11` and area owners. Its OpenHarmony approach is:
  - `src/native/libs/CMakeLists.txt`: skip `System.Net.Security.Native` and
    only build `System.Security.Cryptography.Native`;
  - NativeAOT: exclude `System.Net.Security.Native` for `openharmony`.
- 12.0 uses that upstream approach (no GSSAPI stub).
- 11.0.2 still builds `System.Net.Security.Native` and links
  `pal_gssapi_ohos_stub.c`; its NativeAOT targets **already** exclude the
  library for `openharmony`. The stub gives JIT `Negotiate` a clean
  "not supported" instead of a load failure.

Recommendation for 11.0.2: **keep the stub as a documented servicing
exception**, unless a native/JIT test proves the upstream skip is safe for
11.0.2. The full 11.0.2 build is currently blocked on the missing 11.0.2
bootstrap runtime, so the skip cannot be validated yet.

## 4. Build blocker (validation limit)

Stage 1 stopped at:

```text
framework_version=11.0.2
eng/illink.targets(267,5): error MSB6006: "dotnet" exited with code 150
```

`.dotnet/shared/Microsoft.NETCore.App` has only `11.0.0`; `.dotnet/packs/
Microsoft.NETCore.App.Ref` has only `11.0.0`. The 11.0.2 validation build
needs the official 11.0.2 runtime/ref packs (expected 2027-01-12). A symlink
`11.0.2 -> 11.0.0` would be a non-release hack and is not recommended for a
release decision.

## 5. Proposed upstream PRs — need confirmation

1. **dotnet/arcade follow-up**: make `NativeAotSupported.props` recognize
   `OSName`/`RuntimeIdentifier` in addition to `TargetOS`, so cross builds
   (`TargetOS=linux`, `OSName=openharmony`) do not need a local hardcode.
   Evidence: #17723 + 12.0 still needs the hardcodes; the MSBuild evaluation
   above.
2. **dotnet/runtime release/11.0**: backport #136194's CMake
   `System.Net.Security.Native` skip (only if the project wants the upstream
   skip on 11.0.2; otherwise keep the stub).
3. **SignalR**: no new PR for #70527; it is superseded by #70737. If the local
   `EnsureNoAuthenticationSchemeSpecified` change is a main-only fix, it can be
   a separate backport candidate after checking its upstream commit.

No upstream PR has been opened. The #17723 fork commits are local and not
pushed.

## 6. Status update — 2026-12-15

The earlier sections are the 2026-12-11 snapshot; the current state is:

- **Arcade #17723** is merged and synced to the 11.0.2 runtime/aspnetcore/sdk
  branches and to the 12.0 dev branches (`runtime`, `aspnetcore`, `sdk`,
  `maui`; `maui` received the `#17723` sync on 2026-12-15).
- **Arcade #17907** is open with the follow-up `NativeAotSupported` checks:
  `TargetOS=openharmony`, `TargetsOpenHarmony=true`, and
  `TargetRid`/`PortableTargetRid`/`RuntimeIdentifier` prefix `openharmony`
  (portable and non-portable `openharmony.<api>` forms). CI is 10/10 green;
  awaiting maintainer review. A Linux→OpenHarmony `clr.runtime` cross build
  on 11.0.1 r8 passed with the change
  (https://github.com/springmin/runtime-ohos/actions/runs/48886507648).
- **GSSAPI**: 11.0.2 adopted the merged `#136194` skip
  (`6679fcf6296`); the earlier stub-based approach is obsolete. The 12.0 dev
  branches already use the upstream skip.
- **Dev branch sync (2026-12-15)**:
  - `sdk-ohos feature/openharmony`: cherry-picked the missing stage-4 toolchain
    guard, ICU host `--build`, and cached-download reuse; fixed
    `verify_static_crypto_shim` to check `$OPENSSL_VERSION` (3.5.10) instead of
    hardcoded 3.6.5; fixed the packsplit equivalence test and the
    clean-machine source/asset fallbacks. `ohos-install-tests` is green.
  - `maui-ohos feature/openharmony`: synced `#17723` into the vendored
    `NativeAotSupported.props`.
  - `ohos-workload master`: ported the generic test/build fixes from the
    11.0.2 release branch (hello-web `/exec`, offline restore, screen-lock
    error, external signing, QUIC gate, host-library force re-sign, host
    status permissions) and calibrated the a11y render-ratio sanity floor for
    the integrated 52b3f slice. All master workflows pass.
- **prereqs-docker #1863**: still open. The red `android-graph` checks are the
  stale vendored `build-rootfs.sh` pin `apk-tools-static-3.0.9-r0` (404 under
  Alpine v3.24). Arcade `#17896` bumped it to `3.0.11-r0`; the codeflow `#1846`
  carries that update but is blocked by crossdeps-graph failures. A comment
  documenting the root cause and requesting a rerun/override was posted on
  2026-12-15.
- **Post-#1863 follow-ups (do after the image is rebuilt and its digest is
  posted)**:
  1. Update the OpenHarmony container digest in the upstream runtime CI:
     `dotnet/runtime` `eng/pipelines/common/templates/pipeline-with-resources.yml`
     (`openharmony:` image `...cross-openharmony-6.0-amd64@sha256:cf6b0cf...`
     → the new 3.5.10 image digest).
  2. Upload `openssl-3.5.10.tar.gz` to the `netcorenativeassets` mirror and
     switch `ARG OPENSSL_URL` in
     `dotnet-buildtools-prereqs-docker/src/azurelinux/4.0/net12.0/cross/openharmony/6.0/amd64/Dockerfile`
     from the public GitHub URL to the mirror (keep `OPENSSL_SHA256`).
  3. Align the fork's `runtime-ohos feature/openharmony` CI workflows
     (`ohos-cross-build.yml`, `shim-ohos-check.yml`), which still pin the fork
     ghcr `openssl3.6.5` image, to the 3.5.10 baseline image once it exists.
- **Remaining blockers**: 11.0.2 runtime validation still waits for the
  official 11.0.2 runtime/ref packs (expected 2027-01-12). The upstream Arcade
  `release/11.0` backport of `#17723` + `#17907` is intentionally skipped;
  instead `#17907` was cherry-picked to the downstream release branches on
  2026-12-16:
  - `runtime-ohos release/ohos-11.0.2`: `2ce6093d5e3`
  - `aspnetcore-ohos release/ohos-11.0.2`: `74503460ac`
  - `sdk-ohos release/ohos-11.0.102`: `010e911437`
  - `maui-ohos release/ohos-rtm`: `887a5b713e` (includes the missing `#17723`
    check)
  All four were validated with the MSBuild matrix. The 12.0 dev branches
  (`feature/openharmony`) were also cherry-picked on 2026-12-16:
  - `runtime-ohos feature/openharmony`: `01cf69f0822`
  - `aspnetcore-ohos feature/openharmony`: `4b87f8966e`
  - `sdk-ohos feature/openharmony`: `d98b745d6d`
  - `maui-ohos feature/openharmony`: `d44fb0f36d`
  These local copies can be replaced by the normal upstream flow once `#17907`
  merges.

## 7. 2026-12-22 状态更新（取代上文过时项）

- **#17723** 已同步到 12.0 活跃分支；**#17907** 已于 2026-12-18 关闭，
  `jkotas` 确认应直接把 OpenHarmony 从 unsupported list 完全移除。
- 替代 PR 为 **`dotnet/arcade#17948`**（单行删除 `'$(TargetOS)' != 'openharmony'`），当前 open、
  CI 10/10 success、mergeable clean，等待 review；合并后同步 `eng/common` 并运行
  `runtime-ohos/scripts/check-arcade-removal-rollout.sh`（当前 11 PASS）。
- 活跃分支 `runtime/sdk/aspnetcore/maui feature/openharmony` 已无 OpenHarmony 专用
  `NativeAotSupported=false` 覆盖，vendored props 已移除 deny 条目并各有 gate-guard；
  冻结的 11.0.2 分支保留旧状态，等待官方 packs 后按 backport prep 最小回移。
- **GSSAPI**：已采用合入的 `#136194` skip（11.0.2 与 12.0 均跳过
  `System.Net.Security.Native`），§3 中“11.0.2 keep stub”建议已过时；目标系统无
  krb5/gssapi，managed NTLM fallback，是否交叉构建 Kerberos 进入长期排期。
- **SignalR/Kestrel**：临时 port 已由上游 codeflow 取代；保留的 diff 是 fork-only
  `EnableChunkedExtensions`/auth-scheme guard 等，不需要新增 upstream PR。
- **#1863** 仍 open：`openssl-3.5.10.tar.gz` mirror 仍 404，等维护者上传/rebuild/digest；
  合并后再更新 runtime CI image digest、将 fork workflow 从旧 `openssl3.6.5` 镜像切到
  3.5.10 并清理旧引用。10 月/11 月 `#132866` 状态更新仍未完成。
- 11.0.2 runtime 验证仍等待官方 11.0.2 runtime/ref packs（预期 2027-01-12）；不得用
  symlink/旧 packs 替代。
