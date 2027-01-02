# 2027-01-01 x86_64 聚焦合并集（11.0.2 冻结分支不动）

**状态（2027-01-02 更新）：** fork 分支已推送：ohos-workload `feature/openharmony-12` @
`b21d838`（含 1.0.25 完整回归记录与未来 handoff 契约对齐脚本修复）、runtime-ohos
`feasibility/openharmony-x64-20261224`（含完整提交复核与
`2027-01-02-ohos-11.0.2-release-checklist.md`）、`prep/x64-focus-merge-20270101` @
`34287c3d404`；可行性输入 prerelease `runtime-ohos@ci-x64-workload-assets-2` 保持 prerelease。
**未**推送 upstream、未创建 PR/评论、未发布 workload release/tag、未合并到
`feature/openharmony*`。11.0.2 release/prep/cleanup 分支全部保持原 hash。

## 1. 结论

| 仓库 | 合并目标 | x64 状态 | 需要的动作 |
| --- | --- | --- | --- |
| `runtime-ohos` | `feature/openharmony` | x64 代码修复已在目标分支（内容与 feasibility 一致） | 只差手动 x64 feasibility workflow 的 r9/1.0.23 pin；已备好本地聚焦分支（1 commit） |
| `ohos-workload` | `feature/openharmony-12` | x64 栈与 2027-01-01 准备事项已在 12.0 dev 目标分支 | 无需跨分支 cherry-pick；不进入 11.0.2 cleanup/prep |
| `sdk-ohos` | `feature/openharmony` | 无需 x64 源码 delta 才能继续当前 x64 feasibility | 无合并项；x64 SDK/installer host 与 clean-machine 属后续独立工作 |

合并/发布顺序（2027-01-02 明确，详见
`2027-01-02-ohos-11.0.2-release-checklist.md` §8）：**先**完成官方 11.0.2 正式构建与
API20/23 cloud + API22/26/container 验证；**再**合入 L7 cleanup 并复验；**之后**按用户确认
把 runtime-ohos 聚焦分支合入 `feature/openharmony`。sdk-ohos 无可合并项；ohos-workload 仅在
`feature/openharmony-12` 上推进。x64 workload release/tag（1.0.25 / Sdk 1.0.12）与 asset set 2
staging 另作独立决定，保持未发布/prerelease；不进入 11.0.2 分支，不宣称 GA/商店支持。

## 2. runtime-ohos

目标分支：`feature/openharmony` @ `0ba80a4aa12f13d5f03ba62980eb943460065846`（2027-01-02 核对未变）。

已包含的 x64 代码提交（与 `feasibility/openharmony-x64-20261224` 文件树核对一致）：

- `3e6aa8b959c` `openharmony: bring x64 feasibility build fixes to feature branch`
  - `src/coreclr/debug/createdump/shared/memoryregion.h`（x86_64 runtime page-size fallback）
  - `scripts/build-ohos-icu-static.sh` / `scripts/build-ohos-openssl-static.sh`（x64 资产构建辅助）
  - `src/libraries/{apicompat,Microsoft.Internal.Runtime.DotNetApiDocs.Transport,...}` linux sfx TFM
- `04b86bc62b3` `build: map OpenHarmony ILLink implementation refs to linux TFM group`
  - `eng/illink.targets`（保留 `System.Net.Http` HTTP/3 客户端路径，避免 ILLink 映射到 generic flavor）
- `6de59b5d3b8` `ci: guard OpenHarmony runtime packs against HTTP/3 ILLink trimming`
  - `scripts/check-openharmony-http3-pack.sh` / `scripts/check-openharmony-http3-il.cs`

逐文件核对（`git rev-parse feature/openharmony:<file>` 与 feasibility 一致）：
`eng/illink.targets`、`scripts/check-openharmony-http3-pack.sh`、
`scripts/check-openharmony-http3-il.cs`、`scripts/build-ohos-icu-static.sh`、
`scripts/build-ohos-openssl-static.sh`、`src/coreclr/debug/createdump/shared/memoryregion.h`。

唯一尚未在 `feature/openharmony` 上的 x64 代码/CI 提交：

- `3c40df260f8` `ci: use r9 workload bundle with x64 ICU assets for managed probe`
  （`.github/workflows/ohos-x64-feasibility.yml` 从 r8/1.0.22 更新到 r9/1.0.23）。
  已在本地 prepared 分支：

  - Branch: `prep/x64-focus-merge-20270101`（基于 `feature/openharmony`）
  - Commit: `34287c3d404`（cherry-pick `3c40df260f8`，无冲突）
  - Diff: 仅 `.github/workflows/ohos-x64-feasibility.yml`（1 file changed, 3 insertions, 3 deletions）
  - 不含 docs/11.0.2/frozen 分支变化；未合并、未推送。

最新 x64 证据/计划文档仍留在 `feasibility/openharmony-x64-20261224`（如本目录
`2026-12-24-ohos-x64-kaihongos-api-support-assessment.md`、schedule、ledger）；它们不阻塞
代码合并，可在发布窗口按需同步。

## 3. ohos-workload

目标分支：`feature/openharmony-12` @ `b21d838`（2027-01-02；含 prep `ce8e9a6`、bump `4cdc54d`
`fix: bump 12.0 workload to 1.0.25 / Sdk 1.0.12 with x64 API23 guard`、handoff/publish docs、
完整 1.0.25 回归复核 `bad2c5e` 与未来 handoff 契约对齐修复 `b21d838`）。已包含：

- active Sdk 1.0.12（manifest 1.0.25）的 x64 API<23 fail-closed
  （`OpenHarmony.MinApi.targets`）；Sdk 1.0.11 恢复为历史候选内容
- 重建本地候选 bundle `openharmony-workload-1.0.25.tar.gz`（93,648,308 B，sha256
  `cc04d93d...`）/ Sdk 1.0.12 nupkg（47,877,616 B，sha256 `eb250114...`），
  `verify-x64-workload-bundle.sh --require-x64` PASS；1.0.24/1.0.11 -> 1.0.25/1.0.12
  升级替换 Sdk pack 已验证，x64 API22 build 失败/API23 build 通过；归档于
  `/storage/Users/currentUser/ohos-workload-candidates/1.0.25-20270101-minapi/`
- `docs/openharmony-x64-support-matrix.md`（能力矩阵 + createdump/多窗口平台限制决策）
- 确定性 x64 asset set 2 packer/fetcher（`pack-x64-workload-assets.sh`、
  `fetch-x64-workload-assets.sh`，tarball sha256 `60fbd610...`，已发布为
  `runtime-ohos@ci-x64-workload-assets-2` prerelease）
- `verify-x64-workload-bundle.sh`、`ohos-workload-bundle.yml` clean-checkout 输入与校验
- 本地 x64 MAUI workload pack 确定性 ZIP/`SHA256SUMS`/base-template provenance
- durable V7 WebView probe（`test/x64-probes/webview/`、`build-probes.sh --with-webview`、
  kit `webview` 模式；公网阶段不并入离线 `all`）
- 1.0.25 / Sdk 1.0.12 完整回归提交（ZIP `07e64d0b...`、报告 `a7565859...`、结果包
  `14e5a361...`、V7 截图 `23ef4ab6...`）已归档并独立复核（V0–V7 PASS；构建侧、目标机侧与
  V7 截图；记录本机 ARM64 `verify-app` extension 兼容性与首次 NU1102 失败日志未提供两项限制）
- 未来 handoff 源脚本 `scripts/build-x64-probes-1.0.12.sh` 已内置契约临时项目
  `Directory.Build.targets` 运行时版本对齐并 unset 继承的 `DirectoryBuildTargetsPath`，不再
  依赖外部环境变量；已交付 1.0.25 handoff ZIP（`9ff21909...`）保持不变
- 离线 selftests：`selftest-12-workload.sh` 63/63、`selftest-x64-probes.sh` 146/146、
  `selftest-x64-workload-bundle.sh` 40/40、`selftest-maui-x64-workload.sh` 34/34、
  `selftest-repo-hygiene.sh` 25/25

该分支是 12.0 dev 目标，不触碰 `prep/l7-cleanup-11.0.102` @ `70f1ae5`、
`prep/11.0.102` @ `e31ebbe` 或 `prep/11.0.2` @ `b670ce2`。

## 4. sdk-ohos

目标分支：`feature/openharmony` @ `9223c96b7c6a` 已包含 `openharmony-x64` RID 图
（`eng/PortableRuntimeIdentifierGraph.openharmony.json` / `eng/common/cross` x64 工具链），
当前 x64 HAP 打包由 ohos-workload Sdk pack 与 runtime x64 pack 完成；V0–V7 的
build/runtime/packaging 不需要新的 sdk-ohos 源码改动，因此本次没有 sdk-ohos 合并项。
x64 SDK/installer host、clean-machine 与 `versions.env` 产品 pin 属后续独立工作，不在本次
聚焦合并集内。

## 5. 冻结/清理分支核对（未改动）

- runtime-ohos：`prep/l7-cleanup-11.0.2` @ `153fea5e7b8`、`prep/11.0.2` @
  `cf0b423a0d76`、`release/ohos-11.0.2` @ `41a715672afc`
- ohos-workload：`prep/l7-cleanup-11.0.102` @ `70f1ae5`、`prep/11.0.102` @ `e31ebbe`、
  `prep/11.0.2` @ `b670ce2`
- sdk-ohos：`prep/l7-cleanup-11.0.102` @ `a17e77bdbd`、`prep/11.0.102` @ `a11bacdc9075`

11.0.2 L7 cleanup 仍只等待官方 packs（预计 2027-01-12）后的正式构建与验证；完整发布日
检查清单见 `2027-01-02-ohos-11.0.2-release-checklist.md`。
