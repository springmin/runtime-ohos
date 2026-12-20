# 彻底移除 OpenHarmony 的 NativeAotSupported unsupported 条目：深度分析与完整方案

**Date:** 2026-12-18（根据当日审计结果修订）
**Scope:** `runtime-ohos`, `sdk-ohos`, `aspnetcore-ohos`, `maui-ohos`, `ohos-workload`, `dotnet/arcade` 与其 vendored `eng/common/native/NativeAotSupported.props`
**Status:** 分析已按审计结果修订；runtime P0 修复已在 fork 分支 `fix/nativeaot-gate-p0`（当前 fork head `57e789151677dc96d53878b463af8d1262cd7384`；源码修复 `a73f328715c1` 之后仅 workflow 增强）落地；标准 `--bootstrap` 三变体、`tools.cdac`、`clr.toolstests` 与最新 commit 增强包检查 `50349409561` 全部通过；上游 `dotnet/runtime#139498` 已合并，`#139497` 仍待 review，`dotnet/arcade#17907` 已关闭；未修改上游，未新开上游 PR（2026-12-18 晚更新）。2026-12-19 已按 jkotas 对 `#139497` 的最新 review 完成 redesign 并推送 fork（`feature/openharmony@ba87efd5e8f`、PR 分支本地 `c47a26c39bb` / 远端 `8f2db71594bc`，已更新既有 #139497；未重定基/未合并/未新开上游 PR），详见 §4.6 新增小节。**2026-12-20 更新**：已回复 jkotas（`discussion_r4990385635`），确认 `#139498` 已覆盖通用 `build-local.sh` 路径并同意关闭 `#139497`；`#139497` 已于 2026-12-20T07:30:06Z **关闭**并留在下游处理，fork 永久保留 direct-archive 构建配置与 runtime-pack reuse hook；Arcade unsupported 移除 PR 已提交为 `https://github.com/dotnet/arcade/pull/17948`（2026-12-20 UTC，head `42f4020043f5`，base `5d88130fdd1a`，1 file one-line diff），不再等待 `#139497`（详见文末「下游化处理与 Arcade 解锁准备」）。
**Related audit:** `docs/plans/2026-12-18-ohos-nativeaot-gate-consumer-audit.md`

---

## 0. 结论先行

只从 `NativeAotSupported.props` 中删除 `'$(TargetOS)' != 'openharmony'`（以及 `dotnet/arcade#17907` 加的 `TargetsOpenHarmony` / RID 前缀判断），**不算真正完成，而且会把当前被跳过的构建环节切成必须成功**：

- runtime 的 NativeAOT runtime pack、ILCompiler pack、native managed components、Crossgen2、AOT 测试会进入标准构建；
- sdk 的 `dotnet-aot` / source-build compiler bundling 会重新进入评估；
- aspnetcore 的 bundled AOT tools 和 NativeAOT E2E 测试会开始真正发布/编译；
- MAUI 的 repo-side AOT test assets 会重新启用；
- 当前 OpenHarmony 的 NativeAOT 成功路径仍依赖 fork 自定义打包流程、手工重打 ILCompiler 包和 workload 侧适配。

真正彻底的方案必须同时完成三条闭环：

1. **上游 runtime 的标准 NativeAOT 构建闭环**：标准构建（含 community RID 的 bootstrap 流程）直接产出正确的 OpenHarmony ILCompiler host/target packs 与 NativeAOT runtime pack；
2. **标准包分发闭环**：按标准包名/布局把 packs 放到稳定 feed（官方 NuGet 或 OpenHarmony workload/SDK feed）；不能等 `dotnet/runtime#137243`（已 closed as not planned），应参考 FreeBSD/OpenBSD 的 community RID 模式；
3. **下游与产品闭环**：runtime / sdk / aspnetcore / maui / workload 全部去掉 OpenHarmony 专用 `NativeAotSupported=false`、`-p:NativeAotSupported=false` 和“不支持 NativeAOT”的代码路径，标准 `PublishAot=true` 在真机通过。

**审计后的关键修正（2026-12-18）：**

- 上游 runtime 已有专门面向 community RID 的 **bootstrap 机制**（`./build.sh ... --bootstrap` / `--use-bootstrap`，见 `docs/workflow/building/coreclr/cross-building.md`）：先构建 `bootstrap` subset，保存 `artifacts/bootstrap/<rid>/{ref,lib,host,aotsdk,ridgraph}`，清理 `artifacts/bin`，再用 `UseBootstrap=true` 构建产品。FreeBSD/illumos/Haiku/riscv64 等没有 NuGet apphost/runtime/targeting packs 的平台正是走这条路径。
- 前轮 GitHub 探针没有走标准 bootstrap：它在没有 bootstrap subset 产物时手工 seed 了 `ref`/`host`，并全局传 `/p:UseBootstrapLayout=true`。这解释了部分 F1/F4/F5 现象；但 **F5 暴露的“clean 独立 RID 构建需要 runtime pack 才能 publish 目标工具”仍是标准流程必须用 `--bootstrap` 解决的实证**，且 `--bootstrap` 下仍需验证是否完全通过。
- **F2（`KnownILCompilerPack` / `KnownCrossgen2Pack` / `KnownRuntimePack` 既有 SDK 条目没有 Update）和 F6（bootstrap 下 `BuildIntegration` targets 求值时尚未生成/被清理）是确定的源码缺口**，不是探针假象；fork 分支 `fix/nativeaot-gate-p0` 已实现对应修复，并由标准 bootstrap 探针验证。

推荐路线不变：**上游 enable + 标准 bootstrap/pack 构建 + workload/社区 feed 分发**，而不是“fork 脚本造包 + 删 gate”。

---

## 1. 当前真实基线

### 1.1 已经具备的基础

- 上游 runtime 已有部分 NativeAOT 接入（`dotnet/runtime#136185` 已合并）：
  - `src/coreclr/tools/Common/CommandLineHelpers.cs`：`openharmony -> TargetOS.Linux`；
  - `Microsoft.DotNet.ILCompiler.SingleEntry.targets`：将 `openharmony` 映射为 `linux + musl libc flavor`；
  - `Microsoft.NETCore.Native.Unix.targets`：使用 `lld`、`ohos` ABI，并排除 `System.Net.Security.Native`；
  - portable RID graph 已包含 `openharmony-*`；
  - ICU 加载后端 `dotnet/runtime#139493` 已合并。
- fork 侧已经在 API 26 真机跑通 NativeAOT HAP、静态 OpenSSL、ICU 72/74、MAUI AOT。
- `dotnet/runtime#139498`（ELF host 的 ILCompiler native source 打包）已合并（merge commit `8208034bef8bd7ab4e3f759798ee1ebac8d94be5`，2026-12-18），fork PR 分支已删除；`dotnet/runtime#139497` 已完成无新增属性的 redesign 并推送 fork 更新（远端 `8f2db71594bc`，见 §4.6）。2026-12-19 晚已回复 jkotas（`discussion_r4990385635`）并同意关闭；`#139497` 已于 `2026-12-20T07:30:06Z` **关闭**并留在下游/fork-only，上游通用静态链接路径由 `#139498` 的 `build-local.sh` 覆盖，fork 保留 direct-archive 配置与 reuse hook。
- 上游 bootstrap 机制（`--bootstrap` / `--use-bootstrap`）已在 runtime 代码和文档中，`Build.proj` 的 `SetupBootstrapLayout` 会复制 ref/runtime/host/aotsdk/ridgraph；fork 分支正在补齐 BuildIntegration targets 的 bootstrap 布局支持。

### 1.2 为什么不能直接删 gate

| 层 | 现状 | 为什么不能直接删 gate |
|---|---|---|
| Arcade / vendored props | `#17723` 已合并 `TargetOS != openharmony`；临时 workaround `#17907` 已按维护者方向关闭（不再扩展 denylist）；下游 vendored props 和服务分支还保留硬编码 | `NativeAotSupported` 是多个仓库共用的构建总闸，删掉后会改变 runtime/sdk/aspnetcore/maui 的标准构建图 |
| Runtime 标准构建 | fork 的 `build-ohos-all.sh` 绕过标准流程：先 `clr+libs+packs`，再单独 `clr.aot+packs`，再手工重发 split `ILCompiler_publish`、手工 `assemble-ilc-pack.py` 重组包、显式调用 `NativeAOT.sfxproj` | 标准 `clr+libs+packs` / `--bootstrap` / `DotNetBuildAllRuntimePacks` 路径尚未被证明能产出正确 ILCompiler + NativeAOT runtime packs |
| Runtime 标准构建阻塞（审计） | 裸 `/p:NativeAotSupported=true` restore 报 `NETSDK1084`（缺 openharmony apphost）；`components` 报 `NETSDK1203`；手工 bootstrap 布局在 `ILCompiler_publish` 报 `NETSDK1112`；`UseNativeAotForComponents` + bootstrap 报 `MSB4019` | 分别对应：community RID 必须走 `--bootstrap` 或更新 KnownAppHostPack；SDK `KnownILCompilerPack` 等条目缺 `Update`；bootstrap 缺少 runtime pack 布局；bootstrap 未产出/保留 BuildIntegration targets |
| Runtime pack 内容 | `libstdc++.so.6` / `libgcc_s.so.1` 依赖 `OPENHARMONY_CXXRUNTIME_DIR` 可选注入；`libc++_shared.so` 靠脚本拷贝；native source 打包、split ilc、host ilc 构造都带有 fork 变通 | 标准构建必须确定性地产出可直接分发的包，不能依赖外部环境变量或人工脚本 |
| 静态 OpenSSL / ICU | workload 1.0.3 已开始转发到上游 `StaticOpenSslLinking` / `StaticOpenSslCryptoArchive`，但仍依赖 `OpenHarmonyStaticOpenSslDir` 约定、workload 侧校验/强制 relink、外部脚本生成三件套；AOT runtime pack 默认 crypto archive 仍是 dlopen shim | 需明确上游属性、资产归属、默认静态/动态策略，并完成 API 20/26 两个 ICU band 的 AOT 验证。保持 11.x 静态 OpenSSL 3.5.10 LTS + PIC、`no-shared` 禁止、动态默认不改 |
| 包发布 | `eng/PackageRids.props` 中 `openharmony-*` 是 `IsOfficial=false`；`#137243` 已关闭为 not planned | 下游仓库一旦 gate=true，sdk/aspnetcore 的工具 AOT restore/publish 会找不到包；需要确定 feed 方案（workload/SDK feed 或真 official build） |
| Runtime 内其他 gate 消费方 | `eng/Subsets.props:48` 的 `UseNativeAotForComponents` 显式排除 `TargetsOpenHarmony`；**另发现 `eng/Subsets.props:47` 使用未在该上下文中定义的 `_hostArchitecture` / `_targetArchitecture`（实际 OSArch 属性为 `_hostArch` / `TargetArchitecture`，这两个名字只在 `Microsoft.DotNet.ILCompiler.SingleEntry.targets` 内部定义），导致非 Windows host 的任意 `CrossBuild=true` 都令 `_UseNativeAotForComponentsCrossOS=true`**；`src/native/managed/compile-native.proj`、`Microsoft.NETCore.App.Crossgen2.props`、`eng/liveBuilds.targets`、`ILCompiler.Trimming.Tests` 都会随 `NativeAotSupported=true` 改变行为 | 只删 Arcade 一行会让这些路径进入真实构建/测试，必须逐项验证；fork P0 分支已移除第 48 行排除，但尚未决定是否把第 47 行的交叉架构判断修正为 `$(BuildArchitecture)`/`$(TargetArchitecture)`（否则 x64->arm64 也会误走 `UseNativeAotForComponents=true` 路径） |
| SDK | `src/Layout/Directory.Build.props` 还有独立的 `_DotnetAotTargetOSSupported`（只允许 windows/linux/osx）及跨 OS 限制；`GenerateLayout.targets` 注释明确写 openharmony 不发布 `dotnet-aot`；`sdk.slnx` 无条件含 `dotnet-aot.csproj`（`PublishAot=true` 硬编码） | 即使 `NativeAotSupported` 变 true，`dotnet-aot` 也不会自动开启；需实际 probe solution restore 是否拉取缺失 pack，并决定支持还是记录平台限制 |
| ASP.NET Core | `Directory.Build.props` 有 OpenHarmony 专用 `NativeAotSupported=false` 覆盖；构建脚本还显式传 `-p:NativeAotSupported=false`；bundled tools 的 RID 列表已包含 `openharmony-x64/arm64`；NativeAOT E2E test assets 以 `NativeAotSupported` 为启用条件 | 删除覆盖后，`dotnet-dev-certs`、`dotnet-user-jwts`、`dotnet-user-secrets`、`aspnetcoretools` 及 NativeAOT 测试会开始真实 AOT 发布/编译，可能出现 restore、AOT 兼容性或 feed 问题；`DotNetBuild != true` 时会同时针对 x64/arm64 两个 OpenHarmony RID |
| MAUI | `Directory.Build.props` 有 OpenHarmony 专用 `NativeAotSupported=false`，`Controls.TestCases.HostApp.csproj` 围绕它做条件 | 删除后 repo-side AOT test assets 会启用，需要跑通 publish/IL gate |
| 验证 | API 26 真机已有完整验证；API 20-22 band 物理设备缺失，API 20 target HAP 在 API 26 设备上被拒绝 | 不能宣称完整支持矩阵已闭环，需要补 API 20 设备/CI |

分支漂移同样需要在收口前处理：

- `runtime-ohos release/ohos-11.0.1` 的旧 vendored props 对 `TargetOS=openharmony` 返回 true（未含 Arcade #17723/#17907 拒绝条件）；
- `sdk-ohos release/ohos-11.0.101-r8` 仍保留 `Directory.Build.props` 本地 `NativeAotSupported=false` 覆盖和旧 props；
- `sdk-ohos` dev 分支已有 commit `b2fa315810` 删除本地 OSName 覆盖，但仍需处理 `_DotnetAotTargetOSSupported` / 构建脚本 `-p:NativeAotSupported=false`（`eng/ohos-install/build/build-ohos-all.sh:1837` 等）。

---

## 2. 审计暴露的问题与根因（2026-12-18 实跑）

以下全部是 2026-12-18 在 fork runner（GitHub-hosted `ubuntu-latest` + 既有 OpenHarmony prereqs 容器）上实际观察到的失败；run ID 可在 `https://github.com/springmin/runtime-ohos/actions/runs/<id>` 查看。前轮探针使用临时分支 `ci/nativeaot-gate-probe*`，未修改上游。

### 2.1 三个裸变体

| Variant | Run | Props（除 workflow 默认外） | 结果 | 首个阻塞 |
|---|---:|---|---|---|
| `standard` | `50301394947` | `/p:NativeAotSupported=true` | FAIL（restore） | `NETSDK1084` ×16：`There is no application host available for the specified RuntimeIdentifier 'openharmony-arm64'` |
| `allpacks` | `50302542517` | `/p:NativeAotSupported=true /p:DotNetBuildAllRuntimePacks=true /p:BuildHostTools=true` | FAIL（restore） | 同上 `NETSDK1084` ×16 |
| `components` | `50302553641` | `/p:NativeAotSupported=true /p:UseNativeAotForComponents=true` | FAIL（restore） | `NETSDK1203` ×4：`Ahead-of-time compilation is not supported for the target runtime identifier 'openharmony-arm64'` |

### 2.2 逐层失败点

| 失败点 | 触发 Run / 条件 | 观察到的错误 | 根因分类 | 计划归属 |
|---|---|---|---|---|
| **F1** 目标 Exe 工具缺 OpenHarmony apphost | 裸 `standard 50301394947` / `allpacks 50302542517`；restore-only `50303594758`（`UseBootstrapLayout=true` 通过）/ `50303611681`（`UseAppHost=false` 通过） | `NETSDK1084` | `ilasm.csproj` 等 target Exe 工具链按 `openharmony-arm64` 解析 apphost，但预装 SDK 的 `KnownAppHostPack` 无 `openharmony-arm64`；`eng/targetingpacks.targets` 的本地 RID 更新只在 `UseBootstrapLayout`/具体项目 import 时生效。**标准解是 `--bootstrap` 提供 bootstrap apphost，而不是全局 `UseAppHost=false`** | P0-2/P0-4（验证 `--bootstrap` 后仍存在的路径需补齐） |
| **F2** components 的 AOT RID 未知 | `components 50302553641`、`50304299025` | `NETSDK1203` ×4 | SDK 已有 net12.0 `KnownILCompilerPack` 条目，但 `eng/targetingpacks.targets` 仅 `Include` 新条目，不 `Update` 已有条目；`KnownCrossgen2Pack`、`KnownRuntimePack`（NativeAOT）存在同样问题 | P0-3（已在 fork 分支修复） |
| **F3** 全局 `UseAppHost=false` 与自包含工具冲突 | `standard 50304269062`、`allpacks 50304282752` | `NETSDK1067`：`Self-contained applications are required to use the application host`（`ILCompiler_inbuild`） | 不能用全局 `UseAppHost=false` 绕过 apphost；host 工具与 target 工具输出形态必须区分 | P0-2（探针 workaround，不是产品解） |
| **F4** 手动 bootstrap 布局下 ILLink 工具 runtime band 不匹配 | `standard 50306975290`、`allpacks 50306987903`（全局 `UseBootstrapLayout=true`，未 alias runtime） | `MSB6006: dotnet exited with 150`；请求 `Microsoft.NETCore.App 12.0.0`，`.dotnet` 只有 `12.0.0-alpha.1.26557.102` | 全局 `UseBootstrapLayout=true` 污染了所有项目（含 `ILLink.Tasks`）使其 runtimeconfig 指向 `ProductVersion=12.0.0`。上游标准 `--use-bootstrap` 只对限定项目设置 `UseBootstrapLayout`，且预期用 bootstrap 布局；**需用标准 `--bootstrap` 流程重新验证**；如仍出现再评估 runtime band alias/roll-forward 自动化 | P0-1（标准 `--bootstrap` 验证） |
| **F5** 独立 RID 缺 bootstrap runtime pack | `standard 50307848412`、`allpacks 50307861189`、`components 50312445420`，以及 patch4b `standard 50318120183` / `allpacks 50318135261` | `NETSDK1112`：`The runtime pack for Microsoft.NETCore.App.Runtime.openharmony-arm64 was not downloaded`（`ILCompiler_publish.csproj`） | clean 独立 RID 图下，target tool 发布需要 `Microsoft.NETCore.App.Runtime.openharmony-arm64`；前轮探针只 seed 了 ref/host，缺 `artifacts/bootstrap/<rid>/microsoft.netcore.app/lib`。**标准 `--bootstrap` 的 bootstrap subset 会产出 runtime pack 布局并由 `SetupBootstrapLayout` 复制到 bootstrap lib 目录**；需实跑验证（包括 bootstrap subset 自身是否通过） | P0-1（标准 `--bootstrap` 验证） |
| **F6** `UseNativeAotForComponents` + bootstrap 的 BuildIntegration targets 求值顺序 | `components 50307964193`、`50310261342`、`50312445420` | `MSB4019`：找不到 `artifacts/bin/coreclr/openharmony.arm64.Release/build/Microsoft.DotNet.ILCompiler.SingleEntry.targets` | `toolAot.targets` 在 `PublishAot + UseBootstrapLayout` 引用 `CoreCLRBuildIntegrationDir`，但 `BuildIntegration.proj` 不属于 bootstrap subset，且 `--bootstrap` 会清理 `artifacts/bin`，导致产品构建求值时 import 文件不存在。需要在 bootstrap 阶段构建并复制 BuildIntegration targets，并将 bootstrap 布局路径接入 `toolAot.targets` | P0-4（已在 fork 分支实现初版，待 std/components 探针验证） |
| **F7/F8** 诊断性改 framework-dependent / 关 SelfContained 的输出形态冲突 | `standard 50311259103`、`allpacks 50311272121`（`NETSDK1098` single-file requires apphost）；`standard 50314568899`、`allpacks 50314583708`（`NETSDK1102` trimming requires self-contained） | `NETSDK1098` / `NETSDK1102` | `toolAot.targets` 默认在 `UseNativeAotForComponents != true` 时设 `PublishSingleFile=true`；OpenHarmony 设备当前需要 split publish + 关闭 trimming（`build-ohos-all.sh` 中已有设备验证结论），但上游标准工具项目还没有正式表达这一平台差异。不应继续用临时改 `SelfContained=false` 诊断；需在 P0/P1 设计正式的工具输出形态 | P1-6（正式化工具 publish 形态） |
| **F9** bootstrap subset restore 缺 `cdac-build-tool` assets | 第一轮标准 bootstrap `50324236683` / `50324257787` / `50324277023`（`--bootstrap` + `/p:RestoreUseStaticGraphEvaluation=false`） | 构建阶段 `NETSDK1004`：`artifacts/obj/coreclr/cdac-build-tool/project.assets.json` not found | `runtime.proj` 通过 `ProjectReference` 引用 `tools/cdac-build-tool/cdac-build-tool.csproj`，但 `cdac-build-tool` 不属于 `bootstrap` 子集；在禁用 static-graph restore 时 `runtime.proj` 的 `AdditionalProperties`（`ClrRuntimeSubset`/`ClrNativeAotSubset`）未在 restore 阶段生效，导致 `HasCdacBuildTool` 未展开、assets 未生成，而 build 阶段展开后找不到 assets。修复：bootstrap 子集显式加入 `cdac-build-tool.csproj`（fork 分支已加入），并在 Linux runner 去掉不需要的 `/p:RestoreUseStaticGraphEvaluation=false`（该参数原本只针对 HarmonyOS host 的 console 兼容问题）。**已修通**：`standard`/`allpacks` 已通过 | P0-1（已解决） |
| **F10** components 工具 AOT 链接用了 host clang 而非 OHOS NDK clang | `components 50325744088`（强制 `UseNativeAotForComponents=true`；bootstrap/restore/ILCompiler_inbuild 均通过，到达 `ILCompiler_publish` 的 NativeAOT publish） | `ld.lld` 找不到 `Scrt1.o`/`crti.o`/`libclang_rt.builtins.a`/`-lc`/`-l:libunwind.a`；链接器命令使用 `/usr/local/sbin/clang-23` 而非 OHOS NDK clang，且没有 `--sysroot` | `toolAot.targets` 对所有非 Windows 目标设置 `UseCommonLocateNativeCompilerTarget=true`，`LocateNativeCompiler.targets` 通过 `init-compiler.sh` 在容器里选到 host `clang-23`；未给 OpenHarmony 设置 NDK clang / sysroot。fork 修复：OpenHarmony 不启用通用 locator，`Microsoft.NETCore.Native.Unix.targets` 默认使用 `OHOS_NDK_HOME/native/llvm/bin/clang` 与 `OHOS_NDK_HOME/native/sysroot`，并在 `CrossCompileArch` 中覆盖跨 OS 同 arch 情况（保证 `--target=$(TargetTriple)` 存在）。已推送 commit `e9a6cd39`，重跑 `50334742111` **SUCCESS**（0 warnings/0 errors） | P0-4（已解决） |
| **正向结果（第二轮）** | `standard 50325711739`、`allpacks 50325726576`（标准 `--bootstrap` + `/p:ApiCompatValidateAssemblies=false`，0 warnings/0 errors） | 成功 | 标准 bootstrap 布局生成完成，`standard` 产出 `Microsoft.DotNet.ILCompiler`、`runtime.openharmony-arm64.Microsoft.DotNet.ILCompiler`、Ref/Runtime/Host/Crossgen2 等；`allpacks` 另外产出 `runtime.linux-x64.Microsoft.DotNet.ILCompiler`、`Microsoft.NETCore.App.Crossgen2.linux-x64`、`Microsoft.NETCore.App.Runtime.NativeAOT.openharmony-arm64`（bootstrap 阶段 14m，产品阶段 22m） | F1/F2/F4/F5/F6/F9 在标准 bootstrap 路径上已闭环（`standard`/`allpacks`）；待 components F10 及后续 cDAC/Trimming/消费验证 |
| **F11** cdac NativeAOT publish 的 bootstrap aotsdk 为空 | `50335009901`（`standard` + `clr+libs+packs+tools.cdac`） | `Microsoft.NETCore.Native.Publish.targets(135,5): error : The PrivateSdkAssemblies ItemGroup is required for _ComputeAssembliesToCompileToNative`（`mscordaccore_universal.csproj`） | 标准路径 `UseNativeAotForComponents=false` 时 bootstrap 子集未构建 `clr.nativeaotlibs`/`clr.nativeaotruntime`，`Build.proj` 也未复制 `CoreCLRAotSdkDir` 到 `bootstrap/aotsdk`；`compile-native.proj` 使用 bootstrap `IlcSdkPath` 时无 `*.dll`。修复（commit `73517c83`）：`NativeAotSupported=true` 时 bootstrap 始终包含 `clr.nativeaotlibs+clr.nativeaotruntime`，并在 `Build.proj` 复制 aotsdk（`UseNativeAotForComponents=true or NativeAotSupported=true`）。重跑 `50340113405` 越过 F11 | P0-4/P1（修复已落地，待 F12 后整体 tools.cdac 验证） |
| **F12** bootstrap runtime pack 缺 native 静态库 | `50340113405`（`tools.cdac` 修复重跑，已越过 F11，进入 `mscordaccore_universal` NativeAOT link，NDK clang/sysroot 生效） | `clang-15 : error : no such file or directory: .../bootstrap/openharmony-arm64/microsoft.netcore.app/lib/runtimes/openharmony-arm64/native/libSystem.Native.a`（以及 `libSystem.IO.Compression.Native.a`、`libSystem.Security.Cryptography.Native.OpenSsl.a`） | 标准路径（`UseNativeAotForComponents=false`）bootstrap 子集缺 `libs.native`；NativeAOT component 链接需要 bootstrap runtime pack 中由 `libs.native` 生成的 native 静态库。修复（commit `a73f3287`）：`NativeAotSupported=true` 时 bootstrap 子集包含 `clr.nativeaotlibs+clr.nativeaotruntime+libs.native`。重跑 `50344574727` **SUCCESS**（bootstrap 15m26s + product 22m18s；`mscordaccore_universal` NativeAOT publish 到 `artifacts/bin/mscordaccore_universal/Release/openharmony-arm64/publish/`） | P0-4/P1（已解决） |
| **下游 gate** | 静态审计 | 见 audit §2 | aspnetcore / maui / sdk / workload / 分支漂移如 §1.2 表 | P1-8/P1-9 |

### 2.3 正向证据

- 多个 run 的日志显示 `nativeaot/Runtime` CMake 构建推进到 **2865 个 ninja target**（`Runtime.WorkstationGC`、`Runtime.ServerGC`、`ExceptionHandling.S` 等），OpenHarmony arm64 的 NativeAOT native runtime 编译本身没有在这些 run 中报错。
- 在手动 seeded bootstrap 布局路径下，`ILCompiler_inbuild`、`crossgen2_inbuild`、`ILCompiler.Build.Tasks` 均在同次构建中完成发布；restore-only 探针在 `UseBootstrapLayout=true` 或 `UseAppHost=false` 下成功，说明阻塞不在 NuGet 下载/网络。
- 所有上述探针都在 fork-only 分支执行，未污染主工作区和上游。

---

## 3. 完整方案（按审计修订）

### Phase 0：冻结契约与边界

1. **支持矩阵**：`openharmony-arm64` 作为发布目标；API 20-22 -> ICU 72.1（`OpenHarmony-v6.0.0.1-Release`），API 23+ -> ICU 74.2（`OpenHarmony-v6.1-Release`）；`openharmony-x64` / `openharmony-arm` 是继续保留构建支持还是标记为仅 community RID，必须写清楚。
2. **分发模式**：推荐方案 A（community RID：`NativeAotSupported=true`、`IsOfficial=false`，标准构建产出标准包，通过 `ohos-workload` / `sdk-ohos` feed 分发）；方案 B 官方 NuGet 发布周期更大。无论 A/B，标准启动路径不能依赖本地手工脚本。
3. **OpenSSL / ICU 策略**：保持 11.x 基线静态 OpenSSL 3.5.10 LTS + PIC，`no-shared` 禁止、不默认切换动态；2026-12-19 按 #139497 review 对齐后，OpenHarmony 共享 crypto `.so` 与 NativeAOT `.a` 都使用 `FEATURE_DISTRO_AGNOSTIC_SSL=0`，运行时 pack 直接提供该 direct `.a`；`StaticOpenSslLinking` + `StaticSslLibs` 是静态 app 链接路径，`StaticOpenSslCryptoArchive` 仅为 fork-only 兼容 override；workload 旧属性只做兼容转发。runtime 只保留 generic loader/archive hook，OpenHarmony 资产/打包策略留在 workload/SDK。
4. **`dotnet-aot` 归属**：明确正式支持 OpenHarmony（跨 OS 构建 + 设备加载/fallback 验证）或记录为 SDK 平台限制，不能继续用 `NativeAotSupported=false` 作为实际开关。
5. **命名/发布契约**：稳定使用 `OpenHarmony`/`openharmony`；native `TARGET_OPENHARMONY`；MSBuild `TargetsOpenHarmony`；C# `OperatingSystem.IsOSPlatform("openharmony")`；仅 toolchain/release-contract 兼容名保留 `ohos`。发布 tag 使用 `v<version>-openharmony`，不再创建新的 `-ohos` tag。
6. **审计清单**：所有 `NativeAotSupported` / `TargetsOpenHarmony` 负条件必须有 owner、issue、退出条件；禁止新增平台专用 `NativeAotSupported=false`。

### Phase 1：完成 runtime 标准 NativeAOT 路径（修订）

1. **用标准 bootstrap 流程验证三变体（最高优先级；standard/allpacks 已通过）**：
   - `#139498` 已合入；`#139497` 已回复并计划关闭/下游化（不再等待上游动作），后续上游同步时使用 split `runtime.Microsoft.DotNet.ILCompiler.proj` 条件并移除 fork 重复条件、保留 fork direct-archive hook/配置。
   - 在 fork 分支用标准 `--bootstrap` 跑：
     - `standard`: `./build.sh clr+libs+packs -c release -arch arm64 -cross -os openharmony -bootstrap /p:NativeAotSupported=true ...`
     - `allpacks`: 加 `/p:DotNetBuildAllRuntimePacks=true /p:BuildHostTools=true`
     - `components`: 加 `/p:UseNativeAotForComponents=true`（验证移除 `eng/Subsets.props:48` 后同 arch/强制路径）
   - 要求：bootstrap subset 产出 `artifacts/bootstrap/openharmony-arm64/{ref,lib,host,aotsdk,ridgraph,build}`；产品构建使用 `UseBootstrap=true` 而不是全局 `UseBootstrapLayout=true`；不得手工 seed ref/host/apphost。
   - bootstrap 子集必须包含 `BuildIntegration.proj` 与 `cdac-build-tool.csproj`（否则分别触发 F6/F9；已在 fork 分支修复）。
   - 标准 `--bootstrap` 路径已闭环 F1/F2/F4/F5/F6/F9（`standard 50325711739`、`allpacks 50325726576`）；不要回退到手工 seed/全局 `UseAppHost=false`。
   - components 路径需补 F10 的 OpenHarmony NDK clang/sysroot 选择（已落地 `e9a6cd39`，重跑 `50334742111`）；若仍失败按实际日志继续修，不改回排除名单。
   - 后续还要补 `tools.cdac`（`compile-native.proj`）、`clr.toolstests`（`ILCompiler.Trimming.Tests`）与同 arch 交叉/消费 pack 的端到端验证，不能把 `clr+libs+packs` 成功当作全部完成。
2. **修复 Known* pack 条目更新（F2，已落地 fork）**：
   - `eng/targetingpacks.targets` 对 SDK 既有 net12.0 条目做 `Update`：`KnownILCompilerPack`（`ILCompilerRuntimeIdentifiers` + `ILCompilerPortableRuntimeIdentifiers`）、`KnownCrossgen2Pack`（`Crossgen2RuntimeIdentifiers` + `Crossgen2PortableRuntimeIdentifiers`）、`KnownRuntimePack`（`RuntimePackLabels=NativeAOT` 的 `RuntimePackRuntimeIdentifiers`）；`KnownFrameworkReference`/`KnownAppHostPack` 已有 Update 保持。
   - 目标是让任意 `UseLocal*` bootstrap/restore 场景下 `openharmony-arm64` 都被识别，不再有 `NETSDK1203`。
3. **修复 bootstrap BuildIntegration 布局（F6，已落地 fork 初版）**：
   - `eng/Subsets.props` 的 bootstrap 子集加入 `src/coreclr/nativeaot/BuildIntegration/BuildIntegration.proj`（当 `SdkToolsSupported` 或 `NativeAotSupported`）；
   - `eng/liveBuilds.targets` 新增 `BootstrapBuildIntegrationDir`；`Build.proj` 的 `SetupBootstrapLayout` 复制 BuildIntegration targets；`eng/toolAot.targets` 在 `UseBootstrapLayout` 时优先使用 bootstrap 布局中的 `Microsoft.DotNet.ILCompiler.SingleEntry.targets`，避免产品构建静态求值时 import 不存在以及 `--bootstrap` 清理 `artifacts/bin` 后丢失。
4. **移除 `eng/Subsets.props:48` 的 `TargetsOpenHarmony` 排除（已落地 fork），并处理 `eng/Subsets.props:47` 的架构判断缺陷**：
   - 上游意图是 `UseNativeAotForComponents` 仅在 host==target 或同 arch 跨 OS 时为 true；但当前 `_hostArchitecture` / `_targetArchitecture` 在该求值点为空，实测任何非 Windows `CrossBuild=true`（包括 linux-x64 -> openharmony-arm64）都会令 `_UseNativeAotForComponentsCrossOS=true`；
   - 需要在 fork 上验证并修正该条件（例如比较 `$(BuildArchitecture)` / `$(TargetArchitecture)` 或引入正确属性），避免标准 x64->arm64 交叉构建被迫走 NativeAOT-for-components；同时单独用显式 `/p:UseNativeAotForComponents=true` 探针验证 NativeAOT-for-components、`BootstrapSubsets`、`toolAot.targets` 路径（arm64 host 同 arch 交叉也应覆盖）。
5. **统一 host 工具 / target 工具输出形态（F1/F3/F7/F8 的正式解）**：
   - 明确 `ILCompiler_publish` / `crossgen2_publish` / `ilasm` / `ildasm` 等 target 工具的 self-contained、single-file、trimming 与 apphost 语义；
   - OpenHarmony 设备当前需要 split publish 且避免 trimming 裁剪 ILCompiler.TypeSystem 已知方法（`build-ohos-all.sh` 的 `PublishSingleFile=false` / `PublishTrimmed=false` 是设备验证结论）；应在上游 project/targets 中用正式平台条件或更好的 trimming 修复表达，而不是外部脚本重发；
   - 标准构建（bootstrap 或本地 packs）必须能解析 target apphost/singlefilehost/runtime pack，不引入全局 `UseAppHost=false`。
6. **继续推进包组装与隐性消费者**：
   - 通过 `nativeaot-packages.proj` 产出 `Microsoft.DotNet.ILCompiler`、`runtime.openharmony-arm64.Microsoft.DotNet.ILCompiler`、host ilc pack、`Microsoft.NETCore.App.Runtime.NativeAOT.openharmony-arm64`；验证 `OPENHARMONY_CXXRUNTIME_DIR` 注入与 `#139498` 上游化后的 native sources；
   - 单独探测 `compile-native.proj` 的 `mscordaccore_universal`（位于 `tools.cdac`，不在 `clr+libs+packs`）、`Microsoft.NETCore.App.Crossgen2.props` 的 `NativeAotSupported` 打包分支、`ILCompiler.Trimming.Tests`；
   - 解决 C++ runtime 依赖：优先用 NDK libc++ 工具链构建 NativeAOT runtime 消除 `libstdc++`/`libgcc_s` 依赖；若保留运行时库必须作为带 license/checksum 的确定性 pack 内容；`libc++_shared.so` 来源与 NDK 版本绑定；
   - 统一静态 OpenSSL 与 ICU：OpenHarmony 共享/静态 crypto 均构建为 direct archive（`FEATURE_DISTRO_AGNOSTIC_SSL=0` / `_STATIC=0`），NativeAOT pack 默认携带 direct `.a`；`StaticOpenSslLinking=true` 在 OpenHarmony 直接复用 pack archive 并跳过 `build-local.sh`（无新增上游属性），`StaticOpenSslCryptoArchive` 留在 fork 作 override；AOT runtime pack 的 `System.Globalization.Native.a` 带 `#139493` ICU loader；workload 只保留资产供给与 HAP 打包。
7. **补齐 runtime/CI 测试与依赖**：
   - 增加 OpenHarmony arm64 NativeAOT 构建/compile/publish smoke 测试，覆盖 host==target 与 linux-x64 -> openharmony-arm64；
   - 解决 upstream CI 依赖：`dotnet-buildtools-prereqs-docker#1863` 缺少 `https://netcorenativeassets.blob.core.windows.net/resource-packages/external/OpenHarmony/openssl-3.5.10.tar.gz`（404）→ 提供 mirror 或等价可复现资产源；不要再依赖私有手工脚本。

### Phase 2：标准包发布/分发闭环

1. 在 runtime 标准构建产出后，按固定版本发布到约定 feed：
   - `Microsoft.DotNet.ILCompiler`
   - `runtime.openharmony-arm64.Microsoft.DotNet.ILCompiler`
   - `runtime.linux-x64.Microsoft.DotNet.ILCompiler`（host ilc，如需要）
   - `Microsoft.NETCore.App.Runtime.NativeAOT.openharmony-arm64`
   - `Microsoft.NET.ILLink.Tasks` 对应版本
2. 固定 SHA256、symbols、license；验证离线/干净机器 restore；避免依赖 SDK bootstrap 版本错配或手工 `-r2` 重打包。
3. 如果要推官方 NuGet，再把 `eng/PackageRids.props` 的 OpenHarmony RID 改为 `IsOfficial=true` 并配置 runtime.json/官方发布流水线；否则明确维持 community RID 模型，由 workload/SDK feed 提供。当前 `RestoreBuildRID` 不含任何 OpenHarmony RID（`IsOfficial=false`），需与 feed/`runtime.json` 一起验证。

### Phase 3：各仓库去掉 gate 与平台补丁

| 仓库 / 文件 | 必须完成的工作 |
|---|---|
| **arcade**：`eng/common/native/NativeAotSupported.props` | 最终删除所有 OpenHarmony 不可用条件：`TargetOS != openharmony`、`TargetsOpenHarmony != true`、RID 前缀判断。注意这是**最后一步**；需和 `#17907` 协调（不要同时合入“加检查”和“删条目”），未获用户确认不新开上游 PR |
| **runtime**：`eng/common/native/NativeAotSupported.props`、`eng/Subsets.props`、`eng/PackageRids.props`、`eng/targetingpacks.targets`、`eng/toolAot.targets`、`Build.proj`、`eng/liveBuilds.targets`、`src/installer/pkg/.../Microsoft.DotNet.ILCompiler*`、`BuildIntegration/*`、`native/libs/*` | 同步 Arcade props；保留已移除的 `TargetsOpenHarmony` 负条件和 bootstrap BuildIntegration 修复；删除 `OPENHARMONY_CXXRUNTIME_DIR` 临时注入；移除旧 static archive 私有构型；确保标准 pack 构建、测试、Crossgen2/cDAC/NativeAOT 组件全部通过 |
| **sdk-ohos / dotnet/sdk** | 同步 props；删除构建脚本中的 `-p:NativeAotSupported=false`（`eng/ohos-install/build/build-ohos-all.sh:1837` 等）；处理 `src/Layout/Directory.Build.props` 的 `_DotnetAotTargetOSSupported` / 跨 OS 限制、`GenerateLayout.targets` 注释与 `RemoveStaleDotnetAotLibrary`；探测 `sdk.slnx` 中 `dotnet-aot.csproj` 的 restore/pack；若支持 `dotnet-aot`，实现并验证 openharmony arm64 交叉发布、签名和设备加载 fallback；否则形成明确平台说明并移除假 gate |
| **aspnetcore-ohos / dotnet/aspnetcore** | 删除根 `Directory.Build.props` 的 OpenHarmony `NativeAotSupported=false`；删除 `eng/ohos/build-openharmony.sh:138` 的 `-p:NativeAotSupported=false`；验证 bundled tools（`dotnet-dev-certs`、`dotnet-user-jwts`、`dotnet-user-secrets`、`aspnetcoretools`）的 OpenHarmony AOT 发布（注意 `DotNetBuild != true` 时同时处理 `openharmony-x64;openharmony-arm64`）；启用并跑通 `NativeAotTestApp` / `PackageConsumer` E2E 测试资产 |
| **maui-ohos / dotnet/maui** | 删除 `Directory.Build.props:116` OpenHarmony `NativeAotSupported=false`；简化 `Controls.TestCases.HostApp.csproj:39` 条件；跑通 repo-side AOT publish、IL2026/IL3050 gate 和必要设备 smoke |
| **ohos-workload** | `OpenHarmony.NativeAot.targets` 保持平台默认（`PublishAotUsingRuntimePack=true`、`UseNativeAOTRuntime=true`、`NativeLib=Shared`、`CustomNativeMain=false`、AOT pack label），确保只需 `PublishAot=true` 即可 restore/clean/publish；`Hap.targets` 的静态 OpenSSL 全面改用上游 `StaticOpenSslLinking`/`StaticOpenSslCryptoArchive`/`StaticSslLibs`，旧属性仅兼容转发；等上游 RID graph / SDK KnownRuntimePack 支持（`#139424` / `dotnet/sdk#57618`）合入后删除 RID 拓宽补丁 |
| **sdk-ohos 构建/发布脚本** | 删除手工重新拼 ILCompiler 包、手工修正 ilc、依赖 `assemble-ilc-pack.py` 的路径；改为使用标准 runtime 构建产物；保留安装/打包/镜像/发布逻辑；全面移除 `NativeAotSupported=false` 相关注释与测试假设 |
| **所有仓库 `eng/common`** | 由 Arcade 同步，不再保留分叉的 `NativeAotSupported.props`；清理分支漂移（`runtime release/ohos-11.0.1` 旧 props、`sdk release/ohos-11.0.101-r8` 本地覆盖） |

### Phase 4：移除 gate 前的完整验证矩阵

必须同时满足以下条件，才能算“可以安全删条目”：

1. **MSBuild 评估矩阵**：
   - `TargetOS=openharmony`、`TargetsOpenHarmony=true`、`TargetRid=openharmony-arm64`、`PortableTargetRid=openharmony-arm64`、`RuntimeIdentifier=openharmony-arm64`（含非便携 `openharmony.26-arm64`）都得到 `NativeAotSupported=true`；
   - 其他 OS（linux/windows/osx/freebsd 等）结果不回归；
   - 全仓搜索确认无 OpenHarmony 专用 `NativeAotSupported=false`、构建脚本 `-p:NativeAotSupported=false`。
2. **标准构建（必须包含 bootstrap 流程验证）**：
   - runtime 干净 `--bootstrap` / `--use-bootstrap` 构建产出 ILCompiler host/target pack + NativeAOT runtime pack，三变体（standard/allpacks/components）通过；
   - bootstrap 布局包含 ref/lib/host/aotsdk/ridgraph/build；不依赖外部手工 seed；
   - sdk 完整构建（runtime + aspnetcore + sdk）在不传 `-p:NativeAotSupported=false` 时成功；
   - 完整构建流水线重新验证通过（当前最新完整构建 `50229413714` 是旧 gate 下的基线，移除 gate 后需要重跑）。
3. **干净机器 restore/publish**：
   - 空 NuGet 缓存、离线 feed、固定 digest；
   - 新项目只需标准属性：`dotnet publish -r openharmony-arm64 -p:PublishAot=true ...`（不手工指定非标准 pack 路径）；
   - `dotnet clean` / 增量 / 切换静态与 shim 模式行为一致。
4. **真机矩阵**：
   - arm64 设备，至少 API 20（ICU 72.1）与 API 26（ICU 74.2）；补 API 23 边界验证更完整；API 20 物理设备/CI 缺口必须解决，否则只能显式缩小支持声明；
   - NativeAOT 应用启动、`lib<stem>.so` shared library 模式、`AppContext.BaseDirectory`、环境变量、GC/线程/异常栈/反射/动态泛型、P/Invoke、HTTP/TLS、默认 shim 与静态 OpenSSL（3.5.10 LTS/PIC）、ICU 两个 band、HAP 签名安装、无 DEVCOMPAT/不依赖兼容别名；
   - 现有 NativeAOT smoke tests 子集、MAUI/HAP/Web/console 示例通过；
   - 若 SDK 发布 `dotnet-aot`，设备加载与 fallback 验证通过。
5. **下游构建/测试**：
   - aspnetcore bundled tools AOT 发布成功，NativeAOT E2E 用例不再因 gate 被排除；
   - MAUI AOT test host 通过；
   - workload selftests、SDK audit、release asset audit 全绿。

### Phase 5：按依赖顺序真正删除条目

1. **先在 fork/测试分支用标准 `--bootstrap` + `/p:NativeAotSupported=true` 试跑全套**（不落永久 override），提前暴露所有 gate 消费方失败；
2. 完成并验证 runtime / sdk / aspnetcore / maui / workload 的移除提交，使其在强制 true 下通过；
3. 等待并协调上游：
   - `#139498` 已合入，后续同步上游 main 时删除 fork 重复的 native-source 打包条件并改用 split 项目；`#139497` 已计划关闭/下游化，fork 保留同款 runtime-pack reuse hook 与 direct-archive 构建配置作为永久下游维护项；
   - `#17907` 已关闭，不再保留 cross-target denylist 扩展；最终移除只针对 `#17723` 的 `TargetOS != openharmony` 条目；
   - 在未获确认前不新开上游 PR、不 retroactively retarget/merge PR；
4. **Arcade 提移除 PR**（仅在用户确认后）：删除 `TargetOS != openharmony` 与 `#17907` 的 `TargetsOpenHarmony` / RID 前缀检查；`#139497` 已关闭并下游化，2026-12-20 经确认提交 `dotnet/arcade#17948`；
5. **同步 Arcade `eng/common`** 到 runtime、sdk、aspnetcore、maui，删除所有本地覆盖和构建参数；
6. **跑完整矩阵后**更新账本/文档、关闭或说明 `#137243` 已被标准构建 + feed 模式取代，按需更新 `#132866` 记录；
7. **后续清理**：删除已完成历史使命的 fork 脚本/兼容别名，保留短期兼容转发即可；加 CI 防回归检查，禁止再引入 OpenHarmony 专用 `NativeAotSupported=false`。

---

## 4. Fork 推进状态（2026-12-18）

当前 fork 临时/推进分支（均不修改上游）：

- `ci/nativeaot-gate-probe` 及 `patch1..patch4`：前轮审计探针（结果见 §2 与 audit doc §4）。
- **`fix/nativeaot-gate-p0`**（基于 `feature/openharmony` `fc1ffb899a9e2b6dcf11582077ea7d54c140f66f`，当前 commit `73517c836bb7329d6145642295a53b728231c0f0`）已包含：
  1. `eng/targetingpacks.targets`：Update 已有 SDK `KnownILCompilerPack` / `KnownCrossgen2Pack` / `KnownRuntimePack` 的 OpenHarmony RIDs（F2）；
  2. `eng/Subsets.props`：移除 `UseNativeAotForComponents` 的 `TargetsOpenHarmony != true` 排除；将第 47 行交叉 OS 判断改为比较 `$(BuildArchitecture)` / `$(TargetArchitecture)`（避免 x64->arm64 误走 `UseNativeAotForComponents=true`）；bootstrap 子集加入 `BuildIntegration.proj`（F6）与 `cdac-build-tool.csproj`（F9）；
  3. `eng/liveBuilds.targets` + `Build.proj`：新增并复制 `artifacts/bootstrap/<rid>/build` BuildIntegration targets（F6）；当 `NativeAotSupported=true` 时 bootstrap 子集构建 `clr.nativeaotlibs+clr.nativeaotruntime`，并把 `CoreCLRAotSdkDir` 复制到 `bootstrap/aotsdk/`（F11）；
  4. `eng/toolAot.targets` + `src/coreclr/nativeaot/BuildIntegration/Microsoft.NETCore.Native.Unix.targets`：bootstrap 时优先 import bootstrap 布局的 `Microsoft.DotNet.ILCompiler.SingleEntry.targets`（F6）；OpenHarmony component AOT 使用 `OHOS_NDK_HOME/native/llvm/bin/clang` + NDK sysroot，不再调用 common host compiler locator（F10）；跨 OS 同 arch 也计算 `CrossCompileArch`/`TargetTriple`；
  5. `.github/workflows/ohos-nativeaot-gate-probe.yml`：改为标准 `--bootstrap` 流程（不再手工 seed ref/host、不再全局 `UseBootstrapLayout=true`），使用 Linux runner 默认 static-graph restore；三变体 props 仍保留 `standard`/`allpacks`/`components`。
- 第一轮标准 bootstrap 探针（`50324236683`/`50324257787`/`50324277023`）全部在 bootstrap subset 的 F9（`cdac-build-tool` assets 缺失）失败，未进入产品构建；据此已修复并推送 commit `e1a8541d`。
- 第二轮标准 bootstrap 探针（`--bootstrap` + `/p:ApiCompatValidateAssemblies=false`）结果：
  - `standard` `50325711739`：**SUCCESS**（0 warnings/0 errors；bootstrap 14m06s + product 22m05s）；产出 `Microsoft.DotNet.ILCompiler`、`runtime.openharmony-arm64.Microsoft.DotNet.ILCompiler`、Ref/Runtime/Host/Crossgen2 等；
  - `allpacks` `50325726576`：**SUCCESS**（0 warnings/0 errors；bootstrap 14m20s + product 22m45s）；额外产出 `runtime.linux-x64.Microsoft.DotNet.ILCompiler`、`Microsoft.NETCore.App.Crossgen2.linux-x64`、`Microsoft.NETCore.App.Runtime.NativeAOT.openharmony-arm64`；
  - `components` `50325744088`：FAIL（F10，`ILCompiler_publish` 的 NativeAOT link 选到 host `clang-23`；已由 `e9a6cd39` 修复）。
- 当前扩展/重跑探针（commit `73517c83`，或源码仅 workflow 追加包检查）：
  - `components` 重跑：run `50334742111`：**SUCCESS**（bootstrap 9m17s + product 21m58s，0 warnings/0 errors；三变体全部通过标准 `--bootstrap`）
  - `tools.cdac`（`clr+libs+packs+tools.cdac`）修复重跑：`50340113405` 越过 F11 后失败于 F12（bootstrap 缺 `libs.native`）；修复（`a73f3287`）后重跑 `50344574727`：**SUCCESS**（0 warnings/0 errors，`mscordaccore_universal` NativeAOT publish 成功）
  - `allpacks` + 包内容/宿主 ilc 冒烟检查：`50335432547`（e9a6 源码）成功；`50343273945`（commit `73517c83` + 首版包检查）**SUCCESS**；`50349409561`（最新 commit `a73f3287` + 增强包检查）**SUCCESS**（bootstrap 10m11s + product 13m58s，0 warnings/0 errors）：
    - `runtime.json` 含 `openharmony-arm64 -> runtime.openharmony-arm64.Microsoft.DotNet.ILCompiler [12.0.0-dev, )`；
    - host ilc（`runtime.linux-x64.Microsoft.DotNet.ILCompiler`）`tools/ilc` 为 x86-64 ELF，实测 `--version` `rc=0` 输出 `12.0.0-dev`；
    - target ilc（`runtime.openharmony-arm64.Microsoft.DotNet.ILCompiler`）`tools/ilc` 为 aarch64 ELF（machine 183）；
    - `Microsoft.NETCore.App.Runtime.NativeAOT.openharmony-arm64`（33.4MB）含 `data/RuntimeList.xml` 与 37 个 native 文件（`libSystem.Globalization.Native.a/.so`、`libSystem.Native.a/.so`、`libSystem.IO.Compression.Native.a/.so`、`libSystem.Security.Cryptography.Native.OpenSsl.a/.so`、`libRuntime.*.a`、`libaotminipal.a`、`libbootstrapper*.o`、`libz/zstd/brotli*.a` 等）。
  - `standard` + `clr.toolstests`（含 `ILCompiler.Trimming.Tests`）：run `50341594539`：**SUCCESS**（bootstrap 11m20s + product 16m11s，0 warnings/0 errors；`ILCompiler.Trimming.Tests` 成功构建）
  - 设备/消费/下游尚未验证项（详见 §2.2 与 audit §4.5）：同 arch 交叉/arm64 host 路径、消费标准产出的 packs 的 clean `dotnet publish -p:PublishAot=true`、设备侧 split/非裁剪 ilc 输出形态与 `libc++_shared`/C++ runtime 确定性注入、静态 OpenSSL workload 收口、sdk/aspnetcore/maui gate 与 API 20/26 真机矩阵。

- 上游 PR 状态（2026-12-18 晚）：
  - `dotnet/runtime#139498` **MERGED**（merge commit `8208034bef8bd7ab4e3f759798ee1ebac8d94be5`），fork PR 分支 `pr/ohos-ilcompiler-native-sources` 已删除；上游 main 现为 split 项目 `runtime.Microsoft.DotNet.ILCompiler.proj`，fork `feature/openharmony` 仍是旧版 `Microsoft.DotNet.ILCompiler.pkgproj` 自带等价条件，后续同步上游时删除重复条件；
  - `dotnet/runtime#139497` 当时仍 OPEN / REVIEW_REQUIRED（后于 `2026-12-20T07:30:06Z` 关闭并下游化）；jkotas 追问 OpenHarmony shared `.so` 与 static archive 的关系，已在评论中澄清：shipped `.so` 为 `FEATURE_DISTRO_AGNOSTIC_SSL=0` 且静态内嵌 OpenSSL（`--exclude-libs,ALL`），NativeAOT pack 同时带 dlopen-shim `.a`；direct archive 必须匹配 app 的静态 `libssl.a`/`libcrypto.a`，由 workload 通过 `StaticOpenSslCryptoArchive` 提供。当时 CI 红项为无关的 Helix 测试失败/cancel（System.Net、System.Runtime、tvos-arm64 cancelled）；
  - `dotnet/runtime#139424`、`dotnet/sdk#57618` 仍 OPEN；#139424 已按 am11 意见保留 illumos/solaris/haiku 并更新 resolver，等待后续 review；两边 CI 红项均为无关 Wasm/SDK help/signal 测试失败；
  - `dotnet/arcade#17907` 已 **CLOSED**（2026-12-18，按 jkotas 方向不再扩展 unsupported denylist；最终直接删除 `#17723` 的 OpenHarmony 条目）；
  - `dotnet/dotnet-buildtools-prereqs-docker#1863` 仍被 `openssl-3.5.10.tar.gz` 404 阻塞。

下一步在 fork 上继续推进的最小闭环：

1. **P1-2 clean pack 消费 E2E（最高优先级）**：把标准 allpacks 产出的 `artifacts/packages/Release/Shipping` 作为本地 feed，在干净 `net12.0` 项目用标准 `PublishAot=true` 验证 restore/publish、ELF 架构、静态/默认 shim 行为；同步确认 `Microsoft.NET.ILLink.Tasks` 来源；
2. **P1-1 输出形态与 C++ runtime 确定性**：将 OpenHarmony target 工具（ILCompiler/Crossgen2 等）的 split 输出/不裁剪与 `libc++_shared`、`libc++/C++ runtime` 注入做成正式条件/资产，消除 `OPENHARMONY_CXXRUNTIME_DIR` 和外部脚本依赖；
3. **P1-3 同 arch/arm64 host 交叉**：用 arm64 Linux runner 或等价环境验证 host==target 跨 OS 路径；至少记录未实跑项，不夸称完整闭环；
4. **下游 gate 验证（packs 可供给后）**：用本地 feed/约定 feed 依次处理 `sdk-ohos`（删除 `-p:NativeAotSupported=false`，探测 `dotnet-aot`/solution restore）、`aspnetcore-ohos`（删除 props/脚本 false，验证 bundled tools/E2E）、`maui-ohos`（删除 false，验证 HostApp AOT）；
5. **上游收口与矩阵**：跟进 `#139497`/`#139424`/`sdk#57618`/`#1863`；同步 `#139498` 合入后的 main 并删重复 hook；补 API 20/23/26 真机矩阵；最后在用户确认后删除 Arcade `#17723` denylist 条目并同步所有 vendored props，清理 fork 临时分支/脚本。

---

## 4.1 P1-1/P1-2/P1-3 与下游推进（2026-12-19 凌晨）

### P1-1 工具输出形态与 C++ runtime 确定性（runtime fork `fix/nativeaot-gate-p0`）

- `eng/toolAot.targets`：`AotOrSingleFile && UseNativeAotForComponents != true` 时，OpenHarmony target 工具 `PublishSingleFile=false`、`PublishTrimmed=false`；其他平台保持原行为。
- `ILCompiler_publish.csproj` / `crossgen2_publish.csproj`：OpenHarmony 且非 components-NativeAOT 时显式关闭 single-file/trim；`ILCompiler_inbuild.csproj` / `crossgen2_inbuild.csproj` 同步关闭 trimming。保留 `UseNativeAotForComponents=true` 路径的 NativeAOT trimmed publish（否则会触发 `PublishTrimmed is implied by native compilation and cannot be disabled`）。
- `AotCompilerCommon.props`：OpenHarmony target 工具 publish 时从 `OHOS_NDK_HOME/native/llvm/lib/<triple>/libc++_shared.so` 确定性复制 `libc++_shared.so` 到 output/publish（随 pack 进入 `tools/`）；删除 `Microsoft.DotNet.ILCompiler.pkgproj` 中依赖环境变量 `OPENHARMONY_CXXRUNTIME_DIR` 的 `libstdc++.so.6`/`libgcc_s.so.1` 注入。
- 新增 probe workflow 包内容校验（`tools/` 关键文件、`libc++_shared.so`、ELF machine、`readelf -d` NEEDED、`runtime.json`、host ilc `--version`、target ilc/crossgen2 包完整性）与 clean local-feed consumer E2E（`NuGet.config` 仅指向 `artifacts/packages/Release/Shipping`，最小 `net12.0`/`openharmony-arm64` 项目只设标准 `PublishAot=true`，调用 `SHA256.HashData` 以强制链接 crypto archive；本地 feed harness 仅按本地包版本更新 Known* 版本/RID 和 RID graph）。
- 首次验证 run `50403733364`（`allpacks` + `clr+libs+packs+tools.illink`）：
  - bootstrap/build、ILLink.Tasks 打包、包内容/ELF 校验全部 **SUCCESS**；
  - target ilc pack `runtime.openharmony-arm64.Microsoft.DotNet.ILCompiler` 28/32MB 级拆分布局：**229 个 tools 文件**，缺项 none，包含 `tools/ilc`(aarch64)、`tools/ilc.dll`、`tools/ilc.deps.json`、`tools/System.Private.CoreLib.dll`、`tools/libcoreclr.so`/`libhostfxr.so`/`libhostpolicy.so`、`tools/libc++_shared.so`；target crossgen2 pack **227 个 tools 文件**，同样包含 framework 与 `libc++_shared.so`；
  - `libcoreclr.so`/`libhostfxr.so`/`libhostpolicy.so` 的 `NEEDED` 仅为 `libc++_shared.so` + `libc.so`（**不再依赖 libstdc++/libgcc_s**）；`tools/ilc` 与 `tools/crossgen2` 为 aarch64 ELF，NEEDED 仅 `libc.so`；
  - host ilc pack `runtime.linux-x64.Microsoft.DotNet.ILCompiler` 含 `tools/ilc`(x86-64)、`libclrjit_universal_arm64_x64.so`、`libjitinterface_x64.so`，实际运行 `--version` `rc=0`/`12.0.0-dev`；
  - NativeAOT runtime pack 含 37 个 native 文件 + 362 个 runtime lib 文件；`Microsoft.NETCore.App.Runtime.openharmony-arm64` 的 `libSystem.Security.Cryptography.Native.OpenSsl.so` NEEDED 仅 `libc.so`（无共享 OpenSSL 依赖）；`libSystem.Globalization.Native.so`/`libSystem.Native.so` NEEDED 仅 `libc.so`；
  - 首次 consumer E2E 失败于 harness 配置而非 packs：`NETSDK1083 openharmony-arm64 not recognized`（harness 指向了 `runtime.json`，而 fork 已将 openharmony RID 移到 `PortableRuntimeIdentifierGraph.json`）以及 `Microsoft.NET.ILLink.Tasks` 本地打包版本 `12.0.0-ci` 与 consumer 期望 `12.0.0-dev` 不一致。已在 workflow 中修正（改用 portable graph、pack 时固定 `PackageVersion/VersionSuffix`、KnownILCompilerPack 显式 `ILCompilerRuntimePackNamePattern`），并在 `Build.proj` 的 bootstrap 布局中显式复制 `runtime.json`/`PortableRuntimeIdentifierGraph.json`；
  - **最终验证 run `50408930780`（`allpacks` + `clr+libs+packs+tools.illink`）全部 SUCCESS**：bootstrap/build、ILLink.Tasks 打包（`Microsoft.NET.ILLink.Tasks.12.0.0-dev.nupkg`）、包校验、clean consumer E2E、运行 feed artifact 上传均通过；
  - clean consumer E2E 输出：`restore_rc=0`、`publish_rc=0`（0 warnings / 0 errors）；`hello` 为 **aarch64 ELF（machine 183，1,388,872 B）**，`readelf -d` 的 `NEEDED` **仅有 `libc.so`**（无 `libssl`/`libcrypto`/`libc++_shared` 依赖）；实际链接命令使用 `OHOS NDK clang` + `--sysroot=/opt/ohos-sdk/linux/native/sysroot` + `--target=aarch64-linux-ohos`，并链接 runtime pack 的 `libSystem.Native.a`/`libSystem.Globalization.Native.a`/`libSystem.IO.Compression.Native.a`/`libSystem.Security.Cryptography.Native.OpenSsl.a` 等静态库；Program 调用 `SHA256.HashData` 强制走默认 OpenSSL shim archive；
  - consumer harness 仅添加本地 feed 版本/RID 映射（`Directory.Build.props/targets` + `NuGet.config`），项目文件只使用标准 `TargetFramework=net12.0`、`RuntimeIdentifier=openharmony-arm64`、`PublishAot=true`；
  - 产出 feed artifact `ohos-nativeaot-runtime-feed-allpacks`（216,835,937 B，artifact id `17277428662`），可作为下一步下游 E2E 的候选 feed。

### P1-3 arm64 host 同 arch 交叉验证

- 新增 `.github/workflows/ohos-nativeaot-arm64-host-probe.yml`，在 `ubuntu-24.04-arm` 原生 arm64 runner 上运行 run `50405117997`：**SUCCESS**。
- 实跑证据：
  - arm64 SDK `12.0.100-alpha.1.26557.102` 安装成功（`OS Platform: Linux`, `RID: linux-arm64`, `Architecture: arm64`）；
  - 实际 `Subsets.props`/`OSArch.props` 求值：`host=linux hostArch=arm64 buildArch=arm64 targetOS=openharmony targetArch=arm64 cross=true nativeAotSupported=true crossOS=true useNativeAotForComponents=true bootstrapSubsets=host.native+libs.sfx+libs.pretest+clr.nativeaotlibs+clr.nativeaotruntime+libs.native`；
  - 实际 `Microsoft.NETCore.Native.Unix.targets` 目标求值：`CppCompilerAndLinker=<fake NDK>/native/llvm/bin/clang`、`SysRoot=<fake NDK>/native/sysroot`、`LinkerFlavor=lld`、`CrossCompileArch=aarch64`、`CrossCompileAbi=ohos`、`TargetTriple=aarch64-linux-ohos`。
- 限制（已记录）：OpenHarmony SDK 压缩包只提供 `native-linux-x64-*.zip`（`eng/docker/openharmony/build-ohos-assets.sh:32` 解包 `native-linux-x64-*`），没有可用于原生 arm64 主机的 NDK 工具链，因此 arm64 host 上的完整 native 编译仍需 x64 工具链/QEMU 或新增 arm64 NDK 资产；本次验证覆盖 arm64 host 的 MSBuild 图与交叉目标属性，不声称已完成 arm64 host 全量构建。

### 下游 gate 移除准备（fork 分支提交，待 runtime packs feed 后做完整 E2E）

- `aspnetcore-ohos` `feature/openharmony` @ `d0dd8796cfbf`：删除根 `Directory.Build.props` 的 OpenHarmony `NativeAotSupported=false` 覆盖；删除 `eng/ohos/build-openharmony.sh` 的 `-p:NativeAotSupported=false`；更新 README/AGENTS。
- `maui-ohos` `feature/openharmony` @ `d29b19af16c2`：删除 `Directory.Build.props` 的 OpenHarmony `NativeAotSupported=false`；`Controls.TestCases.HostApp.csproj` 条件简化为 `_UseNativeAot == true`。
- `sdk-ohos` `feature/openharmony` @ `36e624cdbff6`：删除 `build-ohos-all.sh` 中 aspnetcore stage 的 `-p:NativeAotSupported=false`；更新 `GenerateLayout.targets`/`check-sdk-arch.py`/`pack-sdk.sh` 关于 OpenHarmony `dotnet-aot` 尚未发布的说明；`test-sdk-arch-check.sh` 21/21、其余脚本测试通过（`test-packsplit-equivalence.sh` 为既有 stage4 模拟失败，与本次改动无关）。`dotnet-aot` 继续由既有 `_DotnetAotTargetOSSupported` 白名单显式关闭，未把它伪装成 `NativeAotSupported` gate。
- 注意：下游 fork 的 vendored `eng/common/native/NativeAotSupported.props` 仍含 Arcade #17723/#17907 的 OpenHarmony 拒绝条件；按约束，最终删除与全仓同步留到用户确认后的 Arcade 移除 PR。因此当前下游 E2E 需使用 `/p:NativeAotSupported=true` 才能在无 override 前验证新路径，完整 E2E 还需把 runtime 标准构建产出的 12.0 packs 放入约定 feed（或 runner 本地 feed）。

---

## 5. 关键风险与不要踩的坑

- **不要把 `NativeAotSupported` 当成用户级 `PublishAot` 开关**：它是仓库构建能力总闸。用户 `dotnet publish` 真正依赖的仍是 ILCompiler + runtime packs 在 feed 中可解析。
- **不要等官方 NuGet**：`#137243` 已关闭，继续等只会卡死。FreeBSD/OpenBSD 已证明 `NativeAotSupported=true` + `IsOfficial=false` + 社区/平台 feed 是可行先例。
- **不要再用全局 `/p:UseBootstrapLayout=true` + 手工 seed 冒充社区 RID bootstrap**：正确路径是 `./build.sh ... --bootstrap` / `--use-bootstrap`，让 bootstrap subset 产出完整 `artifacts/bootstrap/<rid>/{ref,lib,host,aotsdk,ridgraph,build}`；否则会人为制造 F4/F5 或掩盖 bootstrap 布局缺失。
- **不要让产品构建依赖在求值时尚未生成的 import**：bootstrap 会清理 `artifacts/bin`；`BuildIntegration` targets 必须进 bootstrap 布局并优先被引用，否则 F6 会复现。
- **不要把全局 `UseAppHost=false` / 临时 `SelfContained=false` 当修复**：会触发 `NETSDK1067` / `NETSDK1098` / `NETSDK1102`，也对设备输出形态没有帮助；host 工具与 target 工具需分清，最终在 upstream 项目/targets 中正式表达 OpenHarmony split/不裁剪等约束。
- **不要破坏分层**：runtime 只保留通用 NativeAOT/build integration/静态 archive hook；OpenSSL 三件套、ICU 资产、HAP 打包/签名留在 workload/SDK；不要把这些策略塞回 runtime/sdk。
- **不要忽略 `NativeAotSupported` 的隐形消费者**：`compile-native.proj`、Crossgen2、liveBuilds、trimming tests、bootstrap 都会随 gate 打开而改变行为，这是“删一行”方案最容易漏掉的地方；`Subsets.props:47` 的空属性比较还会让移除 OpenHarmony 排除后所有非 Windows 交叉构建切到 `UseNativeAotForComponents=true`，必须显式修正/验证，不能误以为只有 host==target 才走该路径。
- **C++ runtime 与静态 OpenSSL 必须确定性**：`OPENHARMONY_CXXRUNTIME_DIR` / 外部脚本产包不能作为长期契约；OpenSSL 必须遵守 3.5.10 LTS + PIC、`no-shared` 禁止、动态默认不改。
- **服务分支节奏**：先在 main/12.0 完成闭环；`release/ohos-11.0.2` 仍受官方 11.0.2 runtime/aspnetcore packs 缺失阻塞（预计 2027-01-12），不要用移除 gate 制造新的 11.0.2 构建失败；冻结的 `v11.0.100-openharmony` 发布资产不要动。
- **API 20 设备缺口**：没有 API 20-22 真机/CI 就不能诚实声称完整矩阵；至少应先解决设备来源，或者在支持声明中明确边界。
- **fork/上游流程约束**：未获用户确认不新开上游 PR；不重定基/合并上游 PR；临时探针只留 fork。

---

## 6. 相关现有文档与上游引用

- `docs/plans/2026-12-18-ohos-nativeaot-gate-consumer-audit.md`：consumer 审计、GitHub Actions 探针矩阵与日志证据
- `docs/plans/2026-12-17-ohos-fork-only-ledger.md`：fork-only / upstream-ready 账本与退出条件
- `docs/plans/2026-12-17-ohos-porting-upstream-aligned-guidance.md`：P0-2 NativeAOT 标准接线与验收
- `docs/plans/2026-12-17-ohos-upstream-nativeaot-prs.md`：`#139497` / `#139498` 详情与验证
- `docs/plans/2026-11-04-ohos-nativeaot-static-openssl.md`：静态 OpenSSL AOT 方案与真机证据
- `docs/plans/2026-10-03-ohos-aotpack-structural.md`：AOT runtime pack 的 shim / static archive 拆分
- `docs/plans/2026-09-03-nativeaot-platform-analysis.md`：NativeAOT 在 macOS / linux-musl / OpenHarmony 分流机制
- `docs/workflow/building/coreclr/cross-building.md`：community RID 的 `--bootstrap` / `--use-bootstrap` 标准文档
- `dotnet/runtime#139497`（OPEN → 2026-12-19 已回复 `discussion_r4990385635` 并计划关闭/下游化；已推送 redesigned PR 分支：本地 `c47a26c39bb` / 远端 `8f2db71594bc`，改为 OpenHarmony 复用 runtime-pack direct archive、无新增属性；2026-12-19 按 jkotas review redesign）
- `dotnet/runtime#139498`（MERGED，ILCompiler native sources for ELF hosts，merge commit `8208034bef8b`）
- `dotnet/runtime#139493`（MERGED，OpenHarmony ICU loader）
- `dotnet/arcade#17723`（MERGED，临时 `TargetOS != openharmony`）
- `dotnet/arcade#17907`（CLOSED，临时 cross-target 检查已按维护者方向关闭）
- `dotnet/dotnet-buildtools-prereqs-docker#1863`（OpenSSL 3.5.10 mirror / prereqs 镜像）

---

## 4.2 2026-12-19 下游实际 E2E 与 arm64 host 分析

### 下游实际 E2E（使用 runtime feed artifact `17277428662`）

临时探针分支 `springmin/runtime-ohos:ci/downstream-e2e` 从 run `50408930780` 下载 `ohos-nativeaot-runtime-feed-allpacks`，在项目用 Docker 镜像（含 NDK 与静态 OpenSSL/ICU）中分别验证 aspnetcore / sdk / maui。最终 aspnetcore run `50420812260` **SUCCESS**；sdk / maui 证据来自 run `50418234927`。所有探针只留在 fork，未改上游或默认分支。

- **aspnetcore-ohos（实际构建成功）**
  - 先发现并修复 12.0 下游脚本缺口：`eng/ohos/build-openharmony.sh` 在 `--no-build-nodejs` 的 runtime-pack-only 构建中没有排除 components web assets，触发 `Microsoft.AspNetCore.App.Internal.Assets` 的 `staticwebassets.build.json not found`；fork 补上 `-p:IncludeComponentsWebAssets=false`（对齐 `sdk-ohos` stage3 既有参数），提交 `springmin/aspnetcore-ohos@0540fae46ae8`（本地 `759b67347c`，tree 一致）。
  - 使用 `NativeAotSupported=true` 环境变量 + 注入 `sdk-ohos/eng/PortableRuntimeIdentifierGraph.openharmony.json` + `--runtime-version 12.0.0-dev --runtime-feed <artifact>`，`eng/ohos/build-openharmony.sh --arch arm64` **构建成功**（0 warnings / 0 errors，约 2m01s）：产出 `Microsoft.AspNetCore.App.Runtime.openharmony-arm64.12.0.0-dev.nupkg`（4,616,635 B）、`aspnetcore-runtime-12.0.0-dev-openharmony-arm64.tar.gz`（22,390,086 B）。
  - Bundled tools AOT（`src/Tools/NativeAot/aspnetcoretools.csproj`，聚合 `dotnet-dev-certs` / `dotnet-user-jwts` / `dotnet-user-secrets`）：属性求值显示 `NativeAotSupported=true`、`PublishAot=true`、`RuntimeIdentifiers` 默认包含 `openharmony-x64;openharmony-arm64`。显式限制 `-r openharmony-arm64` / `RuntimeIdentifiers=openharmony-arm64` 后，默认 shim archive 链接失败于 `X509_*` / `PEM_write_bio_X509` 等未定义符号（OpenHarmony NativeAOT X.509 需要静态 OpenSSL，且默认 pack 的 crypto archive 是 dlopen shim）；按 workload 约定在同 job 用 `runtime-ohos/scripts/build-ohos-aot-static-openssl.sh --openssl-dir /opt/ohos-assets/openssl` 构建 direct archive（38 个 native 编译步骤），再以 `-p:StaticOpenSslLinking=true -p:StaticOpenSslCryptoArchive=.../libSystem.Security.Cryptography.Native.OpenSsl.a`（harness 加 `-L`）重试，**发布成功**：`libaspnetcoretools.so` 15,723,896 B，ELF machine 183（aarch64），`NEEDED` 仅 `libc.so`，SONAME `libaspnetcoretools.so`；同时产出三个工具 launcher/runtimeconfig。
  - `NativeAotTestApp.csproj` 属性探针：`NativeAotSupported=true`、`E2ECompileTestHarness=true` 时 `ExcludeFromBuild` 为空、`PublishAot=true`、`SelfContained=true`（该探针未传 `-r`，`RuntimeIdentifier` 仍显示 host 默认 `linux-x64`；实际 test-app 发布尚未执行）。
  - 说明：bootstrap SDK 12.0.100-alpha.1.26571.102 与 stock SDK 仍需 test harness 的 `KnownFrameworkReference`/`KnownRuntimePack`/`KnownILCompilerPack`/`KnownAppHostPack`/`KnownILLinkPack` 更新才能解析本地 feed；`sdk-ohos` 构建出的 12.0 fork SDK 已在 `GenerateBundledVersions.targets` 中带 `openharmony-*` RID 列表（见下）。默认 bundled tools 多 RID 列表含 `openharmony-x64`，本 feed 仅含 arm64，完整多 RID tools 发布仍需 x64 pack 或调整 RID 列表。

- **sdk-ohos（`dotnet-aot` / solution restore 风险探针）**
  - `src/Cli/dotnet-aot/dotnet-aot.csproj` 属性：`NativeAotSupported=true`、`PublishAot=true`、`RuntimeIdentifier=openharmony-arm64`、`TargetOS=openharmony`。
  - `src/Layout/redist/redist.csproj` 属性：`_ShouldPublishDotnetAot=false`、`_DotnetAotTargetOSSupported` 空（独立白名单仍排除 openharmony），`HostOS=linux`、`TargetOS=openharmony`、`TargetRid=openharmony-arm64`；即 `dotnet-aot` 在 12.0 SDK 布局中仍显式关闭，未用 `NativeAotSupported` gate 伪装。
  - `dotnet restore src/Cli/dotnet-aot/dotnet-aot.csproj`（`TargetOS=openharmony -p:TargetArchitecture=arm64 -p:TargetRid=openharmony-arm64 -p:NativeAotSupported=true -p:MicrosoftNETCoreAppRuntimePackageVersion=12.0.0-dev` + 本地 feed + RID graph）：
    - 不带 Known* harness（stock bootstrap SDK）：失败 `NETSDK1203: Ahead-of-time compilation is not supported for the target runtime identifier 'openharmony-arm64'`；
    - 带 Known* harness（对应 sdk-ohos `GenerateBundledVersions.targets` 的 Net120 openharmony RID 列表）：restore **成功**，`artifacts/obj/dotnet-aot/project.assets.json` 解析到 `runtime.openharmony-arm64.Microsoft.DotNet.ILCompiler/12.0.0-dev`（来自 feed）。
  - `eng/ohos-install/build/build-ohos-all.sh` 已无 `NativeAotSupported=false`；完整 `sdk.slnx` 全量 restore 未执行（单项目精准验证了 dotnet-aot 风险）。

- **maui-ohos（HostApp 属性与阻塞）**
  - `Controls.TestCases.HostApp.csproj` 在 `-p:NativeAotSupported=true -p:_UseNativeAot=true` + openharmony-only 平台选择下属性求值 PASS：`NativeAotSupported=true`、`_UseNativeAot=true`、`PublishAot=true`、`TargetFrameworks=net12.0-openharmony;`、`IncludeOpenHarmonyTargetFrameworks=true`（fork 已删除 OpenHarmony `NativeAotSupported=false` 与 HostApp 条件旧门控）。
  - 实际 HostApp restore 被 **12.0 OpenHarmony workload 缺失** 阻塞：`MauiSamplePlatforms=net12.0-openharmony` 下报 `NETSDK1139: The target platform identifier openharmony was not recognized`，容器 `dotnet workload list` 为空；`sdk-ohos` 12.0 readiness 亦明确 12.0 workload bundle 尚未发布。HostApp AOT publish / IL gate 需等 12.0 workload bundle/SDK 产物后才能实跑。

### arm64 host（本机原生 OpenHarmony）完整 native 编译可行性

结论：**当前不能零配置直接跑通完整 native 编译**；“不需要 Linux x64 NDK”这一点在编译器层面成立，但仍有 .NET 12 SDK、资产与 host 运行环境硬阻塞。

- **本机事实**：HarmonyOS 7.0.0.130 / API 26，aarch64，20 核，31G RAM（空闲约 1G，swap 46G 可用），约 497G 可用磁盘。本地 `.NET SDK 11.0.101`（`dotnet --info` 报 `OS Platform: Linux`、`RID: openharmony-arm64`，已装 workload 1.0.7）。
- **本地工具链可直接替代 x64 Linux NDK**：`$OHOS_SDK_ROOT=/storage/Users/currentUser/.harmonybrew/opt/ohos-sdk` 下的 `ohos-sdk-native 26.0.0.38` 含 `native/build/cmake/ohos.toolchain.cmake`、`native/llvm/bin/clang`（15.0.4，target `aarch64-unknown-linux-ohos`）、`native/sysroot` 与 `native/llvm/lib/aarch64-linux-ohos/libc++_shared.so`。实测用该 toolchain 配置/编译/运行最小 CMake C 程序成功（aarch64 musl ELF）；`OHOS_NDK_HOME=$OHOS_SDK_ROOT`（注意必须是含 `native/` 的 SDK 根，而不是 `.../ohos-sdk/native`）同时满足 `build-commons.sh` 的 toolchain 文件检查与 `AotCompilerCommon.props` 的 `libc++_shared.so` 注入路径。本地 clang 直接编译运行 hello 也成功。
- **但脚本并未自动免 NDK**：`eng/native/build-commons.sh` 对任何 `targetOS=openharmony`（含 host==target）都强制要求 `OHOS_NDK_HOME` 并传 `CMAKE_TOOLCHAIN_FILE`；不设置即报错。`eng/common/native/init-os-and-arch.sh` 能通过 `param get const.ohos.fullname` 识别 `openharmony/arm64`，但 `eng/OSArch.props` 写死 `_hostOS=linux`（与 .NET 在 OHOS 上报 `OS Platform: Linux` 一致），MSBuild 图等价于 `HostOS=linux` 的 arm64 同架构跨 OS 路径（与 P1-3 `ubuntu-24.04-arm` 探针一致）；本机构建需像 `scripts/ohos-runtime-interp-fullbuild.sh` 那样显式 `-os openharmony -arch arm64 --cross`（或修正 OSArch/native-host 路径），不是直接 `./build.sh` 零参数。
- **头号硬阻塞：没有 .NET 12 OpenHarmony bootstrap SDK**。runtime `feature/openharmony` `global.json` 要求 `12.0.100-alpha.1.26557.102`，本机只有 OpenHarmony `11.0.101`；实测 `./eng/common/dotnet.sh --version` 在 `public_location` 与 `dotnetbuilds` 都失败：`dotnet_install: Error: OS name could not be detected: UName = HarmonyOS`。上游 `dotnet-install.sh` 不识别 HarmonyOS，且 Linux arm64 glibc SDK 无法在 OHOS musl 运行；`sdk-ohos` 12.0 readiness 明确 12.0 SDK 资产尚未发布。旧脚本的 `global.json` 版本别名技巧只适用于同代已安装 SDK，无法用 11.0.101 编译 net12.0 源码。
- **其它缺口**：
  - 本地 sysroot 只有基础 musl 静态库与 `libicu.so`，没有 runtime 构建需要的静态 `libssl.a/libcrypto.a/libicuuc.a/libicui18n.a`（强制的 host staging 或复用/构建 OHOS 静态资产；本地已有 `ohos-aot-static-openssl-11.0.1-3.5.10-pic` 但缺 ICU 且版本线为 11.x）。
  - 本机 CLI/hishell 域拒绝新生成的未签名 ELF 执行（实测复制过来的静态 Go `actionlint` 执行 `Permission denied`；旧脚本亦记录新构建 `libcoreclr.so` 只能从已签名 HAP/app bundle 加载）。即便编译完成，构建期新产出的 host 工具/`libcoreclr.so` 可能需要先签名或打包 HAP 才能运行。
  - 旧 host 脚本记录的 quirk 仍适用：`uname -s=HarmonyOS` 需 shim（dotnet-install/gen-buildsys）、seccomp 禁 `/tmp` UNIX socket → `/m:1`+关 MSBuild server/node reuse（本机实测出现 `MSBuild server unavailable`）、静态图 restore PNSE → `RestoreUseStaticGraphEvaluation=false`、`dotnet tool restore` 不可用、lld 的 `libxml2.so.16` 需 `LD_LIBRARY_PATH`、csc livelock 需串行/`DOTNET_PROCESSOR_COUNT=1`/watchdog、内存仅约 1G 空闲等。
  - 本地 GitHub runner：`actions-runner-aspnet` 与 sdk runner 均离线，`runtime-ohos` 未注册任何 runner；现有 runner 是通过本地 dotnet 11 SDK 启动的 shell wrapper，标签含误导性的 `X64/Linux`；GitHub 托管 Node actions（checkout/upload-artifact）所用 glibc node 在本机不可执行，native-host workflow 必须无 container、用 shell `git clone` 并避免 Node actions。现有 runner 的 `os-arm64` 标签可用于自托管，但需先注册/启动并补 12.0 SDK。

**建议顺序**：先在 Linux x64 CI 完成并发布 12.0 OpenHarmony SDK（由 `sdk-ohos` 12.0 构建产出，含 fork 的 openharmony Known* 列表），在设备上安装该 SDK；再为本地 runner 注册 `[self-hosted, openharmony, ohos-arm64]` 并跑一个 `--bootstrap` 小探针（非全量）验证 `OHOS_NDK_HOME=$OHOS_SDK_ROOT`、静态 OpenSSL/ICU 资产与签名/执行策略；确认后再评估全量 native 构建。当前不要把“静态 C 编译可行”外推为“完整 runtime native 编译已可行”。

---

## 4.3 最小 12.0 OpenHarmony SDK 构建与真机首包验证（2026-12-19）

### 最小 SDK 构建（fork 探针，仅用现有 12.0 runtime feed + aspnetcore 12.0 pack）

- 在 `springmin/runtime-ohos:ci/downstream-e2e` 的探针 workflow 增加 `sdk-12-build` job（仅 fork），消费：
  - runtime feed artifact `ohos-nativeaot-runtime-feed-allpacks`（id `17277428662`，run `50408930780`）；
  - aspnetcore 12.0 pack artifact `downstream-e2e-aspnetcore`（run `50420812260`，含 `Microsoft.AspNetCore.App.Runtime.openharmony-arm64.12.0.0-dev.nupkg`）。
- 配置：`RT_VERSION=12.0.0-dev`、`OPENSSL_VERSION=3.6.5`（仅探针容器内匹配已有静态 crypto shim/资产，不是最终发布策略；11.x/最终策略仍为静态 OpenSSL 3.5.10 LTS + PIC、禁止 `no-shared`）、本地 HTTP feed、`TMPDIR=$WORK/tmp`（规避容器跨设备 `os.replace` EXDEV）。SDK restore 额外需要 win-x86/win-x64/win-arm64 runtime packs 12.0.0-dev，探针在本地 feed 生成 3 个最小 stub nupkg（仅探针，不是产品方案）。
- 结果：`sdk-12-build` 构建成功（0 warnings / 0 errors，约 5 分 55 秒），run `50426751904` 产出 artifact `minimal-sdk-12-e2e`（id `17284965332`）；并发布到 fork 临时 release `springmin/runtime-ohos@ci-minimal-sdk-12`，资产 `dotnet-sdk-12.0.100-openharmony-arm64.tar.gz` 196,464,337 B，SHA-256 `299a8ba0eb2705147e5804cd96f31aff1acf51bcacd4765f8f89b3fd4472fc1d`。
- tarball 顶层包含：`dotnet`、`dnx`、`sdk/12.0.100`、`shared/Microsoft.NETCore.App/12.0.0-dev`、`host/fxr/12.0.0-dev`、`packs/Microsoft.NETCore.App.Ref/12.0.0-alpha.1.26564.101`、`packs/Microsoft.AspNetCore.App.Ref/12.0.0-alpha.1.26564.101`、`packs/Microsoft.NETCore.App.Host.openharmony-arm64/12.0.0-dev`、`templates/12.0.0-alpha.1.26564.101`、`icu/OpenHarmony-v6.0.0.1-Release`（ICU 72.1）与 `icu/OpenHarmony-v6.1-Release`（ICU 74.2）、`.codesign` 签名；最小 SDK 未包含 workload manifests 与 AspNetCore shared framework。
- 过程中的探针问题不影响 SDK 产物：首次 run `50423855273` 因 win runtime packs 缺失失败（stub 后解决）；`50424450920` 因容器跨设备 rename EXDEV 失败（设置 `TMPDIR` 后解决）；`50425460309` 与 `50426751904` 均 `pack_sdk_rc=0`；inspect step 的 `tar | head` SIGPIPE 已修复为写文件后再截取。

### OpenHarmony 真机验证（HAD-W24，HarmonyOS 7.0.0.130 / API 26，aarch64）

将 tarball 解压到宿主机可写目录后在本地执行（`DOTNET_ROOT` 指向解压根）：

1. **裸启动失败（ICU 环境）**：直接运行 `dotnet --version`/`--info` 会从系统 `/system/lib64/platformsdk/libhmicui18n.z.so` 加载 ICU 并失败：`Cannot get symbol ucol_closeElements_74 from libicui18n` → `Signal 6`。该设备的系统 `libhmicui18n.z.so` 虽有 ICU 74 符号但缺少 `ucol_closeElements_74`；这是新 OpenHarmony ICU loader 直接命中系统库的缺口。带上 SDK 内置 ICU 74.2 资产后正常：
   - `LD_LIBRARY_PATH=sdkroot/icu/OpenHarmony-v6.1-Release`、`ICU_DATA=.../OpenHarmony-v6.1-Release`：`dotnet --version` → `12.0.100`；`dotnet --info` → `OS Platform: Linux`、`RID: openharmony-arm64`、Host `12.0.0-dev` commit `36d2e38eb0`、workload version `12.0.100-manifests.e3b0c442`、无 workload。
   - 也验证了 `LD_LIBRARY_PATH=.../OpenHarmony-v6.0.0.1-Release`（ICU 72.1 资产）可运行 `--version`；`DOTNET_ICU_VERSION_OVERRIDE=72` 在系统库缺符号时不能修复该崩溃（回退仍被系统 `libhmicui18n.z.so` 拦住）。
   - **后续要求**：12.0 SDK/workload 需要提供面向设备的 ICU 环境（例如 CLI 启动 wrapper 按 API band 选择/预加载 SDK 内 `icu/` 资产并设置 `ICU_DATA`，或 HAP host preload 路径），否则设备上直接调用 `dotnet` CLI 会命中系统 ICU 符号缺口。
2. **JIT build/run 成功**：
   - `dotnet new console`（默认 `TargetFramework=net12.0`）→ 本地空 feed restore 成功（192 ms）→ `dotnet build` 0 warnings/0 errors → `dotnet run`/apphost 均输出 `Hello, World!`（exit 0）。
   - 托管 globalization 测试输出：`RuntimeInformation.FrameworkDescription=.NET 12.0.0-dev`、`OS=HarmonyOS HongMeng Kernel 1.13.0`、`RID=openharmony-arm64`、`CultureInfo` 数量 860、`de-DE` 数字 `1.234,56`、`SHA256` 正常。
3. **self-contained JIT publish 成功**：用本地 feed（加入 aspnetcore 12.0 runtime pack 后 restore NU1101 解决）执行 `dotnet publish -c Release -r openharmony-arm64 --self-contained true` → 产出 apphost AArch64 ELF 并成功运行（exit 0，输出同上）。说明极简 SDK + runtime/aspnetcore pack feed 已能闭合 framework-dependent 与 self-contained 的 JIT 发布。
4. **NativeAOT publish + 真机运行成功（含两项 host quirk 处理）**：
   - `dotnet publish -c Release -r openharmony-arm64 -p:PublishAot=true -p:NativeAotSupported=true` 在极简 SDK 中正确解析 `runtime.openharmony-arm64.Microsoft.DotNet.ILCompiler/12.0.0-dev` 与 `Microsoft.NETCore.App.Runtime.NativeAOT.openharmony-arm64/12.0.0-dev`（来自本地 feed）。
   - quirk A：NuGet 缓存的 `tools/ilc` 等 25 个 ELF 未签名，真机执行 `ilc` 报 `Permission denied`；用宿主已有 `/storage/Users/currentUser/.dotnet/selfsign` 对 `tools/` 下 ELF 自签名后 `ilc --version` 返回 `12.0.0-dev`。后续 12.0 workload/包安装流程需覆盖 arm64 自举宿主的 host 工具签名（x64 CI 交叉构建不受影响）。
   - quirk B：本机 OHOS NDK 的 `ld.lld` 不带 zlib，NativeAOT 默认 `-gz=zlib` 报 `ld.lld: error : --compress-debug-sections: zlib is not available`；追加 `-p:CompressSymbols=false` 后链接成功。后续需在 NativeAOT OpenHarmony targets 中默认关闭 `CompressSymbols` 或明确工具链要求。
   - 最终 `publish_rc=0`：产物 `hello` 约 1.5 MB，AArch64 ELF，含 `.codesign` 段，`NEEDED` 仅 `libc.so`。执行输出 `Hello from .NET 12 OpenHarmony NativeAOT!`、`RID=openharmony-arm64`、`culture=Chinese (Simplified, China) count=860`、`de-DE number=1.234,56`、`isNativeAot=True`，exit code 0。
   - 加密 AOT 说明：带 `SHA256.HashData` 的 NativeAOT 程序在运行到 OpenSSL 时按默认 shim 报 `No usable version of libssl was found`（需在二进制旁部署 `libssl.so.3`/`libcrypto.so.3`，或按 workload 约定使用 `StaticOpenSslLinking=true` + direct archive 静态链接）；本次未构建 direct archive，非加密 NativeAOT 路径已验证，加密路径沿用 §4.2 中 aspnetcore tools 的静态 OpenSSL direct archive 证据。

### 结论与下一步

- 极简 12.0 SDK 已证明可由现有 runtime feed + aspnetcore 12.0 pack 构建并在真机完成 JIT、self-contained 与 NativeAOT 发布/运行（NativeAOT 需 `CompressSymbols=false` + host 工具签名；加密功能需静态 OpenSSL direct archive）。
- 下一步：构建并发布包含 workload manifests/packs 的 12.0 OpenHarmony workload bundle（含 CLI ICU wrapper/环境、host 工具签名方案与静态 OpenSSL 资产），再跑 `maui-ohos` HostApp AOT / IL gate 与 `sdk-ohos` 完整 restore 验证；之后处理最终 Arcade unsupported 条目删除（需用户确认）。

---

## 4.4 12.0 workload bundle、workload 真机闭环与 MAUI HostApp gate（2026-12-19 下午）

### 12.0 OpenHarmony workload bundle 1.0.16（fork，非正式发布）

- 在 `ohos-workload` 新增 fork 分支 `feature/openharmony-12`（远端 layout commit `969f3f9521ad`，docs commit `d39c4b2151d6`），新增 `manifests/12.0.100/microsoft.net.sdk.openharmony/`、`Microsoft.OpenHarmony.Sdk/1.0.5`、`Ref/Runtime.*/1.0.1`（`frameworkList`/`RuntimeList` TFM `12.0`）、`Templates/1.0.4`（模板 TFM `net12.0-openharmony*`），并补充 `docs/12.0-openharmony-workload.md`。
- Sdk pack 1.0.5 相对 11.0 的修正：
  - manifest `platforms` 增加 `openharmony-arm64`（否则设备端 `dotnet workload install openharmony` 报 `Workload ID openharmony isn't supported on this platform`）；安装后 `dotnet workload list` 显示 `openharmony 1.0.16/12.0.100`。
  - `Sdk/Sdk.targets` 对无 API 后缀的 `net12.0-openharmony` 默认 `TargetPlatformVersion=20.0`（此前为 `0.0`，触发 `SupportedOSPlatformVersion must be between 20.0 and 0.0` / `NETSDK1135`）。
  - `OpenHarmony.PlatformItems.targets` 的 `Microsoft.OpenHarmony` `KnownFrameworkReference` 由 `net11.0` 改为 `net12.0`；AspNetCore 旧版 pin 仍仅限 v11.0，net12 使用 SDK 自带 AspNetCore targeting/runtime pack 引用。
  - `templates/OpenHarmonyAppContextInitializer.cs` 增加 `#nullable enable` 与 `#pragma warning disable CA2255`，避免注入到 nullable disabled/warnings-as-errors 的库项目时编译失败。
  - `OpenHarmony.BuildContracts.targets` 的 local ILLink fallback 警告条件增加 `Exists(.../build/Microsoft.NET.ILLink.targets)`，消除空路径假警告。
  - `OpenHarmony.NativeAot.targets` 默认 `CompressSymbols=false`（NDK `ld.lld` 无 zlib，`-gz=zlib` 会链接失败）；新增 `_OpenHarmonyCodesignIlcTools` target：在 OpenHarmony host 的 NativeAOT publish 中于 `IlcCompile` 前调用 workload 自带 `OpenHarmonyCodesign`（ElfSigner）签名 NuGet ILCompiler pack 的 `tools/` ELF，x64 Linux 交叉构建自动跳过。
- 构建与发布：使用现有 runtime feed artifact `17277428662` + aspnetcore 12.0 pack，在本地完成 feed/ICU/asset 布局与 `SDK_BAND=12.0.100 sh scripts/pack-workload-bundle.sh`，产物发布到 fork prerelease `springmin/ohos-workload@ci-openharmony-workload-12`：
  - `openharmony-workload-1.0.16.tar.gz`：54,870,287 B，SHA-256 `8d19ec588da42559af200d25221f7fb50ad871b0eb91d2b3e71db11a747773ce`；
  - `ohos-aot-static-openssl-11.0.1-3.5.10-pic.tar.gz`：3,995,475 B，SHA-256 `47adb1cb01b21e4559354ff4976ea61c270a98ee23adf4a2638e09fca5d40b6d`（11.0.1 体系构建的 3.5.10 PIC 静态 OpenSSL + direct crypto archive，作为本次探针静态资产；12.0 专属资产仍需重建/pin）；
  - 同 release 的 `SHA256SUMS`。
- 探针限制（记录，不冒充产品完成）：Ref/Runtime pack 的受管 DLL 仍沿用 11.0 构建产物放入 `net12.0` 布局（restore/build 证明兼容，但正式 12.0 bundle 应以 `net12.0` 重编）；`scripts/prepare-packs.sh` 仍只服务 11.0 布局，需参数化；ICU `.so/.dat` 与 `libopenharmonyhost.so` 仍按仓库约定不入 git，由资产 bundle 物化。

### 12.0 workload 真机闭环（minimal SDK + workload 1.0.16）

- 把最终 bundle 安装到 minimal 12.0 SDK（API 26 设备）后：`net12.0-openharmony20.0` 与无版本 `net12.0-openharmony` 均 restore/build 成功；`net12.0-openharmony20.0` AOT publish 用全新 NuGet cache 验证自动签名路径：不手动 selfsign、不传 `CompressSymbols=false`，仅 `PublishAot=true`/`PublishAotUsingRuntimePack=true` 即 `publish_rc=0`，产出 `libhello-aot2.so`（1.1 MB，AArch64 ELF64 shared object，`.codesign` 存在，`NEEDED` 仅 `libc.so`）与 `libhello-aot2.so.dbg`（4.2 MB），证明 `_OpenHarmonyCodesignIlcTools` 与 `CompressSymbols` 默认生效。
- CLI ICU 环境：在 minimal SDK 上验证 `sdk-ohos/eng/ohos-install/dotnet-ohos` wrapper 无需手工环境即可 `--version`→`12.0.100`（通过 `param get const.ohos.apiversion`=26 选择 `icu/OpenHarmony-v6.1-Release` 并设置 `ICU_DATA`/`LD_LIBRARY_PATH`）；安装器 `setup_profile` 写同逻辑 profile。裸解压 minimal SDK tarball 直调 `dotnet` 仍需显式设这两项环境（或使用安装器/wrapper）。

### maui-ohos HostApp restore/build/AOT gate（fork 探针）

- fork 分支 `springmin/maui-ohos@ci/hostapp-12-aot-probe`（远端 commit `bdc7721596df`，本地 `0e00bb2f60`）做探针修补（未改上游/正式 feature 分支）：
  - `src/Core/maps/src/Maps.csproj`：`-openharmony` 编入 3 个 `*.Standard.cs` handler fallback，满足 `MapHandler`/`MapPinHandler`/`MapElementHandler` 接口（OpenHarmony 无原生地图实现）。
  - `src/Controls/src/Core/TabbedPage/TabbedPage.Mapper.cs`：`InstallPlatformViewFactory` 的 `#if PLATFORM` 改为 `#if PLATFORM && !OPENHARMONY`（OpenHarmony 无 `OnCreatePlatformView`）。
  - `src/BlazorWebView/src/Maui/OpenHarmony/BlazorWebViewHandler.OpenHarmony.cs`：新增最小 OpenHarmony partial（原包只有 Android/iOS/Windows/Standard partial，且 `PLATFORM` 已定义，主文件引用缺失成员）。
  - `src/Graphics/src/Graphics/PlatformImage.cs`：`#if !PLATFORM` 改为 `#if !PLATFORM || OPENHARMONY`，提供通用 `PlatformImage` 供共享 HostApp 测试页编译（真实绘制后端仍是 `Microsoft.OpenHarmony.Maui.Graphics`）。
  - `src/Controls/tests/TestCases.HostApp/**`：移除 56 个 `[XamlCompilation(...)]` 属性（含 1 个 assembly 级属性）；`XamlCompilationAttribute` 在 `NET12_0_OR_GREATER` 下是 `Obsolete(..., error: true)`。
- 探针环境/参数（如实记录 quirk）：
  - restore 用 minimal 12 SDK + 已安装 12.0 workload + runtime feed `/tmp/opencode/sdk12-feed`，不传旧的 `-p:RuntimeFrameworkVersion=12.0.0-dev`/`-p:MicrosoftNETCoreAppRuntimePackageVersion=12.0.0-dev`（后者会把平台 runtime pack 版本强改为 12.0.0-dev 并从 NuGet 下载，导致 `NU1101 Microsoft.OpenHarmony.Runtime.20.0.openharmony-arm64` 而非使用已安装 1.0.1 pack）；restore **成功**（12 个项目）。
  - `.buildtasks` 由缓存 NuGet 包 `11.0.10` 的 Microsoft.Maui.Core / Controls.BuildTasks / Resizetizer 任务文件与本次重编 SourceGen/BindingSourceGen/HybridWebViewSourceGen DLL 拼装；干净 `Microsoft.Maui.BuildTasks.slnf` 构建仍受 Resizetizer 的 Skia/Svg NuGet 依赖网络恢复缓慢阻塞（`Resizetizer` assets 缺失）。
  - net12 编译器拒绝 MAUI 11 代的 `updated-memory-safety-rules` feature flag，且既有 OpenHarmony `extern` P/Invoke 未标 `unsafe`/`safe`（CS9389），因此探针用 `-p:Features= -p:MemorySafetyRulesVersion=1 -p:TreatWarningsAsErrors=false`；正式迁移应修源码而不是长期禁用规则。
  - 发布/还原必须让 `NUGET_PACKAGES` 与 restore 使用的目录一致（探针为 `/tmp/opencode/sdk12-cli-home/.nuget/packages`）；否则 MSBuild `NuGetPackageRoot` 落到 `/storage/...`，ILCompiler targets 未导入，会静默退化成普通 self-contained publish（第一轮 publish 曾出现此假成功，已识别并重跑）。
  - AOT 命令：`dotnet publish -c Release -f net12.0-openharmony -r openharmony-arm64 --no-restore -p:NativeAotSupported=true -p:_UseNativeAot=true -p:OpenHarmonyStaticOpenSsl=true -p:OpenHarmonyStaticOpenSslDir=...`。
- 结果：
  - `dotnet build -c Release -f net12.0-openharmony` **成功**（2m10s；`Controls.TestCases.HostApp.dll` 11 MB；11 个工程依赖全部构建，含 Core/Controls/Maps/BlazorWebView/Foldable）。
  - `dotnet publish`（真实 NativeAOT，含 ILLink/ILC/静态 OpenSSL direct archive 链接）**publish_rc=0**：日志选择 11.0.1/3.5.10-PIC direct archive 并 `Generating native code`，产出 `libControls.TestCases.HostApp.so`（1.1 MB，AArch64 ELF shared object，`.codesign` 存在，`NEEDED` 仅 `libc.so`）+ `.so.dbg`（4.2 MB），0 warning/error shell 输出。
  - 说明：in-tree HostApp 在无 MAUI workload 的探针形态下没有 `openharmony_app_main`/managed Main 入口（workload 将 AOT OutputType 归一为 Library/Shared），因此 ILC 只 root 了共享库最小表面，`.so` 仅 1.1 MB；这是完整 NativeAOT 编译/链接链路的 gate 证据，不是可运行 HostApp HAP 产物。可运行 HostApp HAP 仍需 workload 的 HAP AOT entry-point 接线与后续 IL 裁剪告警整理。

### 下一步

1. 在 `ohos-workload` 12.0 分支补 `prepare-packs.sh` 的 `net12.0`/12.0 runtime pack 参数化，重编 `net12.0` 受管 Ref/Runtime 组件并刷新 12.0 bundle；补 12.0 selftest。
2. 生成并 pin 12.0 专属静态 OpenSSL 3.5.10 LTS + PIC direct archive（禁用 `no-shared`，保持静态默认），以及 12.0 workload ICU 资产 release 引用。
3. 修正 MAUI net12 编译兼容项（memory safety/feature flag、正式 OpenHarmony Maps/BlazorWebView/PlatformImage 支持或裁剪）并跑可运行 HostApp HAP AOT/IL gate；跑 `sdk-ohos` 完整 restore 验证。
4. 最后按用户确认处理 Arcade unsupported 条目删除/全仓同步。

---

## 4.5 12.0 workload 收口、HostApp 根化 AOT/HAP、静态 OpenSSL 资产与 `sdk.slnx` restore（2026-12-19 晚）

### ohos-workload 1.0.18 / Sdk pack 1.0.7（fork 探针）

- 在 `ohos-workload` fork 分支 `feature/openharmony-12`（远端 `a42a3d9e55002cfcacef45802939df273b1cb0a7`）收口 12.0.100 workload：
  - manifest 版本 `1.0.18`，`Microsoft.OpenHarmony.Sdk` `1.0.7`（Ref/Runtime 仍 `1.0.2`，runtime/aspnetcore `12.0.0-dev`，Templates `1.0.4`）。
  - Sdk 1.0.7 新增/修正：`OpenHarmony.NativeAot.targets` 的 `_OpenHarmonyApplyNativeAotRuntimePackLabel` 将 `FrameworkReference Update="Microsoft.NETCore.App" RuntimePackLabels="NativeAOT"` 限定到 `Microsoft.NETCore.App` 本身。1.0.6 无条件 Update 会把 `NativeAOT` 标签泄漏到 `Microsoft.OpenHarmony`，导致 AOT HostApp/HAP publish 解析不到平台 runtime pack；`selftest-nativeaot-wiring.sh` 增加回归断言（43 checks）。
  - 四个 TestHost 工程（`TestHost`/`TestHost.Device`/`Testing.Protocol`/`Testing.Xunit.V3`）按 `OpenHarmonyTargetFramework` 选择 TFM；`scripts/prepare-packs.sh` 对 `TFM=net12.0` 构建 net12 TestHost 并放入 `packs/Microsoft.OpenHarmony.Sdk/1.0.7/tools/testing/`（runtimeconfig `tfm=net12.0`、framework `12.0.0-dev`，真机 `--help` 可运行）；`prepare-packs.sh` 还同步了 1.0.6/1.0.7 的 RID graph，并补入 12.0.100 AspNetCore runtime-pack 元数据。
  - 新增离线 `scripts/selftest-12-workload.sh`（31/31 checks，覆盖 manifest/net12 layout/Sdk targets/TestHost/构建 plumbing）；`scripts/selftest-icu-assets.sh` 支持 `SDK_BAND=12.0.100`（11/12 各 7/7）；`scripts/lint-packs.sh`（111 文件/18 pack）通过；selftest workflow 增加 12.0 band 与 12.0 ICU step。
  - fork prerelease r3 `springmin/ohos-workload@ci-openharmony-workload-12-r3` 发布 `openharmony-workload-1.0.18.tar.gz`（54,860,282 B，SHA-256 `178495df7f208113a110441e98d943ff86364919a3c47ba5dc509f59039b07f6`）、`SHA256SUMS` 和 `ohos-aot-static-openssl-12.0.0-3.5.10-pic.tar.gz`（4,010,732 B，SHA-256 `c9cc0bcded3a06dab0570a4561b05dc51c370a1f333b17ebf417850c25d2dd83`）。旧 r2 tag 保留 1.0.17/1.0.6，r1 保留 1.0.16。
  - 最小 12 SDK 已安装 1.0.18（卸载 1.0.6，`dotnet workload list` 显示 `openharmony 1.0.18/12.0.100`）；`net12.0-openharmony` 控制台项目 restore/build 0 warning/0 error。

### 12.0 静态 OpenSSL 3.5.10 LTS + PIC 资产

- 从固定源码 `openssl-3.5.10.tar.gz`（SHA-256 `809c73022dfbda5dc7c6c6908cb838d59cbbace61c02f4e6b5cbf0b3c456ca03`）用 `scripts/build-ohos-openssl-static.sh` 重建 OHOS aarch64 `shared no-tests -fPIC`（定义 `OPENSSL_PIC`，不使用 `no-shared`），再以 12.0 runtime source 的 `scripts/build-ohos-aot-static-openssl.sh` 生成 direct archive；脚本 `OUT_CONFIG` 由 `net11.0-...` 修正为 `net12.0-openharmony-aotstatic-arm64`。
- 资产目录 `ohos-aot-static-openssl-12.0.0-3.5.10-pic`：direct archive SHA-256 `a9d2370bf9027d51b31f6cbbedd58833ec4a8f05a08eabf59ed0712a3d5ec37b`（无 `opensslshim.c.o`，395 个未定义 OpenSSL 符号全部由静态 libcrypto/libssl 解析），`libssl.a` `b9e7c2adaf228dfd7df6c965c87d095f5d3310f9bd1c6a9a77a2cb12b34d2538`，`libcrypto.a` `2ca8e0748005746485d2598d37a2fa93fe26d0ad6af8eaf1f145ff749bded3a6`；含 `OpenSSL-LICENSE.txt`、`build-info.txt`、`SHA256SUMS`。
- 独立 rooted crypto NativeAOT 探针（`SHA256.HashData` 通过 `[UnmanagedCallersOnly(EntryPoint = "crypto_probe_sha256")]` 导出）用最终资产发布成功：`libcrypto-aot-final.so` 6,097,248 B，SHA-256 `d8e89cc4053a6594633897e4f4b895b44d214b631f6bb0c84ec09110141f1877`，AArch64 ELF shared object，导出 `crypto_probe_sha256@@V1.0`，`.codesign` 存在，`NEEDED` 仅 `libc.so`，`llvm-nm -D -u` 无 OpenSSL 未解析符号。
- 保持 11.x/12.x 静态 OpenSSL 默认策略，不切换动态 app-local；11.0.1/3.5.10-PIC 资产仍保留。ICU 保持 API 11-22 -> 72.1、API 23+ -> 74.2，资产 manifest 由 `sync-icu-assets.sh` 校验。

### maui-ohos HostApp 根化 NativeAOT 与 HAP 打包 gate

- fork 分支 `springmin/maui-ohos@ci/hostapp-12-aot-probe` 远端 commit `239b766cbe524791423e142dace828d5e62df277`（本地 `e89fb2ecdccba24f945c54e4eaaf0db0480c9388`）在探针改动上新增：
  - `MauiProgram.CreateMauiApp` 在 `OPENHARMONY` 下调用 `appBuilder.UseOpenHarmony()`；
  - `Controls.TestCases.HostApp.csproj` 为 `-openharmony` AOT publish 定义 `OPENHARMONY_AOT`；
  - `OpenHarmonyAotEntry.cs` 导出 `[UnmanagedCallersOnly(EntryPoint = "openharmony_app_main")]`，构建 `MauiApp` 并调用 `OpenHarmonyMauiAppHost.Run`（与 JIT 路由相同）。
- 根化 NativeAOT publish（`-f net12.0-openharmony -r openharmony-arm64`，`OpenHarmonyStaticOpenSsl=true`，12.0 静态资产）：产出 `libControls.TestCases.HostApp.so` 34 MB（AArch64 ELF shared object，导出 `openharmony_app_main@@V1.0`，`NEEDED` 仅 `libc.so`，`.codesign` 存在），ILC 告警仅 1 条 `IL2037`，`IL2026`/`IL3050`/`IL3051` 为 0；证明根化 AOT 不再是最小共享库表面。
- HAP 打包（`OpenHarmonyHapPackage=true -p:OpenHarmonyRuntimeMode=aot -p:OpenHarmonyUIPage=pages/Index -p:OpenHarmonySdkRoot=$OHOS_SDK_ROOT -p:OpenHarmonyHapSigning=false -p:OpenHarmonyBundleName=mauidemo.dotnet.springmin.com`）：
  - 使用 12.0 静态资产 + workload 1.0.18/Sdk 1.0.7 的最终 unsigned HAP 为 `Controls.TestCases.HostApp-unsigned.hap`（83,790,724 B，SHA-256 `692862d4c2cab611e6a7f61f18f21f85588b77373c209a56ffc33483e7d55e9f`）；`HAP stage validation OK (27 libs files, mode=aot, payloadInLibs=True, icu=True)`，无 CoreCLR/hostfxr；`libs/arm64-v8a/` 含 35,019,120 B 应用 `.so`、host、`libc++_shared.so`、ICU 72.1 两个库、`runtime-mode.txt=aot`、`.dotnet-payload.json`；`dotnet.zip` 20 entries 且排除 app `.so`；`ets/modules.abc` 为 647,256 B UI shell（`loadContent`/`XComponent`），`main_pages.json` 为 `pages/Index`，`app.json` 指向 `Controls.TestCases.HostApp.dll`。此 HAP 为 API 20 band（`min/target=60000020`）且未安装；`mauidemo.dotnet.springmin.com` 只是为匹配预编译 ArkTS shell 的探针 bundle 名。用 SDK debug profile（UDID 绑定）本地签名后的副本经 `hap-sign-tool verify-app` 校验成功（84,380,431 B，SHA-256 `c0aaabecf61f51edc2ab8f6efcadbd1ac761903b13a7f250febb89898db8da33`），未安装到设备。
  - 先前用 1.0.17/Sdk 1.0.6 + 11.0.1 静态资产的 HAP 也已验证同一打包阶段（80 MB，SHA-256 `90903432...`）。

### sdk-ohos 完整 restore 验证

- 首次 `dotnet restore sdk.slnx`（minimal 12 SDK + 已安装 workload 1.0.18；`-p:TargetOS=openharmony -p:TargetArchitecture=arm64 -p:TargetRid=openharmony-arm64 -p:NativeAotSupported=true -p:RestoreAdditionalProjectSources=/tmp/opencode/sdk12-feed`）失败：net10.0 工具项目（`Microsoft.DotNet.ApiCompat.Tool`/`ApiDiff.Tool`/`GenAPI.Tool`）报 `NETSDK1084: There is no application host available for the specified RuntimeIdentifier 'openharmony-arm64'`。原因是 minimal SDK 的 `KnownAppHostPack` net10.0 条目未含 OpenHarmony RID（net12/net11 已含），这些工具在 OHOS host 上请求 apphost。
- 结果：**通过**（rc=0，196/196 工程，0 error/0 warning，35s）。最终在设备端 HarmonyOS/API 26 host 上用 minimal 12 SDK + workload 1.0.18/Sdk pack 1.0.7 执行，属性为 `-p:TargetOS=openharmony -p:TargetArchitecture=arm64 -p:TargetRid=openharmony-arm64 -p:NativeAotSupported=true -p:UseAppHost=false -p:MicrosoftNETCoreAppRuntimePackageVersion=12.0.0-dev -p:MicrosoftNETCoreAppHostPackageVersion=12.0.0-dev -p:MicrosoftAspNetCoreAppRuntimePackageVersion=12.0.0-dev -p:RestoreUseStaticGraphEvaluation=false -p:RestoreDisableParallel=false -p:NuGetAudit=false`，`--source` 使用本地 folder feed（公开/Azure feeds 包经 curl 预取，另含由 minimal SDK 已安装 packs 派生的 ref/runtime/template probe 包及 Windows runtime pack/`aspnetcoretools` restore-only stubs）；`dotnet-aot` 的 `project.assets.json` 解析到 `runtime.openharmony-arm64.Microsoft.DotNet.ILCompiler` 与 NativeAOT runtime pack `12.0.0-dev`。不加 `12.0.0-dev` 版本覆盖时仓库默认图要求 `12.0.0-alpha.1.26564.101` runtime/host/ILCompiler 包，而 minimal SDK 已装 runtime/host packs 为 `12.0.0-dev`，因此用上述属性对齐；`-p:UseAppHost=false` 仅为 minimal SDK net10 apphost 条目的 restore-only 环境绕过，不作为产品修复。
- 说明：stock bootstrap SDK 仍需 harness 更新 `Known*` 才能 restore `dotnet-aot`（此前单项目探针 `NETSDK1203`）；fork minimal SDK 已验证有 OpenHarmony Known* 列表。`sdk-ohos` 完整构建仍以 linux-x64 CI 为主机，OHOS-host restore 的 net10 apphost 限制作为环境注意事项记录（未改上游/产品代码）。

### Arcade unsupported gate 删除与 vendored props 同步（用户确认后）

- 按用户明确确认，在 `arcade` fork 分支 `fix/nativeaot-openharmony-cross`（本地 `166574d9a`，远端 `d840f77b60d2f5bbdfa32e5d631d4714f3e51149`）删除 `eng/common/native/NativeAotSupported.props` 的 OpenHarmony denylist 条目：移除 `'$(TargetOS)' != 'openharmony'`、`'$(TargetsOpenHarmony)' != 'true'` 与 `TargetRid`/`PortableTargetRid`/`RuntimeIdentifier` 的 `openharmony` 前缀检查，注释恢复为 "Reject unsupported OS via RID prefix match"。未新开上游 PR（仍仅 fork 分支改动）。
- 同步更新 vendored props（SHA-256 `52b3c1289e99533b0c55786566b70302bd0018570ab1133e28a15fb4cc852b40`，与 Arcade 新文件逐字节一致）：
  - `runtime-ohos` `feature/openharmony`（本地 `c0a6b872ec7` / 远端 `911947c9bf6d5a9e3c3e75951faae88dbe1bdba6`）及 `fix/nativeaot-gate-p0`（本地 `d6b73cb51a9` / 远端 `b77b7ab4400d03afaadbc1a26506b10f71c74ff8`）；
  - `sdk-ohos` `feature/openharmony`（本地 `9c679f3271` / 远端 `32b6e106059b29034a7f8c127726746ee1d6804e`）；
  - `aspnetcore-ohos` `feature/openharmony`（本地 `13e0de6991` / 远端 `a74e6b0b3448c470cf0acf78ccd2dd767a2682bd`）；
  - `maui-ohos` `feature/openharmony`（本地 `2a3417fb3c` / 远端 `a5c91053950c746bfe419608c76bc66142f50b88`）及 `ci/hostapp-12-aot-probe`（本地 `9d44661382` / 远端 `00bc0c0a213da60027c39cb689272644ce2432ef`；保留 maui 本地 `browser`/`wasm` 合法差异，SHA-256 `d845e1698d89ec9577a954a982ae7d329a7b5bc6d90c1894a7cbc61557ad449d`）。
- 复核：active feature branches 无 OpenHarmony `NativeAotSupported=false` 覆盖或 `-p:NativeAotSupported=false` 构建参数（先前 sdk/aspnetcore/maui 提交已完成删除；runtime `eng/Subsets.props` 的 `UseNativeAotForComponents` 排除已在 `fix/nativeaot-gate-p0` 分支修复，`feature/openharmony` 分支本身未包含该源码修复）。使用 minimal 12.0 SDK MSBuild 对 5 份 props 做属性矩阵求值：`TargetOS=openharmony`、`TargetsOpenHarmony=true`、`TargetRid=openharmony-arm64`、`PortableTargetRid=openharmony-arm64`、`RuntimeIdentifier=openharmony-arm64` 均得到 `NativeAotSupported=true`（`TargetOS=linux` 仍 true；`TargetOS=haiku` 与 `TargetArchitecture=s390x` 仍为空）；maui 仍拒绝 `browser`/`wasm`，其余四份允许。`sdk-ohos` `sdk.slnx` restore 在不传 `-p:NativeAotSupported=true` 时再次通过（rc=0，0 error/0 warning，26s；`dotnet-aot` 仍解析 `Microsoft.DotNet.ILCompiler` / `runtime.openharmony-arm64.Microsoft.DotNet.ILCompiler 12.0.0-dev`）。release/service 分支与上游 `dotnet/arcade` 未改动；不涉及上游 PR/重定基/合并。

### 用户确认后的本地缺口补齐（2026-12-19 晚；physical API 20 HAP 矩阵按指示暂缓）

- **runtime fork 集成分支**：`feature/openharmony`（本地 `de2c8fe74a2` / 远端 `411a51bb8e6a4e94554ee789582cd0ee7fec8e66`）已合入 `fix/nativeaot-gate-p0` 的全部源码/workflow 修复并保留 feature 分支的 `scripts/build-ohos-aot-static-openssl.sh` net12 `OUT_CONFIG` 与文档；`eng/Subsets.props:47-48` 现比较 `BuildArchitecture`/`TargetArchitecture` 并移除 `TargetsOpenHarmony` 排除。gate probe/arm64-host probe workflow 去掉显式 `/p:NativeAotSupported=true`，改为校验 vendored props 默认 true；arm64 host probe `50448869569` 通过；标准 `--bootstrap` 变体在仅 `extra_props=/p:ApiCompatValidateAssemblies=false`、无 `NativeAotSupported` override 下全部通过：`components` `50451245413`、`allpacks`+clean consumer E2E `50451250260`（产出 feed artifact `ohos-nativeaot-runtime-feed-allpacks`）、`tools.cdac` `50451252507`、`clr.toolstests` `50451254728`、`standard` `50451239860`。
- **vendored props 服务/副本同步**：`runtime-ohos release/ohos-11.0.1`（本地 `9773b882e80` / 远端 `538b5b6044709c5c9614c5dcff3f93645efb20b6`）、`sdk-ohos release/ohos-11.0.101-r8`（本地 `4e91beb7f3` / 远端 `d8a8d715eee05b34487a998efa80ed6411b371ac`，同时删除 `Directory.Build.props` 本地 `NativeAotSupported=false` 覆盖）、`dotnet-buildtools-prereqs-docker fix/openharmony-notice-mirror`（本地 `c3f78c2d` / 远端 `47a5e076634b6d2609549ef927f7417451cde961`）均同步 Arcade 新 props；sdk feature `AGENTS.md` 与 `documentation/ohos-install/NATIVE-AOT.md` 更新为 `dotnet-aot` 布局限制说明（`_DotnetAotTargetOSSupported`），不再声称 NativeAOT 被禁用。上游 main/历史 PR 快照及 `release/ohos-11.0.2`/`release/ohos-11.0.102`/`release/ohos-rtm` 等冻结服务分支按计划风险说明保持不改。
- **workload fresh-checkout selftest 修复**：`packs/Microsoft.NETCore.App.Runtime.openharmony-arm64/12.0.0-dev` 的小型元数据已随仓库跟踪（二进制仍忽略，`.gitignore` 调整），本地 `de7b549` / 远端 `63f257b4c2b5`；CI `ohos-workload-selftest` run `50448941822` 通过（此前因 fresh checkout 缺少该目录失败）。
- **MAUI 正式迁移本地补齐**：`maui-ohos` `feature/openharmony`（本地 `9b95212c28` / 远端 `7662679defb3af3590092e412b215ec6067de462`）与 `ci/hostapp-12-aot-probe`（本地 `5d7072e14b` / 远端 `5117078ae9ae1934eed272e0e3b0758697872d43`，tree `b5fded242216b126aa3d8cea11187fb71330ca0c`）：
  - cherry-pick HostApp 兼容改动（Maps Standard fallback、TabbedPage mapper、BlazorWebViewHandler OpenHarmony partial、PlatformImage、去掉 56 个 obsolete XamlCompilation、`UseOpenHarmony()`/`OPENHARMONY_AOT`/`OpenHarmonyAotEntry`）。
  - 完成 net12 memory-safety：`Directory.Build.targets` 对 .NET 12 SDK 直接使用原生 `MemorySafetyRulesVersion=2`（仅 <12 SDK 映射旧 feature flag）；Core OpenHarmony 目录 115 个 `LibraryImport` partial 声明标记 `safe`；新增 `OpenHarmonyInterop` 安全包装 `Marshal.PtrToStringUTF8/Ansi`、`Marshal.Copy`；`OpenHarmonyCoreSlice.props` 纳入新文件；修正 BlazorWebView CS0649 告警。
  - 补齐 Resizetizer restore：通过本地预取 feed 安装 `SkiaSharp 4.150.1`/`HarfBuzzSharp 14.2.1.1`/`Svg 5.2.3`/`System.Drawing.Common 9.0.0`/`Microsoft.Bcl.AsyncInterfaces 11.0.1`/`Microsoft.Build.TaskAuthoring.Analyzer 18.13.0-1.26522.101` 等；`Resizetizer.csproj` restore/build 0 warning/0 error（`Microsoft.Maui.Resizetizer.dll`）。
  - HostApp 构建（仅 OpenHarmony 平台选择 + `-p:_UseNativeAot=true`，无 `Features=`/`MemorySafetyRulesVersion=1`/`TreatWarningsAsErrors=false`）：`Build succeeded` 0 warnings/0 errors（2m11s）。rooted NativeAOT/HAP publish（仅增加 static OpenSSL 与 HAP 选项，无 `NativeAotSupported=true` override）成功：`libControls.TestCases.HostApp.so` 34,892,144 B，导出 `openharmony_app_main`，NEEDED 仅 `libc.so`；HAP stage validation OK（28 libs files, mode=aot, payloadInLibs=True, icu=True），HAP 155 MB（含 `NativeDebugSymbols` 默认生成的 `.so.dbg`，SHA-256 `b5ad3c8946b5f7f7c76fd062f09253f0f35e34dbcf84eaa4768500f8bb6a4296`）；IL 仅 1 条 `IL2037`，0 error。
- **aspnetcore 下游**：`feature/openharmony`（本地 `a2f6456996` / 远端 `451d48bda154f976aa3c2e43b3f9a0cf1035e2f7`）将 bundled tools 的 RID 列表收紧为 `openharmony-arm64`（x64 framework RID/版本元数据保留但暂无 toolchain pack）；下游 probe workflow（`ci/downstream-e2e`，更新 commit `3ba7eed7...`）去掉显式 `NativeAotSupported` 并补 OpenHarmony 目标属性；run `50454335904`（feed run `50451250260`，仅 aspnetcore job）**成功**：steps 9/12/13/14 分别完成 shared framework build、bundled tools AOT props、bundled tools NativeAOT publish（无显式 gate；含 static OpenSSL direct archive fallback）与 NativeAOT test app property eval，全部成功。
- 仍按用户指示暂缓：物理 API 20 设备的 HAP/ArkUI/Ability 矩阵；未新开上游 PR/未重定基/未合并上游 PR/未创建 `-ohos` tag。

### 容器 API 20/23/26 验证（采纳 sibling session）

- 详见 `2026-12-19-ohos-dockerharmony-api-matrix.md` 与 `qemu-alpine-podman/matrix/RESULTS.md`：QEMU TCG + Podman `ghcr.io/hqzing/dockerharmony:{6.0,6.1,7.0}`（arm64）验证 API 20/23/26 userland、native ICU loader direct/preload、CLI full globalization（72.1 cultures=819 / 74.2 cultures=860）、API 23 MSBuild band 边界；补上 `sdk-ohos` 12.0 workload ICU 资产与 loader 证据的一部分，并同步到 `2026-12-17-ohos-target-icu-e2e.md` 与 ledger。物理 API 20 设备仍无法由容器替代（API 20-target HAP 在 API 26 设备被拒 `code:9568297`）。

### 结论与剩余项

- 12.0 workload（含 net12 受管 packs、net12 TestHost、修复后的 NativeAOT label、12.0 静态 OpenSSL 资产）与根化 HostApp AOT/HAP gate 已收口；`sdk-ohos` restore 验证结论见上；API 20/23/26 容器验证已采纳。
- 用户确认后已完成 Arcade denylist 删除、fork feature/fix 分支 vendored props 同步与本地缺口补齐（runtime 集成分支 + post-gate 标准 bootstrap 多变体 CI、MAUI net12 memory-safety/Resizetizer 与无 probe flags HostApp AOT/HAP 本地构建、aspnetcore post-gate downstream run、workload fresh-checkout selftest CI 修复、命名服务分支/副本同步）；按用户指示仅暂缓物理 API 20 HAP/ArkUI/Ability 矩阵，其余仍保留为后续项：真实 Maps/BlazorWebView/PlatformImage 产品实现、非共享 shell/可安装 HAP 真机运行、`dotnet-aot` 布局平台限制及上游 PR/收口。未新开上游 PR、未重定基/合并上游 PR、未创建 `-ohos` tag。


---

## 4.6 真正删除收口、标准产物链路、分支策略与最终证据（2026-12-19 晚）

### 上游清单就绪度

- `dotnet/runtime#139493`（ICU loader）已 **MERGED**（`926e92a13d`）；`#139498`（ILCompiler native sources for non-mobile ELF hosts）已 **MERGED**（`8208034bef8b`）；`#139497` 当时仍 OPEN/REVIEW_REQUIRED，后于 `2026-12-20T07:30:06Z` 关闭并下游化。jkotas 2026-12-19 最新 review 指出：CoreCLR shim 使用 `FEATURE_DISTRO_AGNOSTIC_SSL=0` 时 NativeAOT shim 也应使用 0，且 `FEATURE_DISTRO_AGNOSTIC_SSL_STATIC` 应留在 fork。已按此 redesign 并推送 fork：PR 分支远端更新为 `8f2db71594bcf578c9cb27de33690916ac9d4a42`（树等同本地 `c47a26c39bb`），`feature/openharmony` 同步推送：
  - upstream-ready PR 本地分支 `pr/ohos-aot-static-crypto-archive@c47a26c39bb70a9c32013ed026b49908c432dd59`（保留原提交 `eee6ea716e7`；远端 `8f2db71594bc`）净 diff +8/-2：`StaticOpenSslLinking=true` 且 `_originalTargetOS == openharmony` 时链接 `$(IlcFrameworkNativePath)libSystem.Security.Cryptography.Native.OpenSsl.a` 并跳过 `build-local.sh`；其他 Unix 保持原行为；不含 `StaticOpenSslCryptoArchive` 或 `FEATURE_DISTRO_AGNOSTIC_SSL_STATIC`。
  - fork `feature/openharmony@ba87efd5e8f4ad518bafe7d85b84575bec2ebb7f`：OpenHarmony 共享/静态 crypto 共享 `objlib` 并默认 `FEATURE_DISTRO_AGNOSTIC_SSL=0` + `FEATURE_DISTRO_AGNOSTIC_SSL_STATIC=0`（无 `objlib_static` dlopen shim 归档）；`FEATURE_DISTRO_AGNOSTIC_SSL_STATIC` 仍是 fork-only 显式 legacy 开关；移除 `-aotstaticopenssl`/`OPENHARMONY_AOT_STATIC_OPENSSL`；`-linkstaticopenssl` 保留为同模式兼容开关；`StaticOpenSslCryptoArchive` 留在 fork 仅作 matched-archive override；`scripts/build-ohos-aot-static-openssl.sh` 改用 normal direct 配置；gate-probe workflow 的 consumer E2E 改为 `StaticOpenSslLinking=true` + 固定 3.5.10 静态库，并校验 NativeAOT pack `.a` 无 `opensslshim.c.o`。
  - 本地验证：`scripts/test-ohos-aot-upstream-candidates.sh --candidate 1` 在 fork 15/15、PR worktree 11/11（fork `--candidate all` 17/17；PR 旧基线因 #139498 未入其基线的 C2 2 项预期失败）；OpenHarmony native 重建（OpenSSL 3.5.10 PIC）direct archive `a9d2370bf9027d51b31f6cbbedd58833ec4a8f05a08eabf59ed0712a3d5ec37b`（1,071,596 B，与 redesign 前 staged direct archive 字节一致；无 shim member，569 未解析 OpenSSL 符号），同 objdir 共享 `.so` 5,105,472 B `NEEDED` 仅 `libc.so` 且含 `OpenSSL 3.5.10`，CMakeCache 两个 `FEATURE_DISTRO_AGNOSTIC_SSL*` 均 0、无 `objlib_static`、无 `OPENHARMONY_AOT_STATIC_OPENSSL`。
  - 影响/待办：旧 feed/workload 1.0.19/r4 仍是旧 shim 产物证据不变；未来从新分支重建 runtime feed 后，NativeAOT pack `.a` 将为 direct，workload/SDK 默认 AOT 路径需提供匹配静态 OpenSSL 库并更新旧的 dlopen-shim 校验（`verify_nativeaot_shim` / `verify_aot_crypto_shim`），下游尚未重建/发布。
- RID graph 上游化 `dotnet/runtime#139424`、`dotnet/sdk#57618` 仍 OPEN；在合入前保留 canonical `PortableRuntimeIdentifierGraph.json` 及 sdk/workload 字节镜像与 `sync-ridgraph.sh`。
- `dotnet/arcade#17907` 已 CLOSED（不再扩展 denylist）；最终删除目标只剩 `#17723` 的 OpenHarmony 拒绝条件。fork 上准备的分支 `springmin/arcade@fix/nativeaot-openharmony-removal-upstream` 原为 `d2322583044d`（基于 `4ce75c140abb`，仅删除 `eng/common/native/NativeAotSupported.props` 的 OpenHarmony denylist 条目），**后续于 2026-12-20 合并最新 main `5d88130fdd1a` 刷新为 `42f4020043f5` 并提交上游 PR `dotnet/arcade#17948`**（1 file / one-line diff）；活跃 fork 分支 `fix/nativeaot-openharmony-cross` 同步 main 为 `53d0803cc300`，同样保留单行删除并与所有 vendored props 一致。
- `dotnet/dotnet-buildtools-prereqs-docker#1863` 仍被 `openssl-3.5.10.tar.gz` 上游资源 404 阻塞；fork 构建改为从固定源码 tarball（SHA-256 `809c7302...`）在 CI 中构建静态 3.5.10，不再依赖容器内 3.6.5。

### 活跃/未来/服务分支策略与冻结例外

- **规范活跃分支**（均已移除 OpenHarmony 专用 `NativeAotSupported=false` 并同步 vendored Arcade props）：`runtime-ohos@feature/openharmony`、`sdk-ohos@feature/openharmony`、`aspnetcore-ohos@feature/openharmony`、`maui-ohos@feature/openharmony`、`ohos-workload@feature/openharmony-12`。fork-only 支撑分支 `ci/downstream-e2e`、`ci/evidence-proxy`（runtime）与 `ci/hostapp-12-aot-probe`（maui）、`fix/nativeaot-gate-p0`（runtime）、`fix/nativeaot-openharmony-cross`（arcade）不属于发布线。
- **未来分支规则**：任何从上述活跃分支切出的新版本/功能/服务分支必须继承“无 `NativeAotSupported=false`/无 `-p:NativeAotSupported=false`/无 OpenHarmony unsupported 条目”的标准；四个主仓均已加入 `ohos-nativeaot-gate-guard.yml` 与 `check-nativeaot-gate-removal.sh`，在 push/PR 时 fail-closed 检查源码与构建脚本中的回退 gate。已记录绿跑：runtime `50459741833`、sdk `50459748639`、aspnetcore `50459740869`、maui feature `50459827226`、maui probe `50459743098`。
- **冻结的历史/服务分支例外**（不重写历史、不追溯修改）：runtime `release/ohos-11.0.2`、sdk `release/ohos-11.0.102`、aspnetcore `release/ohos-11.0.2`、maui `release/ohos-rtm` 及旧 main/PR 快照保持原样；其中 11.0.2 服务线仍等官方 11.0.2 runtime/aspnetcore packs（预计 2027-01-12）后再按新标准重跑/合入，当前不作为 gate 删除验证对象。11.0.1/r8 与 docker prereqs 的副本已同步 Arcade props（见 §4.5）。
- **发布命名**：统一使用 `v<version>-openharmony`；不创建新的 `-ohos` tag；`ohos` 仅保留在 toolchain/release 兼容名、历史 release 资产与 workflow 文件名中。所有 fork 证据镜像使用 `ci-*` prerelease tag（如 `ci-openharmony-workload-12-r4`、`ci-evidence-3510`）。
- **上游流程约束**：未新开上游 PR、未重定基或合并上游 PR，也未改动上游 `dotnet/*` 分支/tag；上游动作仅在用户明确确认后从对应 fork 分支推进。

### Runtime 标准 feed 与 OpenSSL 3.5.10 证据

- runtime `feature/openharmony` 的标准 `--bootstrap` 探针改为固定构建 OpenSSL 3.5.10 LTS（`scripts/build-ohos-openssl-static.sh`），不再沿用 prereqs 容器的 3.6.5；`allpacks` run `50458083777` **SUCCESS**：标准 feed artifact `ohos-nativeaot-runtime-feed-allpacks`（id `17298627485`，215,901,604 B；probe artifact `17298508467`/`17297889717`）。
- runtime workflow（commit `6aaa458322c5357c0986a9f94ed5143eb61b803d`）在包校验中新增断言：runtime pack 的共享 crypto shim 必须含 `OpenSSL 3.5.10` LTS 标记；该断言用于后续重跑与 gate probe。
- 为绕过本机访问 GitHub release 极慢，创建 fork-only `ci/evidence-proxy` workflow（通过 workflow id `459252367` 在 `ci/evidence-proxy` 分支上的 API 代理脚本），run `50461292589` 成功把 feed 镜像到 fork prerelease `springmin/runtime-ohos@ci-evidence-3510`：`runtime-feed-allpacks.tar.gz`（215,582,139 B，SHA-256 `16b7b2e66e236a515e28c2d6d593ffea9372bdeb9e8fe7b754a5bc043634d7ba`）+ `.sha256`。本地下载解包得到 11 项清单（`.SHA256SUMS`，含 runtime pack/Ref/Host/Crossgen2/ILCompiler/NativeAOT pack 与 `dotnet-runtime-12.0.0-dev-openharmony-arm64.tar.gz`），runtime pack 的 shim 已校验为 3.5.10。

### sdk-ohos 标准 net12+ 产品流水线

- 新增 `eng/ohos-install/build/build-ohos-standard.sh`：只消费标准 runtime feed（校验必需 nupkgs + runtime tarball）→ aspnetcore `build-openharmony.sh` 从 aspnetcore 仓库根目录执行（修复 Arcade `RepoRoot` 相关 cwd 问题）→ 调用 `pack-sdk.sh`（`OPENSSL_VERSION=3.5.10`）。脚本把 runtime tarball 复制进 feed、注入 canonical OpenHarmony RID graph 到 aspnetcore pinned SDK，并调用 `materialize-host-resolver-packs.py`。
- `materialize-host-resolver-packs.py` 从固定官方 Windows runtime packs（`12.0.0-alpha.1.26618.118`，带 SHA-256 校验）提取真实 hostfxr 载荷并仅重写包版本为目标 runtime 版本，避免 stub/手工伪造 Windows packs。official source packs 已镜像到 fork prerelease `springmin/sdk-ohos@ci-winruntime-packs-12-alpha-26618`（3 个 nupkg 的 SHA-256 与脚本内 BASES 一致 + `SHA256SUMS`）；标准 workflow 先从该 release 下载并校验再传 `--host-resolver-source-dir`，避免 runner 直连 Azure DevOps flat feed 过慢。标准 workflow 同时下载固定 prebuilt `selfsign-linux-x64`（r8 release，SHA-256 `3bd856771485b192f3ed59f0323ad9e78e3685080b0c463fdcbccc62f4b71f19`）到 `work/selfsign`，避免 `ensure_selfsign` 在 SDK 构建步骤内重新 NativeAOT publish。
- `build-ohos-all.sh` 增加硬 guard：`.NET >= 12` 不再允许历史手工 ILCompiler/crossgen2/runtime pack 重组路径；未来版本线必须走标准脚本。
- `.github/workflows/ohos-standard-full-build.yml`（workflow id `460134442`）校验 runtime feed 与最终 SDK tarball 中的 shim 为 OpenSSL 3.5.10；默认 workload pin 更新为 1.0.19/r4。新增 `ohos-clean-machine-nativeaot.yml` + `eng/ohos-install/tests/clean-machine-nativeaot.sh`，在隔离 HOME/NuGet 空缓存下做 fresh/clean/no-op/changed-source/static-OpenSSL/switch-shim 矩阵并校验已安装 runtime pack shim 为 3.5.10。
- 标准产品流水线运行 `50477051146` **SUCCESS**（sdk-ohos job `155750691894`）：Stage 2 aspnetcore shared framework 0 warning/0 error（10:38:38–10:40:44，约 2m）；Stage 3 materialize Windows host resolver packs 完成后立即启动资产 HTTP server（`materialize-host-resolver-packs.py` 输出包名大小写已修正为 `Microsoft.NETCore.App.Runtime.win-*.12.0.0-dev.nupkg`，并在 EXIT trap 清理 server 进程）；Stage 4 SDK redist build 10:40:52–10:45:43 成功；ICU 双 band 校验、sign 31 ELF、selfsign-linux-x64 归档全部通过；最终 SDK tarball `dotnet-sdk-12.0.100-openharmony-arm64.tar.gz`（~188 MiB 压缩，SHA-256 `4e2bec921e32e5970f845685bb3ab699e1a1057b984dbda844835d8f7f3d78e6`），tar 4858 entries，SDK shared crypto shim 5,105,656 B 含 `OpenSSL 3.5.10`（无全局锁）。证据 artifact `ohos-standard-full-build`（id `17305418756`，195,554,863 B，zip digest `04f4851b8730cc72f938e01c1fcaf069f65e22be4f9e6adbf18a7b30856a3537`）经 `ci/evidence-proxy` run `50478090657` 镜像到 `springmin/runtime-ohos@ci-standard-sdk-12-3510/standard-sdk-12-3510.tar.gz`（195,385,609 B，SHA-256 `f7825ba8a8e141474d8e0fd0d0bb81816db392be2e447c6674b0a86335717796`）。
- **最终新标准 SDK clean-machine 矩阵 PASS**（work root `/tmp/opencode/clean-nativeaot-sdk-final`，summary `/tmp/opencode/clean-nativeaot-sdk-final/run/logs/summary.txt`）：输入为本次标准产品构建产出的 `dotnet-sdk-12.0.100-openharmony-arm64.tar.gz`（196,418,393 B，SHA-256 `4e2bec921e32e5970f845685bb3ab699e1a1057b984dbda844835d8f7f3d78e6`）、workload 1.0.19（SHA-256 `82f6dd5e...`）、标准 runtime feed（run `50458083777` 的 11 项 `.SHA256SUMS` 全部校验）与 12.0.0-3.5.10-pic 静态资产。隔离 HOME/NuGet 空缓存下：安装 SDK 12.0.100 + workload（`openharmony-arm64`）；已安装 runtime pack crypto shim 验证含 `OpenSSL 3.5.10 LTS`；offline fresh、dotnet clean 重建与增量 no-op 的 `libcleanprobe.so` 均为 `fd0aae4d...`（1,395,040 B，ELF machine 183，`NEEDED` 仅 `libc.so`）；changed-source 发布变为 `a42447da...`；静态 OpenSSL 3.5.10 模式为 `a9a5c38d...`（6,265,184 B，`NEEDED` 仅 `libc.so`，含 `OpenSSL 3.5.10 statically linked` marker）；切回默认 shim 强制 relink 回 `a42447da...`。旧 minimal SDK + workload 1.0.19 + 同一 feed/静态资产的前置运行亦 PASS（summary `/tmp/opencode/clean-nativeaot-3510b/run/logs/summary.txt`，fresh/clean/noop `fdef7df1...`，static `71f51292...`）。

### 本地彻底清理与验证结论（2026-12-19 晚，移除 PR 前）

> 结论：本地静态清理、downstream 新 direct archive 适配与端到端验证已完成；`dotnet/runtime#139424` / `dotnet/sdk#57618` 经核对为非阻塞项（仅 R2R/Crossgen2 目标 OS 列表/测试对齐，OpenHarmony 识别已由已合入的 `#137328` / `sdk#56732` 提供，且不触及 `NativeAotSupported.props`）。Arcade 移除 PR 当时不立即提：等待 `#139497` 维护者反馈/合入；2026-12-19 下游化规划更新后该阻塞解除（`#139497` 已关闭/留在下游，见文末），并于 2026-12-20 经用户确认后提交为 `dotnet/arcade#17948`。

- **静态清理审计（active branches）**：
  - `runtime-ohos@feature/openharmony`、`sdk-ohos@feature/openharmony`、`aspnetcore-ohos@feature/openharmony`、`maui-ohos@feature/openharmony`（props 经 `git show` 核对；当前本地 probe 工作区为 `ci/hostapp-12-aot-probe`，其 props 同样通过）均无 OpenHarmony 专用 `NativeAotSupported=false` 覆盖或 `-p:NativeAotSupported=false` 构建参数；四个 gate-guard 脚本全部 PASS。源码搜索仅命中 guard 脚本自身模式与历史文档说明。
  - props 实测矩阵：对 runtime/sdk/aspnetcore/maui 四份 `NativeAotSupported.props` 以 `TargetOS=openharmony`、`TargetsOpenHarmony=true`、`TargetRid=openharmony-arm64`、`PortableTargetRid=openharmony.26-arm64`、`RuntimeIdentifier=openharmony-arm64` 五类输入求值，20/20 均为 `NativeAotSupported=true`（无显式 override）。
- **workload 清理（`ohos-workload@feature/openharmony-12`）**：
  - `packs/Microsoft.OpenHarmony.Sdk/1.0.7/targets/OpenHarmony.Hap.targets` 不再把 `OpenHarmonyStaticOpenSslDir` 下的 staged archive 默认映射到 `StaticOpenSslCryptoArchive`；12+ 静态 AOT 默认使用 runtime-pack direct archive，仅显式 `OpenHarmonyStaticCryptoArchive`/`StaticOpenSslCryptoArchive` 才作为 override。缺少 staged archive 但显式指定 Dir 不再报错；缺少显式 override 文件才失败；文档同步。
  - 回归：`selftest-nativeaot-wiring.sh` **45/45 PASS**；`selftest-hap-targets.sh` **138 checks / 0 failed / 1 skipped**；`selftest-12-workload.sh` **31/31 PASS**；`lint-packs.sh` **111 file(s) / 18 pack(s) PASS**；`pack-local-workload.sh`（`SDK_BAND=12.0.100`）重打 Sdk 1.0.7 pack 成功。
- **sdk 清理（`sdk-ohos@feature/openharmony`）**：
  - `fetch-nativeaot-packs.sh` 与 `build-ohos-all.sh` 的 archive 校验改为接受两种合法形态：12+ direct archive（0 个 `local_(EVP|SSL|X509)` 且 ≥1 个未解析 OpenSSL 符号，实测 569）或旧 11.x dlopen shim（≥5 个 `local_*`，实测 5/5）；损坏/混杂归档拒绝（实测坏归档 rc=1）。文档 `documentation/ohos-install/NATIVE-AOT.md` 已更新。
  - `clean-machine-nativeaot.sh` 改为 12+ direct-archive + static OpenSSL 3.5.10 矩阵：校验恢复的 NativeAOT runtime pack `.a` 无 `opensslshim.c.o`、每次 publish 产物含 `OpenSSL 3.5.10` 且 `NEEDED` 仅 `libc.so`；覆盖 fresh/clean/no-op/changed-source 与可选 matched-archive override。
  - 回归：`test-fetch-aot-packs-resolution.sh` **29/29 PASS**、`test-clean-machine-plan.sh` PASS、`test-ilc-arch-check.sh` PASS、gate-guard PASS、`test-packsplit-equivalence.sh` 6/6 PASS（补齐 signed ICU fixture `.codesign` 标记后）。
- **本地模拟新 direct-archive feed + workload clean-machine 矩阵 PASS**：
  - 基于 run `50458083777` 的 11 项 runtime feed artifact 本地重打包 `/tmp/opencode/new-runtime-feed-redesign`：NativeAOT pack 内 `.a` 替换为 redesign direct archive（SHA-256 `a9d2370bf9027d51b31f6cbbedd58833ec4a8f05a08eabf59ed0712a3d5ec37b`，1,071,596 B，无 `opensslshim.c.o`，569 未解析 OpenSSL 符号）；`Microsoft.DotNet.ILCompiler` pack `build/Microsoft.NETCore.Native.Unix.targets` 替换为 `feature/openharmony@ba87efd5e8f` 版本；SHA256SUMS 11 项。
  - 用更新后的 workload 源码重打 Sdk 1.0.7 pack 并组装临时 workload bundle `/tmp/opencode/openharmony-workload-1.0.19-redesign.tar.gz`（SHA-256 `8bc7a23b63487ae11db649dbbbf0837253f15e111aa00352d31afe2e20ce9a2f`）。
  - 以标准 SDK tarball（SHA-256 `4e2bec921e32e5970f845685bb3ab699e1a1057b984dbda844835d8f7f3d78e6`）在隔离空缓存运行更新后的 `clean-machine-nativeaot.sh`（work root `/tmp/opencode/clean-nativeaot-redesign`，summary `.../run/logs/summary.txt`）**PASS**：安装 SDK + workload 后验证 shared crypto shim 为 OpenSSL 3.5.10；fresh restore 得到 direct runtime-pack archive（无 `opensslshim.c.o`）；fresh/clean/incremental-noop 产物均 6,265,184 B、AArch64、`NEEDED` 仅 `libc.so`、含 `OpenSSL 3.5.10`，SHA-256 均为 `ae95a0a5bb050ef187b05a3a83129d1c3cf8e0fe1829465e2b7f4bb06359670a`；changed-source 为 `9c6536bda8bcb276dcdea2d0101740bf633ae9817c1f2381cbd6adc0369d5d87`；显式 matched-archive override 同样成功且使用 override 消息。
  - 说明：本次本地矩阵通过替换现有 CI feed/workload 产物验证新 direct archive、targets 与 workload/sdk 脚本闭环；尚未在 CI 全量重跑 runtime 标准构建 → aspnetcore → SDK 产品链路，也未刷新已发布固定资产（1.0.19/r4 原 SHA 不变）。待用户确认后可推送并触发新 feed/产品链路 CI。
- **结论边界**：`#139424` / `dotnet/sdk#57618` 非阻塞；Arcade 移除 PR 的技术与本地验证准备已充分；2026-12-19 下游化规划更新后不再等待 `#139497`（`#1863`/上游 CI 状态亦非阻塞），2026-12-20 经用户确认后已提交为 `dotnet/arcade#17948`，PR 保持只删 `'$(TargetOS)' != 'openharmony'` 一行。物理 API 20 设备矩阵仍按既定要求暂缓，仅作为残余范围记录。

#### CI 全量链路重跑（2026-12-19 晚，完成）

- **runtime 全量 CI**：`springmin/runtime-ohos` workflow `ohos-nativeaot-gate-probe`（id `459252367`）在 `feature/openharmony` 远端 `38a3ae57669b30ab9d47c7d4d997e1e1fccb3fe8` 上运行 `variant=allpacks` + `run_consumer_e2e=true` + `extra_props=/p:ApiCompatValidateAssemblies=false`：
  - 首次 run `50488098004` 因漏传 `extra_props=/p:ApiCompatValidateAssemblies=false` 在 restore 阶段报 `NU1201`（与本次改动无关），修正触发参数后重跑 **run `50489877861` SUCCESS**（job `155789976516`，2026-12-19T12:54:49Z–13:21:57Z，约 27 分钟）。
  - 步骤 8 standard bootstrap、步骤 9 `NativeAotSupported` 默认值矩阵、步骤 11 包校验（含 NativeAOT runtime pack `.a` direct 断言）、步骤 12 clean local-feed consumer E2E PublishAot、步骤 14 上传 runtime feed 全部成功。
  - runtime feed artifact `ohos-nativeaot-runtime-feed-allpacks` id `17311880564`，215,615,666 B，zip digest `sha256:459e625d8b3c9b9a78385ad7c34a9609627463abafdaf3773c363e530b21b783`；解包后 NativeAOT `.a` 为 direct archive（无 `opensslshim.c.o`，569 个未解析 OpenSSL 符号，提取后 SHA-256 `8dad27d3570934a5a648e4d910fb2ac42595128f6994f3f0bfba473ad34438b8`），`Microsoft.NETCore.Native.Unix.targets` 为当前 redesign 版本。
  - 新 workload bundle 发布到 fork prerelease `springmin/ohos-workload@ci-openharmony-workload-12-r5`：`openharmony-workload-1.0.19.tar.gz`（54,814,500 B，SHA-256 `8bc7a23b63487ae11db649dbbbf0837253f15e111aa00352d31afe2e20ce9a2f`）与 `SHA256SUMS`；旧已发布 r4 资产未改。
- **aspnetcore → SDK 标准全产品构建**：`springmin/sdk-ohos` workflow `ohos-standard-full-build`（id `460134442`）**run `50494228448` SUCCESS**（job `155803374078`，2026-12-19T13:40:01Z–13:51:39Z）；输入 `runtime_feed_run_id=50489877861`、`aspnetcore_ref=feature/openharmony`、`sdk_ref=feature/openharmony`（远端 `23ac965cf24be9dcd8872364309df5783788e824`）、`buildid=20261219.3`、`workload_version=1.0.19`、`workload_tag=ci-openharmony-workload-12-r5`、`workload_sha256=8bc7a23b...`。
  - Stage2 aspnetcore shared framework 从源码构建 0 warning/0 error → `pack-sdk.sh` SDK redist 打包成功（`full_build_rc=0`）；workflow 先校验 runtime feed 中 shared crypto shim 为 OpenSSL 3.5.10 且 NativeAOT `.a` 为 direct（无 `opensslshim.c.o`），完成后校验 SDK tarball 的 shared crypto shim 5,105,656 B 含 `OpenSSL 3.5.10`。
  - 最终 SDK tarball `dotnet-sdk-12.0.100-openharmony-arm64.tar.gz` 196,410,592 B，SHA-256 `a3c25061558d325aaafb9b270a69e32e9c222de4b493ed72969f2503e7a0f0af`，tar 4858 entries；证据 artifact `ohos-standard-full-build` id `17312975765`，195,565,824 B，digest `sha256:5cec20e39126c791a934851b05a822f5fd3c81d052e0b042328972acd446660d`。
- **新产物 clean-machine NativeAOT 矩阵 PASS**（work root `/tmp/opencode/clean-nativeaot-ci-final`，summary `.../run/logs/summary.txt`；self-hosted runner 当时 offline，遂在本机 OpenHarmony/API 26 主机执行同一更新脚本）：输入 fresh SDK tarball（SHA-256 `a3c25061558d...`）、fresh runtime feed（11 项 SHA256SUMS）、新 workload bundle（SHA-256 `8bc7a23b...`）、静态 OpenSSL 3.5.10 目录（`/storage/Users/currentUser/ohos-aot-static-openssl-12.0.0-3.5.10-pic`）。
  - 安装后 shared crypto shim 校验为 OpenSSL 3.5.10；fresh restore 的 NativeAOT runtime pack `.a` 为 direct（无 `opensslshim.c.o`）。
  - fresh / clean / incremental no-op 产物：6,265,184 B，AArch64 machine 183，`NEEDED` 仅 `libc.so`，含 `OpenSSL 3.5.10`，SHA-256 均为 `67e802bd79d386313847ab5eef3e5e07b452b6c7b35ae1a6586111ffad7b8f61`。
  - changed-source 产物 SHA-256 `4c447b505ae2733b8d708af3d30cbc9554ff8d3af23c7fabbcd79b38ccf58311`；可选 matched-archive override 产物 SHA-256 `3f1e89c0579a96f0c339138d80a8ca131b11843890ea573439b32d2c89726c4a`（staged archive 与 CI pack archive 构建路径不同，均通过）。
- **结论更新**：runtime 标准构建 → aspnetcore → SDK 产品构建 → 新产物 clean-machine NativeAOT 验证的完整 CI/本机闭环已通过；当时唯一仍需等待的上游动作是 `#139497` 的维护者 review/合入（以及 `#1863`/上游 CI 相关维护者确认），Arcade 一行移除 PR 的本地证据链已完整齐备。**2026-12-20 更新**：`#139497` 已关闭并留在下游，Arcade 移除 PR 已提交为 `dotnet/arcade#17948`（见文末新节）。
- **移除 PR 准备与 CI 配置固化（2026-12-19 深夜，历史记录；2026-12-20 已提交 `dotnet/arcade#17948`）**：
  - Arcade 准备分支 `springmin/arcade@fix/nativeaot-openharmony-removal-upstream` 已核对：commit `d2322583044d296a5ec4a8e563e003f8b987040d`，基于当前 `dotnet/arcade@main` `4ce75c140abbd869095ed55456da82fb822acf88`，仅删除 `eng/common/native/NativeAotSupported.props` 的 `'$(TargetOS)' != 'openharmony'` 一行；PR 标题/正文/提交清单草稿写入 `2026-12-19-ohos-arcade-unsupported-removal-pr-draft.md`，**未提交 PR**。
  - `sdk-ohos` standard workflow 默认配置固化：`ohos-standard-full-build.yml` 的 `workload_version=1.0.19`、`workload_tag=ci-openharmony-workload-12-r5`、`workload_sha256=8bc7a23b63487ae11db649dbbbf0837253f15e111aa00352d31afe2e20ce9a2f`、`buildid=20261219.3`，并加注已验证 runtime run `50489877861` 与 SDK SHA `a3c2506155...`；`ohos-clean-machine-nativeaot.yml` 的 static dir 描述更新为 runtime pack 提供 direct archive（目录只需 `libssl.a`/`libcrypto.a`）。

### 最终收口结论

- 目标“真正删除”闭环在 fork 上全部打通：runtime 标准 `--bootstrap` allpacks 产出 OpenSSL 3.5.10 LTS feed（run `50458083777`，gate probe `50464563206` success），aspnetcore shared framework + bundled tools AOT + NativeAotTestApp 实际发布成功（run `50463285655`，artifact `17300057006`），Components.Testing PackageConsumer NativeAOT package E2E 实际执行成功（run `50473017681`，117 tests / 0 failed / 0 skipped，artifact `17304336027`），标准 sdk 完整产品流水线成功（run `50477051146`，SDK SHA-256 `4e2bec92...`，artifact `17305418756` 镜像 `ci-standard-sdk-12-3510`），最终新 SDK clean-machine 隔离矩阵 PASS。
- 分支/上游收口：活跃规范分支均无 `NativeAotSupported=false` 且有 gate-guard；未来分支继承该策略；冻结历史/服务分支（含 11.0.2 等官方 packs）不重写；release tag 保持 `v<version>-openharmony` 规则且未新建 `-ohos` tag；Arcade 单行删除 PR 已提交为 `dotnet/arcade#17948`；#139493/#139498 已合入；`#139497` 已关闭、留在下游；#139424/sdk#57618/#1863 仍为上游待办但不阻塞 Arcade 移除 PR。
- 按用户指示仍显式暂缓/未完成项：物理 API 20 设备上的 HAP/ArkUI/Ability 全矩阵（容器 API 20/23/26 用户态/ICU 验证已完成并在 §4.5/独立文档记录）；真实 Maps/BlazorWebView/PlatformImage 产品实现；非共享 shell 可安装 HAP 真机运行；上游 PR 合并/收口。其余本地可完成的 fork 验证与文档收口均已完成。

### 下游化处理与 Arcade 解锁准备（2026-12-20，已关闭 #139497 并提交 Arcade PR）

- **`#139497` 已关闭**：已向 `jkotas` 的 review 线程发送回复
  `https://github.com/dotnet/runtime/pull/139497#discussion_r4990385635`，确认
  `#139498` 合入后 `StaticOpenSslLinking=true` 已可通过通用 `build-local.sh` 路径在
  OpenHarmony 工作；本 PR 只剩避免 fork/downstream direct-archive pack 重复本地编译的
  优化价值，并同意关闭 PR、将 runtime-pack reuse 保留在 fork。PR 已于
  `2026-12-20T07:30:06Z` 关闭（`https://github.com/dotnet/runtime/pull/139497`）。
- **Arcade PR 已提交**：`https://github.com/dotnet/arcade/pull/17948`（2026-12-20 UTC，
  head `42f4020043f5443d80d60d657cce4fd19629ef0e`，base
  `5d88130fdd1a32c9d6bb3adb512a338301b24092`，1 changed file / one-line removal）。
- **下游长期保留项**：`runtime-ohos@feature/openharmony` 继续保留
  `Microsoft.NETCore.Native.Unix.targets` 的 OpenHarmony runtime-pack archive reuse hook
  与 `StaticOpenSslCryptoArchive` override，以及 `build-native.sh` /
  `System.Security.Cryptography.Native` 的直接静态 OpenSSL 构建配置；后续同步上游 `main`
  时不得将其误删。上游通用静态链接由 `#139498` 的 `build-local.sh` 路径覆盖。
- **Arcade PR 草稿调整**：
  `docs/plans/2026-12-19-ohos-arcade-unsupported-removal-pr-draft.md` 已更新：
  - 状态已更新为“submitted as dotnet/arcade#17948；`#139497` 已关闭并下游化，无上游 runtime PR 依赖”；
  - PR body 删除 `#139497` 依赖条目，改为说明 downstream-only static OpenSSL policy，
    上游依赖仅列已合并的 `#132953/#136185/#139493/#139498/#137328` 与 `dotnet/sdk#56732`；
  - 上游 Validation 改为 `NativeAotSupported` 属性矩阵与无 OpenHarmony false override；
    fork runtime/SDK/clean-machine CI 证据移入明确标注的
    “Downstream fork validation (extra context, not a prerequisite)”；
  - `#139424`、`dotnet/sdk#57618`、`dotnet/dotnet-buildtools-prereqs-docker#1863` 均标为
    非阻塞；提交 checklist 删除“等待 `#139497`”并保留“需用户明确确认后提交上游 PR”。（后续 2026-12-20 用户已确认并提交 `dotnet/arcade#17948`。）
- **Arcade 分支状态复核与刷新（2026-12-20 UTC）**：`dotnet/arcade@main` 已前进到
  `5d88130fdd1a32c9d6bb3adb512a338301b24092`（`Yield MSBuild node while waiting for CMake build mutex (#17927)`）；
  fork `main` 已 fast-forward 到该提交并推送。`springmin/arcade@fix/nativeaot-openharmony-removal-upstream`
  通过合并当前 main 刷新为 `42f4020043f5443d80d60d657cce4fd19629ef0e`（parents
  `d2322583` + `5d88130f`，保留历史、非 rewrite），`git diff main...HEAD` 仍只删除
  `'$(TargetOS)' != 'openharmony'` 一行（`1 insertion(+), 2 deletions(-)`，props SHA-256
  `52b3c1289e99533b0c55786566b70302bd0018570ab1133e28a15fb4cc852b40`）。活跃 fork
  `fix/nativeaot-openharmony-cross` 同步合并 main 为 `53d0803cc300abfdfaa7b2dbad911be242edc908`，
  diff 同样仅一行。提交前仍需用户确认。
- **Arcade 提交前属性矩阵与 gate-guard 验证（2026-12-20 UTC）**：使用 .NET 11 SDK MSBuild 对
  当前 main（props SHA-256 `7d1f2b71...`）与 prepared branch（`52b3c128...`）做 18 个
  target/architecture 用例求值：仅 OpenHarmony 用例
  （`openharmony-arm64`、`openharmony-x64`、`openharmony+TargetsOpenHarmony/RID/RI`）从空变为
  `NativeAotSupported=true`；linux/freebsd/windows/osx/android/ios、windows-x86 保持 `true`；
  haiku/illumos/netbsd/solaris 及 linux-s390x/ppc64le/x86 仍为空（拒绝）；断言 18/18 PASS。
  四仓（runtime/sdk/aspnetcore/maui）`check-nativeaot-gate-removal.sh` 全部 PASS。
- **非阻塞上游项**：`#139424`（Crossgen2 target OS 列表）、`dotnet/sdk#57618`（R2R target
  OS 列表）、`dotnet/dotnet-buildtools-prereqs-docker#1863`（OpenSSL 3.5.10/PIC prereqs
  镜像）均不阻塞 Arcade unsupported 条目移除。

### ASP.NET Core 实际 E2E（runtime pack、bundled tools、NativeAotTestApp、PackageConsumer）

- `aspnetcore-ohos@feature/openharmony`（当前远端 `9edc57051e4e98eb67d2d137b9099e9d1a810727`）修复 bundled tools 的 RID 列表：只在明确以 OpenHarmony 为目标（`TargetOS=openharmony` 或 RID 为 `openharmony-arm64`）时追加 `openharmony-arm64`，避免普通 host restore 去上游 feed 请求 fork-only runtime pack。
- downstream run `50463285655` 的 `aspnetcore runtime pack + bundled tools AOT` job **SUCCESS**（`50463377151` 同内容重复 run 已取消）：
  - shared framework 构建 0 warning/0 error，产出 `Microsoft.AspNetCore.App.Runtime.openharmony-arm64.12.0.0-dev.nupkg`（4.5 MB）与 `aspnetcore-runtime-12.0.0-dev-openharmony-arm64.tar.gz`（22 MB）；
  - bundled tools 默认 publish 因共享 crypto shim 需要动态 OpenSSL 在构建容器链接失败（rc=1），按 workload 边界用 `StaticOpenSslLinking=true` + direct crypto archive fallback 发布成功（`tools_publish_static_ssl_rc=0`）；产出 `libaspnetcoretools.so` 15,723,896 B（AArch64 ELF machine 183，SONAME `libaspnetcoretools.so`，`NEEDED` 仅 `libc.so`）；
  - `NativeAotTestApp` publish 在补 `TargetOsName=openharmony`/`TargetRuntimeIdentifier=openharmony-arm64` 后 **rc=0**：`NativeAotTestApp` 36,078,160 B（machine 183，`NEEDED` 仅 `libc.so`），`NativeAotTestApp.dbg` 66,883,704 B；证据 artifact `downstream-e2e-aspnetcore`（id `17300057006`，70,303,196 B）包含 `nativeaot-testapp-publish/`、`aspnetcore-pack/` 与全部日志/ELF 校验结果。
- PackageConsumer NativeAOT E2E（linux-x64 proxy，**最终通过**）：依次修复 (1) Tools RID 导致的 `NU1102`（aspnetcore `src/Tools/Directory.Build.props` 只在 OpenHarmony 目标时加入 `openharmony-arm64`）；(2) workflow 把 `;` 放进 MSBuild `-p:` 值导致 `MSB1006`，改为仅追加本地 feed；(3) `IncludeComponentsWebAssets=false` + `BuildNodeJS=false` 避免直接项目构建触发缺失的 Blazor JS 资产校验；(4) `NativeAotSupported=true`（PackageConsumer 自带 `Directory.Build.props` 遮蔽 testassets props，必须显式开启才能实际执行 NativeAOT publish）；(5) xUnit v3 3.2.2 runner 不接受 MSTest 风格的 `--timeout/--maximum-failed-tests/--minimum-expected-tests`，改为直接 `dotnet exec Testing.Tests.dll`；(6) 预览 SDK `12.0.100-alpha.1.26571.102` 在同一次 build 内 Restore+ResolvePackageAssets `PackageConsumer.App` 时存在资产缓存异常，workflow 通过 `CustomAfterMicrosoftCommonTargets` 注入仅针对 `PackageConsumer.App` 的 `BeforeTargets="ResolvePackageAssets"` 目标（无产品源码改动；aspnetcore `feature/openharmony` 远端 `bae3a2f7d4534d2bf11d37e0382065862e36b3b7` 树与 Tools 修复一致）。
- package-only run `50473017681`（job `155738172096`）**SUCCESS**：全仓 `./restore.sh`、Components.Testing 项目测试构建与 `PackageConsumer.App` NativeAOT（linux-x64）publish 全部 0 warning/0 error；`components_testing_package_e2e_rc=0`；xUnit v3 `Total: 117, Errors: 0, Failed: 0, Skipped: 0, Not Run: 0`（实际执行而非跳过 NativeAOT package tests）；证据 artifact `downstream-e2e-aspnetcore-package`（id `17304336027`，31,729 B）含测试日志与生成资产。

