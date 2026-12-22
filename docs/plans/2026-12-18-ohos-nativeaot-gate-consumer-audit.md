# OpenHarmony `NativeAotSupported` consumer 审计与 `/p:NativeAotSupported=true` 标准构建探针

> **Historical audit snapshot (2026-12-18).** The audit findings drove the fixes in `2026-12-18-ohos-nativeaot-unsupported-removal-plan.md`; final gate removal and current status are recorded there and in `2026-12-21-ohos-openbsd-model-reassessment-api20-23-26.md`. Do not treat pending probe rows below as current TODOs.

**Date:** 2026-12-18
**Scope:** `runtime-ohos`, `sdk-ohos`, `aspnetcore-ohos`, `maui-ohos`, `ohos-workload`, `arcade` 当前 dev/feature 分支，并抽查 active service 分支
**Status:** 只读审计 + 目标图探针完成；完整编译探针受本地 HarmonyOS host 环境阻塞（见 §3.3）
**Plan:** `docs/plans/2026-12-18-ohos-nativeaot-unsupported-removal-plan.md`

---

## 1. 结论摘要

1. **当前所有 dev 分支的 `NativeAotSupported` 基线均为空/false**：`runtime-ohos`、`sdk-ohos`、`aspnetcore-ohos`、`maui-ohos`、`arcade` 的 vendored props 对 `TargetOS=openharmony`、`TargetsOpenHarmony=true`、`TargetRid=/PortableTargetRid=/RuntimeIdentifier=openharmony-*` 都返回空；`TargetOS=linux` 返回 `true`。
2. **命令行 `/p:NativeAotSupported=true` 可以强制覆盖**，因为 props 只在 `NativeAotSupported == ''` 时赋值；但项目文件内的本地 `false` 覆盖在**不传全局属性**时生效，传全局属性时会被忽略（MSBuild 全局属性优先）。
3. **runtime `eng/Subsets.props` 目标图**（Linux x64 交叉构建 OpenHarmony arm64，`clr+libs+packs`）：
   - 不传 override：52 个 `ProjectToBuild`；
   - `/p:NativeAotSupported=true`：58 个，新增 5 个 `clr.nativeaotlibs` 项目和 `src/installer/pkg/projects/nativeaot-packages.proj`；
   - 再加 `/p:DotNetBuildAllRuntimePacks=true /p:BuildHostTools=true`：60 个，增加 `Microsoft.NETCore.App.Runtime.NativeAOT.sfxproj` 和 `Microsoft.NETCore.App.Crossgen2.Host.sfxproj`；
   - **但 `UseNativeAotForComponents` 仍然为空**：`eng/Subsets.props:48` 显式排除 `TargetsOpenHarmony == true`；因此仅传 `/p:NativeAotSupported=true` 不会启用 NativeAOT-for-components / `BootstrapSubsets` / `toolAot.targets` 路径。
4. **隐藏 consumer 已确认存在**：
   - `src/native/managed/compile-native.proj` 会把 `SupportsNativeAotComponents` 设为 true，进而对 `mscordaccore_universal.csproj`（`NeedsAotPublish=true`）执行 `Publish`；
   - `Microsoft.NETCore.App.Crossgen2.props` 会切到 `NativeAotSupported == true` 的打包分支；
   - `ILCompiler.Trimming.Tests` 在 `clr.toolstests` 下被加入；
   - `eng/PackageRids.props` 的 `RestoreBuildRID` 当前排除全部 OpenHarmony RID（`IsOfficial=false`）。
5. **下游仓库的 gate 不止 props 一处**：
   - `aspnetcore-ohos` 还有 `Directory.Build.props` 本地 false 覆盖 + `eng/ohos/build-openharmony.sh` 的 `-p:NativeAotSupported=false`；
   - `maui-ohos` 还有 `Directory.Build.props` 本地 false 覆盖 + `Controls.TestCases.HostApp.csproj` 条件；
   - `sdk-ohos` 即使去掉 `NativeAotSupported=false`，`_DotnetAotTargetOSSupported` 仍只允许 windows/linux/osx，`_ShouldPublishDotnetAot` 对 OpenHarmony 仍为 false；同时 `sdk.slnx` 中包含 `dotnet-aot.csproj`（其中 `PublishAot=true` 是硬编码），需要实际评估 solution restore 是否拉入缺失的 NativeAOT packs。
6. **分支漂移**：`runtime-ohos release/ohos-11.0.1` 的 vendored props 仍是旧版，对 `TargetOS=openharmony` 返回 `true`（未包含 Arcade #17723/#17907 的 OpenHarmony 拒绝条件）；`sdk-ohos release/ohos-11.0.101-r8` 仍保留 `Directory.Build.props` 本地 false 覆盖。服务分支不能只按 dev 分支经验处理。
7. **完整标准编译探针当前无法在本机进入 MSBuild**：本机是 HarmonyOS aarch64 设备（`uname -s = HarmonyOS`，只有 musl loader，无 glibc loader），`runtime-ohos` 的 `global.json` 需要 `12.0.100-alpha.1.26557.102`，本地只有 OpenHarmony `.NET 11.0.101`；`dotnet-install.sh` 不能识别 HarmonyOS，且 Linux arm64 SDK 也无法执行。实际命令在 bootstrap SDK 安装阶段即失败（见 §3.3），因此完整编译需在 Linux x64 runner/容器（如 `ohos-full-build.yml` 的环境）执行。

---

## 2. Consumer 清单（dev/feature 分支）

### 2.1 Arcade 与 vendored props

| 位置 | 当前行为 | `/p:NativeAotSupported=true` 后 | 后续动作 |
|---|---|---|---|
| `arcade/eng/common/native/NativeAotSupported.props` | `#17723` + `#17907` 分支：拒绝 `TargetOS=openharmony`、`TargetsOpenHarmony=true` 和 `TargetRid`/`PortableTargetRid`/`RuntimeIdentifier` 的 `openharmony` 前缀 | 保留 override | 最终删除全部 OpenHarmony 条件；协调/替代 `#17907` |
| `runtime-ohos/eng/common/native/NativeAotSupported.props` | 与 arcade 版一致 | 同上 | 由 Arcade 同步 |
| `sdk-ohos/eng/common/native/NativeAotSupported.props` | 与 arcade 版一致 | 同上 | 由 Arcade 同步 |
| `aspnetcore-ohos/eng/common/native/NativeAotSupported.props` | 与 arcade 版一致 | 同上 | 由 Arcade 同步 |
| `maui-ohos/eng/common/native/NativeAotSupported.props` | 含额外 `browser`/`wasm` 排除；OpenHarmony 条件与 arcade 一致 | 同上 | 由 Arcade 同步，保留本地合法差异 |

### 2.2 Runtime 仓库

| 位置 | 作用 / 打开后的变化 | 探针结果 / 风险 |
|---|---|---|
| `eng/common/native/NativeAotSupported.props` | 总闸 | 基线对 OpenHarmony 为空；全局 override=true 生效 |
| `eng/Subsets.props:48` | `UseNativeAotForComponents` | **仍为空**：显式 `'$(TargetsOpenHarmony)' != 'true'` 排除；仅传 global property 不会启用 |
| `eng/Subsets.props:466` | `ILCompiler.Trimming.Tests` 加入 `clr.toolstests` | `clr.toolstests` 时新增测试项目 |
| `eng/Subsets.props:593` | `clr.nativeaotlibs` 加入 `src/coreclr/nativeaot/**/src/*.csproj` | 新增 5 个项目：`System.Private.CoreLib`、`Reflection.Execution`、`StackTraceMetadata`、`TypeLoader`、`Test.CoreLib` |
| `eng/Subsets.props:677` | `DotNetBuildAllRuntimePacks=true` 时设置 `_BuildNativeAOTRuntimePack=true`（大小写不敏感，属性名 `NativeAOTSupported` 有效） | 仅 allpacks 时生效；普通 `clr+libs+packs` 不生成 NativeAOT runtime pack |
| `eng/Subsets.props:692` | `packs.product` 加入 `src/installer/pkg/projects/nativeaot-packages.proj` | 基线 52 -> override 58 个 `ProjectToBuild` |
| `eng/Subsets.props:706` | 加入 `Microsoft.NETCore.App.Runtime.NativeAOT.sfxproj` | 仅 allpacks 时；override 58 -> allpacks 60（另加 Crossgen2.Host） |
| `src/native/managed/compile-native.proj:21` | `SupportsNativeAotComponents` 默认为 `NativeAotSupported` | 新增 `mscordaccore_universal.csproj` `Publish`（`NeedsAotPublish=true`）；需验证 ILCompiler/pack 与产物 |
| `src/installer/pkg/sfx/Microsoft.NETCore.App/Microsoft.NETCore.App.Crossgen2.props:33,38` | 根据 `NativeAotSupported` 选择打包分支 | true 分支包含所有 publish 文件（非 .pdb）作为 native assets；与 OpenHarmony 当前实际 `UseNativeAotForComponents=false`（managed single-file crossgen2）组合需要验证 |
| `src/installer/pkg/projects/Microsoft.DotNet.ILCompiler/Microsoft.DotNet.ILCompiler.pkgproj:49-59` | fork 自带 native source 打包和 `OPENHARMONY_CXXRUNTIME_DIR` 注入 | target runtime `openharmony-arm64` 会进入；仍需 `#139498` 上游化及 C++ runtime 依赖收口 |
| `eng/PackageRids.props:43-45` / `src/installer/pkg/projects/Directory.Build.props:71-74` | OpenHarmony RID 的 `IsOfficial=false` | MSBuild probe：`BuildRID=31`（含 `openharmony-x64/arm64/arm`），`RestoreBuildRID=11`（**不含任何 OpenHarmony RID**）；restore/runtime.json/官方发布需处理 |
| `eng/liveBuilds.targets:85-97` | `BuildNativeAOTRuntimePack=true` 时 runtime pack 资产从 `CoreCLRAotSdkDir` 取 | 需与标准 runtime pack 构建路径一起验证 |
| `eng/Subsets.props:59` / line 61 | line 59 是 Android/bionic；line 61 OpenHarmony `DefaultSubsets` 已包含 AOT subsets | OpenHarmony 默认子集本就包含 `clr.nativeaotruntime+clr.nativeaotlibs`，但旧 probe 基线因 props false 跳过项目；override 后默认子集 68 个项目 |
| `src/installer/pkg/sfx/Microsoft.NETCore.App/Microsoft.NETCore.App.Runtime.CoreCLR.sfxproj:40` | OpenHarmony R2R 默认 false（独立 fork 策略，不是 NativeAotSupported gate） | 作为上下文保留，不要与 gate 混淆 |

### 2.3 SDK 仓库

| 位置 | 作用 / 风险 |
|---|---|
| `src/Layout/Directory.Build.props:48-69` | `_DotnetAotTargetOSSupported` 仅 windows/linux/osx；`_DotnetAotIsSameOSBuild` 要求 `TargetOS == HostOS`；OpenHarmony 下 `_ShouldPublishDotnetAot` **仍为 false**，即使 NativeAotSupported=true |
| `src/Layout/Directory.Build.props:112` | `BundleNativeAotCompiler` 仅在 `DotNetBuildSourceOnly=true && NativeAotSupported=true` 时 true；source-build 会要求打包 OpenHarmony ILCompiler/runtime packs |
| `src/Layout/redist/redist.csproj:96-98` | `dotnet-aot.csproj` 的 ProjectReference 受 `_ShouldPublishDotnetAot` 保护；当前 OpenHarmony 不进入构建 |
| `sdk.slnx:72` | `src/Cli/dotnet-aot/dotnet-aot.csproj` 无条件在 solution 中；该 csproj `PublishAot=true` 硬编码、`RuntimeIdentifier` 在 NativeAotSupported=true 时变为 `$(TargetRid)`；solution 级 restore 可能拉取 OpenHarmony NativeAOT packs（即使 layout 最终不发布）——需要实际 probe |
| `src/Cli/dotnet-aot/dotnet-aot.csproj:63-64` | NativeAotSupported=true 时设置 RID + `UseCommonLocateNativeCompilerTarget=true` |
| `src/Layout/redist/targets/GenerateLayout.targets:842-858` | `RemoveStaleDotnetAotLibrary` 在 `_ShouldPublishDotnetAot != true` 时删除旧库；注释仍写 openharmony 无 NativeAOT toolchain |
| `eng/ohos-install/build/build-ohos-all.sh:1837` | 构建 aspnetcore runtime 时显式传 `-p:NativeAotSupported=false`；**必须删除**，否则即使 props/global 变 true 也被命令行 false 覆盖 |
| `sdk-ohos` dev 分支 `Directory.Build.props` | dev 已有 commit `b2fa315810` 删除本地 OSName 覆盖；但 `release/ohos-11.0.101-r8` 仍有 `<NativeAotSupported Condition="'$(OSName)' == 'openharmony'">false</NativeAotSupported>`（并在旧 props 上补洞） |

### 2.4 ASP.NET Core 仓库

| 位置 | 作用 / 风险 |
|---|---|
| `Directory.Build.props:109-111` | 无条件（无 `== ''` guard）将 OpenHarmony targets/RID 的 `NativeAotSupported` 设为 false；全局 `/p:NativeAotSupported=true` 可盖过它（probe 已验证 MSBuild 全局属性优先），但正常构建不传 global 就仍是 false；最终必须删除 |
| `eng/ohos/build-openharmony.sh:138` | 显式传 `-p:NativeAotSupported=false`；即使删除 props 覆盖也必须删除该参数 |
| `src/Tools/Directory.Build.props:5` | `BundledToolTargetRuntimeIdentifiers` 包含 `openharmony-x64;openharmony-arm64`；当 `DotNetBuild != true` 时，AOT 工具会对**两个 OpenHarmony RID 都** restore/publish；需同时准备 x64/arm64 pack feed 或调整列表 |
| `src/Tools/NativeAot/aspnetcoretools/aspnetcoretools.csproj:10` | true 时 `PublishAot=true`、`NativeLib=Shared`，并把 3 个工具聚合成 native 库 |
| `src/Tools/dotnet-dev-certs/src/dotnet-dev-certs.csproj:15` | true 时 `PublishAot=true`，RID 用 `TargetRuntimeIdentifier`/bundled list |
| `src/Tools/dotnet-user-jwts/src/dotnet-user-jwts.csproj:16`、`dotnet-user-secrets.csproj:16` | 同上 |
| `src/Components/Testing/testassets/NativeAotTestApp/NativeAotTestApp.csproj:21,26` | true 时不再 `ExcludeFromBuild`，`E2ECompileTestHarness=true` 时 `PublishAot=true` |
| `src/Components/Testing/testassets/NativeAotTestApp.E2E.Tests/...csproj:7` | true 时不再排除；E2E 测试依赖 Playwright/MSTest，需验证 OpenHarmony 构建/CI 语义 |
| `src/Components/Testing/testassets/PackageConsumer/App/...csproj:13,18` | true + `E2ECompileTestHarness=true` 时启用 `PublishAot` |
| `src/Tools/NativeAot/AspNetCoreTools.NativeAot.props` | 工具启用 `InvariantGlobalization=true`、`UseCommonLocateNativeCompilerTarget=true` 等全局 AOT 设置；OpenHarmony 交叉工具链需能解析 |

### 2.5 MAUI 仓库

| 位置 | 作用 / 风险 |
|---|---|
| `Directory.Build.props:116` | OpenHarmony TFM 时把 `NativeAotSupported` 设为 false（项目内属性，无 `== ''` guard）；全局 override 可临时覆盖，最终必须删除 |
| `src/Controls/tests/TestCases.HostApp/Controls.TestCases.HostApp.csproj:39` | `_UseNativeAot == true and NativeAotSupported != false` 时 `PublishAot=true`；删除本地 false 后需跑通 test asset publish/IL gate |
| `src/Controls/tests/TestCases.HostApp/...` 注释 | 仍写着 “OpenHarmony repo-side/test NativeAOT is unavailable until packs ship” |

### 2.6 Workload

| 位置 | 审计结果 |
|---|---|
| `packs/Microsoft.OpenHarmony.Sdk/1.0.3/targets/OpenHarmony.NativeAot.targets` | 不引用 `NativeAotSupported`；平台默认设置 `PublishAotUsingRuntimePack=true`、`UseNativeAOTRuntime=true`、`NativeLib=Shared`、`CustomNativeMain=false`；不是需要移除的 gate |
| `packs/Microsoft.OpenHarmony.Sdk/1.0.3/targets/OpenHarmony.Hap.targets:147-165,254-298` | 静态 OpenSSL 转发到上游 `StaticOpenSslLinking`/`StaticOpenSslCryptoArchive`/`StaticSslLibs`，但仍有 `OpenHarmonyStaticOpenSslDir` 约定、校验和 relink 逻辑；需等 `#139497` 上游化后继续收口 |
| `ohos-workload` 其余 `NativeAotSupported` 引用 | 仅 docs/plans，无构建 consumer |

---

## 3. 探针结果

### 3.1 `NativeAotSupported` 属性矩阵（实际 props 导入，MSBuild）

使用本机 `/storage/Users/currentUser/.dotnet/dotnet`（11.0.101）从 `/tmp` 运行临时项目，直接导入各仓库的 `eng/common/native/NativeAotSupported.props`：

| 仓库 / 输入 | `TargetOS=openharmony` | `TargetOS=openharmony` + `/p:NativeAotSupported=true` | `TargetsOpenHarmony=true` | `TargetRid`/`PortableTargetRid`/`RuntimeIdentifier=openharmony-arm64` | `TargetOS=linux` |
|---|---|---|---|---|---|
| `runtime-ohos` | empty | true | empty | empty / empty / empty | true |
| `sdk-ohos` | empty | true | empty | empty / empty / empty | true |
| `aspnetcore-ohos` | empty | true | empty | empty / empty / empty | true |
| `maui-ohos` | empty | true | empty | empty / empty / empty | true |
| `arcade` | empty | true | empty | empty / empty / empty | true |
| `runtime-ohos release/ohos-11.0.1`（旧 props 提取） | **true** | — | — | — | true |

MSBuild 全局属性优先级验证：最小 fixture 中项目文件设 `<NativeAotSupported>false</NativeAotSupported>`，无 global 时输出 `false`，传 `-p:NativeAotSupported=true` 时输出 `true`。

### 3.2 runtime `eng/Subsets.props` 标准图探针

用临时 fixture 导入真实 `eng/OSArch.props`、`eng/RuntimeIdentifier.props`、`eng/Subsets.props`，输入：
`TargetOS=openharmony`, `TargetArchitecture=arm64`, `CrossBuild=true`, `_hostOS=linux`, `BuildArchitecture=x64`, `Subset=clr+libs+packs`，对比：

| 场景 | `NativeAotSupported` | `UseNativeAotForComponents` | `_BuildNativeAOTRuntimePack` | `ProjectToBuild` 数量 | 关键增量 |
|---|---|---:|---:|---:|---|
| 基线 | empty | empty | empty | 52 | — |
| `/p:NativeAotSupported=true` | true | **empty** | empty | 58 | 5 个 nativeaotlibs 项目 + `nativeaot-packages.proj` |
| override + `DotNetBuildAllRuntimePacks=true` + `BuildHostTools=true` | true | **empty** | true | 60 | 再加 `Microsoft.NETCore.App.Runtime.NativeAOT.sfxproj` + `Crossgen2.Host.sfxproj` |
| override 且默认子集（不传 `Subset`） | true | **empty** | empty | 68 | 默认 OpenHarmony 子集展开到 host tests 等；含 nativeaotlibs/nativeaot-packages |
| 基线默认子集 | empty | empty | empty | 未列为重点 | `DefaultSubsets=clr.nativeaotruntime+clr.nativeaotlibs+clr+libs+host+packs` |

补充：

- `TargetsOpenHarmony=true`、`PortableOS=openharmony`、`PortableTargetRid=openharmony-arm64`、`TargetRid=openharmony-arm64`、`CoreCLRSupported=true`、`SdkToolsSupported=true` 均按预期解析。
- `UseNativeAotForComponents` 在 override 后仍为空，原因明确是 `eng/Subsets.props:48` 的 `TargetsOpenHarmony != 'true'`；要探测该路径需额外改代码或显式 `/p:UseNativeAotForComponents=true` 做探针（当前未改源码）。
- 当前 runtime 的 `build-ohos-all.sh` 主 runtime 构建使用 `clr+libs+packs` 且未传 `DotNetBuildAllRuntimePacks=true`；因此即使 gate 变 true，标准图会新增 ILCompiler 包项目，但 **NativeAOT runtime pack 仍需 allpacks 或显式 sfxproj**，现有手工 sfxproj 调用不能直接保持原样声称已“标准构建”。

### 3.3 实际标准构建命令探针

执行命令（只读源码，scratch 位于 `/tmp/opencode/ohos-nativeaot-probe/`）：

```sh
DOTNET_GLOBAL_INSTALL_DIR=/tmp/opencode/ohos-nativeaot-probe/dotnet-root \
  ./build.sh -os openharmony -arch arm64 --cross -c Release -lc Release -rc Release \
  -subset clr+libs+packs /p:NativeAotSupported=true
```

结果：**在进入 MSBuild restore/build 之前失败**：

```text
Downloading 'https://builds.dotnet.microsoft.com/dotnet/scripts/v1/dotnet-install.sh'
  Attempting to install 'sdk v12.0.100-alpha.1.26557.102' from public_location.
dotnet_install: Error: OS name could not be detected: UName = HarmonyOS
  Failed to install 'sdk v12.0.100-alpha.1.26557.102' from public_location.
  Attempting to install 'sdk v12.0.100-alpha.1.26557.102' from dotnetbuilds.
dotnet_install: Error: OS name could not be detected: UName = HarmonyOS
  Failed to install 'sdk v12.0.100-alpha.1.26557.102' from dotnetbuilds.
Failed to install 'sdk v12.0.100-alpha.1.26557.102' from any of the specified locations.
```

环境事实：

- 当前 shell 宿主是 HarmonyOS localhost（`uname -s` = `HarmonyOS`，`eng/common/native/init-os-and-arch.sh` 得到 `OSName=openharmony arch=arm64`）。
- 本机 `/storage/Users/currentUser/.dotnet` 只有 OpenHarmony `.NET 11.0.101`；`runtime-ohos` 的 `global.json` 需要 `12.0.100-alpha.1.26557.102`，且 `dotnet-install.sh` 不支持 HarmonyOS。
- 本机只有 musl loader（`/lib/ld-musl-aarch64.so.1`），没有 glibc loader，不能直接运行标准 Linux arm64/x64 SDK。
- 探针未在仓库内产生 `.dotnet` 或改动源码；scratch 产物保留在 `/tmp/opencode/ohos-nativeaot-probe/`（`buildsh-probe.log`、`base.txt`、`override.txt`、`override_allpacks.txt`、`override_defaultsubset.txt`、`package-rids.txt`）。

---

## 4. GitHub Actions 实跑结果（2026-12-18）

临时探针分支：`springmin/runtime-ohos` 的 `ci/nativeaot-gate-probe`（workflow `.github/workflows/ohos-nativeaot-gate-probe.yml`），全部在 GitHub-hosted `ubuntu-latest` + 既有 OpenHarmony prereqs 容器运行；运行链接格式为 `https://github.com/springmin/runtime-ohos/actions/runs/<id>`。

### 4.1 审计定义的三个裸变体

| Variant | Run | Props（除 workflow 默认外） | 结果 | 首个阻塞 |
|---|---:|---|---|---|
| `standard` | `50301394947` | `/p:NativeAotSupported=true` | FAIL（restore） | `NETSDK1084` ×16：`There is no application host available for the specified RuntimeIdentifier 'openharmony-arm64'` |
| `allpacks` | `50302542517` | `/p:NativeAotSupported=true /p:DotNetBuildAllRuntimePacks=true /p:BuildHostTools=true` | FAIL（restore） | 同上 `NETSDK1084` ×16 |
| `components` | `50302553641` | `/p:NativeAotSupported=true /p:UseNativeAotForComponents=true` | FAIL（restore） | `NETSDK1203` ×4：`Ahead-of-time compilation is not supported for the target runtime identifier 'openharmony-arm64'` |

裸变体都未进入实际编译；先命中的是 SDK pack/apphost 解析与 targetingpacks 更新缺口。

### 4.2 逐层解除阻塞的探针链与全部已暴露失败点

为判断“删 gate 后到底还会炸什么”，fork-only 临时分支依次做了诊断性解除（不改上游）；每一步都单独记录了失败点：

| 失败点 | 触发 Run / 临时条件 | 观察到的错误 | 根因分类 |
|---|---|---|---|
| **F1** 目标 Exe 工具缺 OpenHarmony apphost | `standard 50301394947`、`allpacks 50302542517` 的裸 restore；restore-only `50303594758` / `50303611681` 验证两个 workaround | `NETSDK1084`（裸）；`/p:UseBootstrapLayout=true` 或 `/p:UseAppHost=false` 均可使 restore 通过 | `clr+libs+packs` restore 含 `src/tools/ilasm/src/ilasm/ilasm.csproj`（`OutputType=Exe`、`SelfContained=true`、RID=`openharmony-arm64`）；SDK `KnownAppHostPack` 无 OpenHarmony apphost，`eng/targetingpacks.targets` 只在 `UseBootstrapLayout`/tools 导入时补 RID 列表 |
| **F2** components 的 AOT RID 未知 | `components 50302553641`、`50304299025`（加 `UseAppHost=false / UseBootstrapLayout=true` 后仍失败） | `NETSDK1203` ×4 | SDK 已有 `KnownILCompilerPack` net12.0 条目，但 `eng/targetingpacks.targets:72-77` 只在“不存在条目”时 `Include`，没有 `Update` 现有条目的 `ILCompilerRuntimeIdentifiers`；`KnownRuntimePack`/`KnownCrossgen2Pack` 存在同样问题 |
| **F3** 全局 `UseAppHost=false` 与自包含工具冲突 | `standard 50304269062`、`allpacks 50304282752`（加 `UseAppHost=false / BuildHostTools=true / ApiCompatValidateAssemblies=false`） | build 阶段 `NETSDK1067`：`Self-contained applications are required to use the application host`（`ILCompiler_inbuild.csproj`） | 不能把 F1 简单用全局 `UseAppHost=false` 绕掉；`ILCompiler_inbuild` 等 host self-contained tool 需要 apphost。两种 workaround 都不是正确平台解 |
| **F4** bootstrap layout 下 ILLink 工具版 runtime 不匹配 | `standard 50306975290`、`allpacks 50306987903`（`UseBootstrapLayout=true`，尚未 seed runtime band alias） | `eng/illink.targets(401,5): MSB6006: dotnet exited with 150`；app 请求 `Microsoft.NETCore.App 12.0.0`，.dotnet 只有 `12.0.0-alpha.1.26557.102` | `UseBootstrapLayout=true` 使 targetingpacks 将 `RuntimeFramework` 更新为 `ProductVersion=12.0.0`；clean SDK 只有预发布 runtime。与 `build-ohos-all.sh` 里 `cp -r shared/Microsoft.NETCore.App/<bootstrap> .../<VERSION_BAND>` 同源；属 bootstrap/CI 环境前提，不是 NativeAOT 逻辑错误 |
| **F5** 独立 OpenHarmony RID 没有 bootstrap runtime pack | `standard 50307848412`、`allpacks 50307861189`（`UseBootstrapLayout=true` + seeded ref/host + runtime alias）、`components 50312445420`（patch2 + `UseBootstrapLayout=true`），以及 patch4b `standard 50318120183`、`allpacks 50318135261`（把目标工具改为 `SelfContained=false`/`PublishSingleFile=false`/`PublishTrimmed=false` 后仍失败） | `NETSDK1112`：`The runtime pack for Microsoft.NETCore.App.Runtime.openharmony-arm64 was not downloaded`（`ILCompiler_publish.csproj`） | dev 12 的独立 RID 图下，`ILCompiler_publish` 需要 `Microsoft.NETCore.App.Runtime.openharmony-arm64`；clean build 尚无该 runtime pack/feed，且 `UpdateLocalTargetingAndRuntimePack` 来不及阻止 `ResolveRuntimePackAssets` 的 unavailable 校验。即使把项目改为 framework-dependent，当前 bootstrap/SDK 解析路径仍触发同一 runtime pack 检查，说明必须从 bootstrap pack/解析时序/两阶段构建着手，而不能只改工具项目属性。`build-ohos-all` 的旧 11.x 路径按 linux-musl alias 种子在独立 RID 图下失效 |
| **F6** NativeAOT-for-components 的本地 ILCompiler targets 尚未生成 | `components 50307964193`（patch1 更新 `KnownILCompilerPack`；`UseNativeAotForComponents=true` + `UseBootstrapLayout=true`） | build 阶段 `MSB4019`：找不到 `artifacts/bin/coreclr/openharmony.arm64.Release/build/Microsoft.DotNet.ILCompiler.SingleEntry.targets`，涉及 `ILCompiler_publish`、`crossgen2_publish`、`ilasm` | `toolAot.targets` 在 `UseNativeAotForComponents=true` + `UseBootstrapLayout=true` 时把 `ILCompilerTargetsPath` 指向 `CoreCLRBuildIntegrationDir`，但 `BuildIntegration.proj` 产物尚未生成，项目求值/导入阶段即失败；需构建顺序（先 Bootstrap/BuildIntegration）或提供可解析的本地 targets |
| **F7** 诊断性改成 framework-dependent 后触发单文件约束 | `standard 50311259103`、`allpacks 50311272121`（patch3：把 `ILCompiler_publish`/`crossgen2_publish` 改为 `SelfContained=false`+`UseAppHost=false`，但 `toolAot.targets` 仍设 `PublishSingleFile=true`） | `NETSDK1098`：`Applications published to a single-file are required to use the application host` | probe workaround 与 `toolAot.targets` 默认 `PublishSingleFile=true`（`UseNativeAotForComponents != true` 时）冲突；非真实产品修复点，但说明 `ILCompiler_publish`/`crossgen2_publish` 的输出形态（self-contained vs single-file vs apphost）与 OpenHarmony 需要一起设计 |
| **F8** 诊断性关掉 SelfContained + Trim 后触发裁剪约束 | `standard 50314568899`、`allpacks 50314583708`（patch4：同上 + 全局 `PublishSingleFile=false`，但 `PublishTrimmed` 仍为 true） | `NETSDK1102`：`Optimizing assemblies for size is not supported for the selected publish configuration. Please ensure that you are publishing a self-contained app.`（`ILCompiler_publish.csproj`） | 属 probe workaround 形态冲突，不应误判为 NativeAOT 平台根因；后续 patch4b（run `50318120183` / `50318135261`）再加 `PublishTrimmed=false` 后仍回到 **F5 `NETSDK1112`**，确认该 runtime pack bootstrap 缺口是更底层的阻塞 |

### 4.3 值得记录的正向/中间结果

- 多个 run 日志显示 `nativeaot/Runtime` 的 CMake 构建已经推进到 **2865 个 ninja target**（含 `Runtime.WorkstationGC`、`Runtime.ServerGC`、`ExceptionHandling.S` 等），说明 OpenHarmony arm64 的 NativeAOT native runtime 编译自身没有在这些 run 中报错。
- `ILCompiler_inbuild` 在 bootstrap 路径下同次构建中成功完成发布到 `artifacts/bin/coreclr/openharmony.arm64.Release/x64/ilc/`，`crossgen2_inbuild` 也完成发布；`ILCompiler.Build.Tasks` 产物亦已生成。
- `standard`/`allpacks` 的 restore-only 探针在两个 workaround 下均成功，说明阻塞不在 NuGet 依赖下载/网络，而在 apphost、RID 运行包与 target tool 输出/求值形态。
- 以上全部是 fork-only 探针/诊断分支的临时提交，**未修改任何上游或 dev 分支源码**；主工作区只新增了计划文档和本审计文档。

### 4.4 仍需在下一步探针中到达的层

截至 14:54 UTC，最新补丁变体 `50318120183` / `50318135261` 也均失败于 **F5 NETSDK1112**，尚未进入包组装/运行包阶段。当前所有变体都还没走到（被 F1–F8 挡住）：

- `ILCompiler_publish` 产出通过后，`nativeaot-packages.proj` 的 `Microsoft.DotNet.ILCompiler` 及 `runtime.*.Microsoft.DotNet.ILCompiler` 包组装（含 `OPENHARMONY_CXXRUNTIME_DIR`、host ilc、nupkg 内容）；
- `Microsoft.NETCore.App.Runtime.NativeAOT.openharmony-arm64`（allpacks 的 runtime pack）；
- `compile-native.proj` 的 `mscordaccore_universal` NativeAOT Publish（注意：该 proj 位于 `tools.cdac` subset，`clr+libs+packs` 不包含，需单独跑 `tools.cdac` 探针）；
- `Microsoft.NETCore.App.Crossgen2.props` 的 `NativeAotSupported=true` 打包分支；
- `ILCompiler.Trimming.Tests`、SDK/aspnetcore/MAUI 的端到端构建。

### 4.5 标准 `--bootstrap` 复核与推进分支结果（2026-12-18 晚）

根据上游 `docs/workflow/building/coreclr/cross-building.md` 的 community RID bootstrap 流程，fork 新建推进分支 `springmin/runtime-ohos:fix/nativeaot-gate-p0`（基于 `feature/openharmony` `fc1ffb899a9`；当前 commit `e9a6cd3981e1d9cc84f59417b604065487ccfcbf`），完成以下源码修复并用标准 `--bootstrap` 流程重跑：

- `eng/targetingpacks.targets`：Update 已有 SDK `KnownILCompilerPack` / `KnownCrossgen2Pack` / `KnownRuntimePack`(NativeAOT) 的 OpenHarmony RIDs；
- `eng/Subsets.props`：移除 `UseNativeAotForComponents` 的 `TargetsOpenHarmony` 排除；将 `Subsets.props:47` 的交叉 OS 判断改为比较 `$(BuildArchitecture)` / `$(TargetArchitecture)`；bootstrap 子集加入 `BuildIntegration.proj` 与 `cdac-build-tool.csproj`；
- `eng/liveBuilds.targets` + `Build.proj` + `eng/toolAot.targets`：bootstrap 布局新增并优先 import `artifacts/bootstrap/<rid>/build/Microsoft.DotNet.ILCompiler.SingleEntry.targets`；
- `eng/toolAot.targets` + `Microsoft.NETCore.Native.Unix.targets`：OpenHarmony component AOT 使用 `OHOS_NDK_HOME/native/llvm/bin/clang` + `native/sysroot`，并补跨 OS 同 arch 的 `CrossCompileArch`/`TargetTriple`；
- workflow `.github/workflows/ohos-nativeaot-gate-probe.yml` 改为标准 `--bootstrap`（不再手工 seed ref/host、不再全局 `UseBootstrapLayout=true`；Linux runner 使用默认 static-graph restore）。

| Run | Variant / 分支 commit | 结果 | 关键证据 |
|---|---:|---|---|
| `50324236683` | `standard` / `e1a8541d`（去掉 `RestoreUseStaticGraphEvaluation=false` 前的第一轮） | FAIL（bootstrap restore/build） | **F9**：bootstrap subset 中 `cdac-build-tool` 未 restore（`artifacts/obj/coreclr/cdac-build-tool/project.assets.json` not found）；因关闭 static-graph restore 时 `runtime.proj` 的 `AdditionalProperties` 未在 restore 阶段展开 `HasCdacBuildTool`。已在 bootstrap 子集显式加入 `cdac-build-tool.csproj` 并改回默认 static-graph restore |
| `50324257787` | `allpacks` / 同上 | FAIL | 同 F9 |
| `50324277023` | `components` / 同上 | FAIL | 同 F9 |
| **`50325711739`** | **`standard`** / `e1a8541d`（第一轮标准 bootstrap 修复后） | **SUCCESS** | bootstrap phase 14m06s、product phase 22m05s，0 warnings / 0 errors；产出 `Microsoft.DotNet.ILCompiler`、`runtime.openharmony-arm64.Microsoft.DotNet.ILCompiler`、`Microsoft.NETCore.App.Ref/Runtime/Host.openharmony-arm64`、`Microsoft.NETCore.App.Crossgen2.openharmony-arm64` 等 |
| **`50325726576`** | **`allpacks`** / `e1a8541d` | **SUCCESS** | bootstrap 14m20s、product 22m45s，0 warnings / 0 errors；额外产出 `runtime.linux-x64.Microsoft.DotNet.ILCompiler`（host ilc）、`Microsoft.NETCore.App.Crossgen2.linux-x64`、**`Microsoft.NETCore.App.Runtime.NativeAOT.openharmony-arm64`** |
| `50325744088` | `components` / `e1a8541d` | FAIL | **F10**：bootstrap/restore/ILCompiler_inbuild 通过，但在 `ILCompiler_publish` 的 NativeAOT publish 链接阶段选用了 host `/usr/local/sbin/clang-23`，既没有 OHOS sysroot 也没有 OHOS crt/libs：`Scrt1.o`/`crti.o`/`crtbeginS.o`/`libclang_rt.builtins.a`/`-ldl`/`-lrt`/`-lm`/`-l:libunwind.a`/`-lc` missing。已在 `e9a6cd39` 修复（OpenHarmony 禁用 common host compiler locator，默认 NDK clang + sysroot，补齐跨 OS 同 arch triple），重跑 `50334742111`（pending） |
| **`50334742111`** | **`components`** / `e9a6cd39`（F10 修复后） | **SUCCESS** | bootstrap phase 9m17s、product phase 21m58s，0 warnings / 0 errors；`ILCompiler_publish` 以 OpenHarmony NDK clang/sysroot 成功完成 NativeAOT publish，三变体（standard/allpacks/components）全部通过标准 `--bootstrap` 流程 |

**第五轮扩展探针（2026-12-18 16:10 UTC 起）：**

- `50335009901`（`standard` + subset `clr+libs+packs+tools.cdac`，`NativeAotSupported=true`）到达 `mscordaccore_universal` 的 NativeAOT Publish，但失败于 **F11**：`Microsoft.NETCore.Native.Publish.targets(135,5): error : The PrivateSdkAssemblies ItemGroup is required for _ComputeAssembliesToCompileToNative`。
  - 根因：`UseNativeAotForComponents=false` 的标准 bootstrap 只构建 `clr.runtime+clr.corelib` 与 `libs.sfx`，`Build.proj` 的 `AotSdkFile` 也仅在 `UseNativeAotForComponents=true` 时复制 `CoreCLRAotSdkDir`，导致 bootstrap 布局 `aotsdk/` 为空；产品构建中的 `compile-native.proj` 使用 `UseBootstrapLayout=true` 的 `IlcSdkPath=$(BootstrapAotSdkDir)/` 时找不到任何 `*.dll`，`PrivateSdkAssemblies` 为空。
  - 修复（commit `73517c836bb7`）：当 `NativeAotSupported == true` 时 bootstrap 子集始终包含 `clr.nativeaotlibs+clr.nativeaotruntime`（`UseNativeAotForComponents=true` 额外 + `libs.native`），且 `Build.proj` 在 `UseNativeAotForComponents=true or NativeAotSupported=true` 时复制 `CoreCLRAotSdkDir` 到 bootstrap `aotsdk/`。
  - 重跑：`50340113405` 通过了 F11（进入 `mscordaccore_universal` 的 NativeAOT link，并正确使用 NDK clang/sysroot），但失败于 **F12**：bootstrap runtime pack 的 `runtimes/openharmony-arm64/native/` 缺少 `libSystem.Native.a`、`libSystem.IO.Compression.Native.a`、`libSystem.Security.Cryptography.Native.OpenSsl.a`。
  - F12 根因：标准路径 bootstrap 子集没有 `libs.native`（只有 `UseNativeAotForComponents=true` 才加 `libs.native`），而 NativeAOT component 链接需要 bootstrap runtime pack 的 native 静态库。修复（commit `a73f328715c1`）：`NativeAotSupported=true` 时 bootstrap 子集包含 `clr.nativeaotlibs+clr.nativeaotruntime+libs.native`；重跑 `50344574727`（pending）。
- `50335432547`（`allpacks` + workflow 包内容/宿主 ilc 冒烟检查，commit `e9a6cd39` 源码，pending）：用于验证已产出 `Microsoft.DotNet.ILCompiler`/`runtime.*.Microsoft.DotNet.ILCompiler`/`Microsoft.NETCore.App.Runtime.NativeAOT.*` 的 nupkg 内文件布局、ELF 架构和 host ilc 可执行性。注意其源码尚未含 commit `73517c83` 的 bootstrap aotsdk 修复（只改标准路径 bootstrap 内容，不影响产物定义，但最终验收需在最新分支重跑）。
- `50341594539`（`standard` + subset `clr+libs+packs+clr.toolstests`，commit `73517c83`）：**SUCCESS**（bootstrap 11m20s + product 16m11s，0 warnings / 0 errors）。`ILCompiler.Trimming.Tests` 进入构建图并成功产出 `artifacts/bin/ILCompiler.Trimming.Tests/arm64/Release/ILCompiler.Trimming.Tests.dll`；F11 的 bootstrap aotsdk 修复未回归 standard 路径；`Microsoft.NETCore.App.Crossgen2` 打包也继续成功。

**包内容/宿主 ilc 验证（`50343273945`，allpacks + commit `73517c83`/workflow 包检查）：**

- **SUCCESS**（bootstrap + product 30m36s，0 warnings/0 errors）：
  - `Microsoft.DotNet.ILCompiler.12.0.0-dev.nupkg`（73,072 B）含 `build/Microsoft.DotNet.ILCompiler.SingleEntry.targets` 与 `runtime.json`；
  - `runtime.linux-x64.Microsoft.DotNet.ILCompiler.12.0.0-dev.nupkg`（9,690,345 B）：`tools/ilc` 为 x86-64 ELF（machine 62，18,457,936 B），**host ilc `--version` 在 runner 上实际运行 `rc=0`，输出 `12.0.0-dev`**（host ilc pack 可执行性已实证）；
  - `runtime.openharmony-arm64.Microsoft.DotNet.ILCompiler.12.0.0-dev.nupkg`（21,628,168 B）：`tools/ilc` 为 aarch64 ELF（machine 183，15,973,882 B）；
  - `Microsoft.NETCore.App.Runtime.NativeAOT.openharmony-arm64.12.0.0-dev.nupkg`（33,386,430 B）：含 `data/RuntimeList.xml` 与 `runtimes/openharmony-arm64/lib/net12.0/*` 等；
  - `Microsoft.NETCore.App.Crossgen2.openharmony-arm64`（20,954,141 B）、`Crossgen2.linux-x64`（9,016,477 B）也产出。
- 该次包检查脚本只打印了前 100 个匹配项，native 静态库列表被大量托管 dll 条目截断；已增强脚本（解析 `runtime.json` 中 `openharmony-arm64` 条目、单独列出 `runtimes/openharmony-arm64/native/` 与 `tools/native/src/`）并在最新 commit（含 F12 `libs.native` bootstrap 修复）上重跑 `50349409561`（pending）做最终确认。

- `50344574727`（`tools.cdac` + F12 `libs.native` bootstrap 修复后，commit `a73f3287`）：**SUCCESS**（bootstrap 15m26s + product 22m18s，0 warnings / 0 errors）。`mscordaccore_universal` 成功完成 NativeAOT Publish 并产出 `artifacts/bin/mscordaccore_universal/Release/openharmony-arm64/publish/`；F11/F12 均已闭环，`compile-native.proj`/cDAC 的隐藏 consumer 已验证。

- **`50349409561`（最新 commit `a73f3287` + 增强包检查，allpacks）**：**SUCCESS**（bootstrap 10m11s + product 13m58s，0 warnings / 0 errors）：
  - `Microsoft.DotNet.ILCompiler.12.0.0-dev.nupkg` 的 `runtime.json` 明确包含 `runtime.json has openharmony-arm64: True {'#import': [], 'Microsoft.DotNet.ILCompiler': {'runtime.openharmony-arm64.Microsoft.DotNet.ILCompiler': '[12.0.0-dev, )'}}`；
  - `runtime.linux-x64.Microsoft.DotNet.ILCompiler` 的 `tools/ilc` 为 x86-64 ELF（machine 62，18,457,936 B），实际运行 `--version` 返回 `rc=0` / `12.0.0-dev`；
  - `runtime.openharmony-arm64.Microsoft.DotNet.ILCompiler` 的 `tools/ilc` 为 aarch64 ELF（machine 183，15,975,766 B）；包体 28,248,276 B；
  - `Microsoft.NETCore.App.Runtime.NativeAOT.openharmony-arm64`（33,386,563 B）含 `data/RuntimeList.xml` 与 **37 个 native 文件**：`System.Private.CoreLib.dll` 等 NativeAOT 托管程序集、`libRuntime.{ServerGC,WorkstationGC,Vxsort*,...}.a`、`libSystem.Globalization.Native.a/.so`、`libSystem.Native.a/.so`、`libSystem.IO.Compression.Native.a/.so`、`libSystem.Security.Cryptography.Native.OpenSsl.a/.so`、`libaotminipal.a`、`libbootstrapper*.o`、`libz.a`/`libzstd.a`/`libbrotli*.a` 等。

**对前轮审计结论的修正/确认：**

- 前轮 F1/F4/F5 主要由“手工 seed `UseBootstrapLayout` 且缺 runtime pack/lib 目录、全局 `UseBootstrapLayout=true` 污染 `ILLink.Tasks` runtimeconfig”触发；改走标准 `--bootstrap` 后 F1/F4/F5 均不再复现，说明它们是**探针前提不完整**而不是 OpenHarmony 额外平台 bug（但 F5 的 bootstrap runtime pack 需求本身是真实的，由 `--bootstrap` 的 `libs.sfx+libs.pretest` 产出的 `lib`/`RuntimeList.xml` 满足）。
- F2/F6/F9/F10 是确定的上游/fork 源码或构建流程缺口，已由 `fix/nativeaot-gate-p0` 修复；其中 F9 也解释了在 HarmonyOS 等必须关闭 static-graph restore 的 host 上为何 bootstrap 会失败。
- `standard`/`allpacks`/`components`、`tools.cdac`、`clr.toolstests` 与包内容验证均已通过；仍未验证的项：同 arch 交叉/arm64 host 路径（`UseNativeAotForComponents` 自动 true 的 platform 组合）、消费标准 build 产出的 packs 的 clean `dotnet publish -p:PublishAot=true`、设备侧 split/非裁剪 ilc 输出形态与 `libc++_shared`/C++ runtime 确定性注入、静态 OpenSSL workload 收口、下游 sdk/aspnetcore/maui gate 与 API 20/26 真机矩阵。

---

## 5. 优先级建议（按“删 gate 前必须完成”排序）

### P0 — 阻断标准 runtime 构建（不先修就无法验证 gate removal）

1. **修独立 OpenHarmony RID 的 runtime pack bootstrap（F5）**：clean `clr+libs+packs` 在 `ILCompiler_publish` 前没有 `Microsoft.NETCore.App.Runtime.openharmony-arm64` 可用，导致 `NETSDK1112`；需要在标准构建中提供两阶段 bootstrap/runtime pack seed，或修正 `UseBootstrapLayout` local runtime pack 的解析时序，使 clean build 不依赖手工 `build-ohos-all` 旧 alias 逻辑。
2. **统一 apphost/self-contained target tool 策略（F1/F3/F7/F8）**：不能依赖全局 `UseAppHost=false`（触发 `NETSDK1067`）或把目标工具随意改成 framework-dependent（触发 `NETSDK1098`/`NETSDK1102`）；应明确 `ILCompiler_publish`/`crossgen2_publish`/`ilasm` 等工具哪些是 host 工具、哪些是 target 工具，并用正确的 bootstrap apphost/输出形态（或显式 per-project 属性）解决，不引入平台特例到无关项目。
3. **修 `KnownILCompilerPack`/`KnownCrossgen2Pack`/`KnownRuntimePack` 的既有条目更新（F2）**：`eng/targetingpacks.targets` 对 SDK 已有 item 缺少 `Update`；`UseNativeAotForComponents=true` 会直接 `NETSDK1203`。需要同时验证 `KnownRuntimePack` NativeAOT RIDs，避免修完 ILCompiler 又落到 runtime pack。
4. **修 `UseNativeAotForComponents=true` 下 `BuildIntegration` 求值顺序（F6）**：`ILCompilerTargetsPath` 在项目 import 时引用尚未生成的 `artifacts/bin/coreclr/openharmony.arm64.Release/build/Microsoft.DotNet.ILCompiler.SingleEntry.targets`；需要先 bootstrap BuildIntegration 或避免在 restore/evaluation 阶段依赖未生成的导入文件。
5. **处理 `ProductVersion` 与 prerelease SDK runtime 的 bootstrap band 对齐（F4）**：探针通过 seeded `.dotnet/shared/Microsoft.NETCore.App/12.0.0` 解决；标准构建/CI 需要自动化等价步骤（`build-ohos-all.sh` 已有类似逻辑），否则 `ILLink.Tasks` 等 bootstrap 工具会随机失败。

### P1 — gate removal 前必须完成的仓级与分发工作

6. **runtime pack/ILCompiler 包产物与 feed（延续 F5 之后）**：修复 bootstrap 后继续跑到 `nativeaot-packages.proj`、allpacks 的 NativeAOT runtime pack、`compile-native` cDAC 与 `Crossgen2` 打包分支；确认 `Microsoft.NETCore.App.Runtime.NativeAOT.openharmony-arm64`、`runtime.openharmony-arm64.Microsoft.DotNet.ILCompiler`、host ILCompiler 的包名/布局/内容（含 `OPENHARMONY_CXXRUNTIME_DIR` 与 C++ runtime 依赖）并发布到约定 feed。
7. **移除 `eng/Subsets.props:48` 的 `TargetsOpenHarmony` 排除**：当前即使 `/p:NativeAotSupported=true`，`UseNativeAotForComponents` 仍为空；必须单独启用并验证 NativeAOT-for-components/Bootstrap 路径，而不是只修 `KnownILCompilerPack` 表面错误。
8. **共享 props / 分支同步与仓库 gate**：
   - dev 分支 props 移除 OpenHarmony 前，先同步 `#17907`/Arcade 口径；`release/ohos-11.0.1` 的旧 props（当前返回 true）不能与 dev/11.0.2 行为相反；
   - sdk：`sdk.slnx` 的 `dotnet-aot` restore 风险 + `_DotnetAotTargetOSSupported` 决策；`eng/ohos-install/build/build-ohos-all.sh` 的 `-p:NativeAotSupported=false` 删除；
   - aspnetcore：删除 `Directory.Build.props` 与 `build-openharmony.sh` 两处 false 后验证 bundled tools 的 `openharmony-x64`/`arm64` AOT 发布与 E2E test assets；
   - MAUI：删除 `Directory.Build.props` false 后跑 `Controls.TestCases.HostApp` AOT publish/IL gate；
   - `PackageRids.props` 的 OpenHarmony `IsOfficial=false` / `RestoreBuildRID` 排除策略与 feed/`runtime.json` 设计。

### P2 — 收口与长期清理

9. 补齐 `ILCompiler.Trimming.Tests`、SDK/aspnetcore/MAUI 与真机 API 20/26 AOT 矩阵；确认 `#139497`/`#139498` 合入后删除 fork 临时 hook/脚本；最后才删除 Arcade unsupported 条件并同步所有 vendored props。
10. 文档/CI 守卫：把本次临时探针的 bootstrap 前提（runtime band alias、ref/host seed、runtime pack 策略）固化到正式构建脚本/CI，而不是留给一次性 workflow；禁止再引入 OpenHarmony 专用 `NativeAotSupported=false` 覆盖。

---

## 6. 复现命令摘要（临时 fixture 与 CI 分支）

- 属性矩阵 fixture：`/tmp/opencode/ohos-nativeaot-probe/props-any.proj`、`run-1101.proj`
- Runtime 子集图 fixture：`/tmp/opencode/ohos-nativeaot-probe/subsets.proj`
- PackageRID fixture：`/tmp/opencode/ohos-nativeaot-probe/package-rids.proj`
- 实际 `build.sh` 探针日志：`/tmp/opencode/ohos-nativeaot-probe/buildsh-probe.log`
- GitHub workflow 分支：`ci/nativeaot-gate-probe`（基础）、`ci/nativeaot-gate-probe-patch1`（KnownILCompilerPack update）、`-patch2`（BuildIntegration seed）、`-patch3`（SelfContained=false 诊断）、`-patch4`（SelfContained=false/PublishSingleFile=false 诊断）；run ID 见 §4。
- 所有 probe 输出保留在 `/tmp/opencode/ohos-nativeaot-probe/` 与 `/tmp/opencode/probe-artifacts/`；主工作区源码未修改，仅新增文档。

## 6.1 2026-12-18/19 推进记录（P1 与下游）

- runtime `fix/nativeaot-gate-p0` 已落地并验证：
  - P1-1：`eng/toolAot.targets`、`ILCompiler_{publish,inbuild}.csproj`、`crossgen2_{publish,inbuild}.csproj` 对 OpenHarmony CoreCLR 工具启用 split publish + `PublishTrimmed=false`（保留 `UseNativeAotForComponents=true` 的 NativeAOT publish 路径）；`AotCompilerCommon.props` 从 `OHOS_NDK_HOME` 确定性注入 `libc++_shared.so`；删除 `OPENHARMONY_CXXRUNTIME_DIR` 的 `libstdc++/libgcc_s` 注入。
  - P1-2：probe workflow 增加包内容/ELF NEEDED 校验与 clean local-feed consumer E2E；run `50403733364` 首次跑通 build/pack/包校验（失败在 harness 的 RID graph/ILLink 版本），修正后 run `50408930780` 全部 **SUCCESS**：`restore_rc=0/publish_rc=0`，0 warnings/0 errors；consumer 产出 aarch64 ELF `hello`（1,388,872 B），`NEEDED` 仅 `libc.so`，使用 NDK clang `--target=aarch64-linux-ohos` 链接 runtime pack 静态库；上传 feed artifact `ohos-nativeaot-runtime-feed-allpacks`（216,835,937 B，id `17277428662`）。
  - P1-3：新增 arm64 host probe workflow，run `50405117997` 在 `ubuntu-24.04-arm` **SUCCESS**：arm64 SDK 安装成功；`PROBE host=linux hostArch=arm64 buildArch=arm64 targetOS=openharmony targetArch=arm64 cross=true nativeAotSupported=true crossOS=true useNativeAotForComponents=true bootstrapSubsets=host.native+libs.sfx+libs.pretest+clr.nativeaotlibs+clr.nativeaotruntime+libs.native`；cross-target props `CppCompilerAndLinker=.../native/llvm/bin/clang`、`SysRoot=.../native/sysroot`、`LinkerFlavor=lld`、`CrossCompileArch=aarch64`、`CrossCompileAbi=ohos`、`TargetTriple=aarch64-linux-ohos`。OpenHarmony SDK 只带 `native-linux-x64-*.zip`，arm64 host 全量 native 编译仍受限，需显式缩小声明。
- 下游 fork 分支（待 runtime 12.0 feed 后做完整 E2E）：
  - aspnetcore `d0dd8796`: 删除根 `NativeAotSupported=false` 与脚本参数；
  - maui `d29b19af`: 删除 OpenHarmony `NativeAotSupported=false`，简化 HostApp 条件；
  - sdk `36e624cd`: 删除 aspnetcore stage `-p:NativeAotSupported=false` 并更新 dotnet-aot 注释；`test-sdk-arch-check.sh` 21/21 通过。vendored Arcade props 仍待最终移除 PR。

