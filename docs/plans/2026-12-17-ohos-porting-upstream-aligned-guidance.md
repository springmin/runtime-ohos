# OpenHarmony/.NET 移植补充建议：长期可维护、尽可能上游化

**日期：** 2026-12-17
**适用对象：** OpenHarmony 上的 .NET runtime / SDK / workload / MAUI 移植团队
**依据：**
- `dotnet-harmonyos`（`Sources/dotnet-harmonyos`，workload/HAR/host 参考实现）
- 本地 `runtime-ohos` / `sdk-ohos` / `ohos-workload` 当前状态
- 上游评审结论与仓内规则：`2026-09-23-ohos-pr-review-compliance.md`、
  `scans/2026-10-14/review-lessons.md`、`2026-11-09-ohos-upstream-workload-strategy.md`、
  `2026-12-11-ohos-upstream-first-cleanup.md`、`2026-12-11-ohos-upstream-sync-audit.md`

**核心原则：** 即使某项能力最终因为产品/发布原因留在 fork，也必须按上游的命名、边界、代码风格、测试与评审标准实现；能放 workload 的平台能力不进入 runtime/sdk 通用代码；上游已合并的方案不保留本地绕过。

---

## 1. 仓库边界与上游归属

| 仓库/层 | 应承载的内容 | 不应承载的内容 |
|---|---|---|
| `runtime-ohos`（`dotnet/runtime` fork） | 通用 runtime 平台使能：RID graph、CoreCLR/Mono 之外的运行时构建、PAL/native libs、NativeAOT 构建集成、runtime pack 布局、通用 BCL 平台适配 | OpenHarmony 专属发行/签名/沙箱策略、应用 TFM、HAP 打包、应用模板、设备部署脚本 |
| `sdk-ohos`（`dotnet/sdk` fork） | 通用 SDK enablement：RID graph 镜像、crossgen2 target OS 映射、通用 build enablement、SDK 自身构建与发版 | 应用签名、HAP 打包、沙箱默认值、平台专属 workload targets（按 marcpopMSFT 评审口径，平台专属部分留 fork/workload；`#56735/#56760/#56761` 已关闭） |
| `ohos-workload`（平台层） | OpenHarmony TFM、Sdk/Ref/Runtime packs、KnownFrameworkReference/KnownRuntimePack、HAP 打包/签名、host/NAPI、模板、sandbox/env 默认值、ICU 资产搬运、设备测试/部署 target、WorkloadDependencies | 通用 runtime/sdk 修复的替代品（通用问题应回到 runtime/sdk） |
| SDK build/sign 流程（`sdk-ohos/eng/ohos-install` 等） | 构建 OpenHarmony host 上的 SDK、SDK tarball selfsign、发布与校验 | 应用侧 HAP 分发签名、应用 sandbox 默认值 |
| `aspnetcore-ohos` / `maui-ohos` | 各自上游通用适配；MAUI 平台切片与 API review | 与各自上游职责无关的平台发行/签名逻辑 |

**分层判断顺序：** 先问“这是不是通用平台能力？”是 → runtime/sdk/aspnetcore 小 PR；否 → `ohos-workload`。不要在通用仓库里加 `if openharmony` 来绕过 workload 该做的事。

---

## 2. 上游评审已明确的硬规则（必须遵守）

这些规则来自 `#132953/#132827/#135321/#134670`、`arcade#17608` 及 SDK/Arcade 评审，是提交前自审的硬门槛：

1. **平台命名统一为 `OpenHarmony` / `openharmony`**
   - 禁止用 `hmos`、`HarmonyOS` 作为平台标识。
   - 标识符：native `TARGET_OPENHARMONY`，MSBuild `TargetsOpenHarmony`，C# `IsOpenHarmony()`。
   - `ohos` 只允许出现在 NDK/工具链契约字面量（如 `ohos.toolchain.cmake`、`aarch64-linux-ohos`、`OHOS_ARCH`），且用一句短语注释说明是 toolchain contract。
2. **RID 规则**
   - RID 独立：`openharmony` / `openharmony-<arch>`，**不 `#import linux-musl`**；顶层写 `"#import": ["any"]`。
   - `runtime.json` 冻结，只改 `PortableRuntimeIdentifierGraph.json`；`runtime-ohos`、`sdk-ohos`、`ohos-workload` 中该图必须逐字节一致（由同步脚本生成，禁止手改副本）。
   - RID/包层不假装 Linux；C/C++ 编译层的 linux+musl 映射保持本地可复审决定并写短注释。
3. **不引入 Mono 依赖**
   - 上游评审口径：**不新增 Mono 依赖（Mono 将弃）；OpenHarmony subsets 假定 CoreCLR-only**（jkotas，#132953-3）。
   - 不要为 OpenHarmony 移植 MonoVM/JIT/Interpreter/AOT，也不要恢复 `MonoSupported=true` 的 OpenHarmony 路径。华为 workload 的 Mono 方案仅作参考，不代表上游接受；若产品坚持，必须明确标记为 fork/workload-only 实验，不进入上游子集和上游 PR。
4. **NativeAOT 方向已接受，但需按标准链路接线**
   - jkotas 在 `dotnet/sdk#56733` 追问“为什么 OpenHarmony 不启用 NativeAOT”；当前 `NativeAotSupported=false` 只是 ILCompiler/NativeAOT runtime pack 未发布（`dotnet/runtime#137243`）期间的临时 gate，不是平台不支持。
   - 相关 Arcade 检查（`#17723`/`#17907`）跟随上游同步，不保留重复的本地硬编码；属临时 gate 的要有退出条件与 issue 链接。
5. **平台专属的 distribution/signing/sandbox/defaults 不下推上游**
   - marcpopMSFT / SDK 评审口径：OpenHarmony 专属发行、签名、沙箱、环境默认值、HAP 打包全部留 fork/workload；`sdk#56732/#56733` 只保留通用 RID graph / crossgen2 mapping / build enablement。
   - 我们接受：`runtime-ohos` / `sdk-ohos` 中的 OpenHarmony 专属修复如果上游不接受，应迁到 workload 或明确作为 fork-only 并记录退出条件。
6. **平台判定与公共 API**
   - 使用 `OperatingSystem.IsOSPlatform("openharmony")` / `OSPlatformName`，禁止硬编码 RID 字符串比较（akoeplinger）。
   - 未获 API 批准前不新增公共 API（如 `OperatingSystem.IsOpenHarmony()` 需 api-proposal；当前保持 internal 或走 `IsOSPlatform("openharmony")`）。
   - 需要避免 CA1418 时使用 `<SupportedPlatform Include="openharmony" />` item，不要用 `NoWarn` 无差别压制。
   - Linux alias（`IsOSPlatform("Linux")` 为 true）是设备上 MSBuild/工具链需要的 fork 决策；在上游公开平台身份落地前保留并写短注释，后续再评估是否由平台 TFM/SupportedPlatform 取代。
7. **代码与注释纪律**
   - 只动 OpenHarmony，不顺手改 Android/其他平台；不删除无关内容。
   - 注释只写“做什么/为什么”；禁止日期、实验室记录、历史叙事、fork 故事和冗长解释。
   - 不新增 `NoWarn` / `#pragma warning disable` 压制；确需抑制时必须带明确退出条件（如中性 TFM 期间的 CA1416）。
   - 不手改生成文件；不新增 `COMPlus_`，统一 `DOTNET_` 前缀；不引入绝对路径/本机路径。
   - 优先跟随既有平台先例（FreeBSD/Haiku/Android/iOS），能不引入专用机制就不引入。
8. **依赖上游代码流，不重复绕过**
   - GSSAPI：采用已合并的 `#136194` 跳过方案，不保留 `pal_gssapi_ohos_stub.c`（11.0.2 如仍保留须记录为 servicing 例外与退出条件）。
   - SignalR/Kestrel：使用上游 `#70737` codeflow 结果，不保留临时 VMR port。
   - 定期用 merge-base/three-dot diff 核对上游提交包含关系；本地分支缺少上游提交时先同步，不写 shim 绕开。
   - OpenSSL/X.509/TLS 等安全相关 fork 改动（静态 OpenSSL、opt-in 平台 X.509、`PalTls`）保留时必须记录上游提案/退出条件，不新增 fork 私有公共 ABI（如 `OH_TlsClient_*`）。

---

## 3. 补充工作项（按优先级）

### P0-1 Host 运行时契约：环境变量与 `APP_CONTEXT_BASE_DIRECTORY`

**目标：** 让 HAP 中的托管进程满足上游 CoreLib/host 契约；不靠 BCL 侧硬编码路径。

**落点：**
- **主改 `ohos-workload`**
  - `src/OpenHarmonyHost/openharmony_host.c`、`host_napi.cpp`：
    - 在启动 hostfxr/coreclr/NativeAOT 之前设置并校验：
      `HOME = context.filesDir`、`TMPDIR = context.tempDir`、
      `XDG_DATA_HOME = filesDir/.local/share`、
      `XDG_CONFIG_HOME = filesDir/.config`、
      `XDG_CACHE_HOME = context.cacheDir`；
      `LANG` 来自 `resourceManager.getConfigurationSync().locale`（无法取得时显式失败或设明确默认，不静默空值）。
    - NativeAOT / 共享库路线：在调用用户入口前写入
      `AppContext.SetData("APP_CONTEXT_BASE_DIRECTORY", baseDir)`；无法由 C++ 直接调用时，由 workload 生成托管入口 wrapper / 公共 module initializer，并确保 trim/AOT 保留（`[DynamicDependency]` 或显式 root，不依赖反射巧合）。
    - 校验 `RUNTIME_IDENTIFIER` 与 resource search roots（`PLATFORM_RESOURCE_ROOTS`、`NATIVE_DLL_SEARCH_DIRECTORIES`）在走 hostfxr 与不走 hostfxr 路径上一致。
  - `packs/Microsoft.OpenHarmony.Sdk/<ver>/templates/ets/entryability/EntryAbility.ets`（及 `.ui.ets`）：
    从 Ability/Application context 取上述路径与 locale，传给 host；改完必须重新生成预编译 ABC（`scripts/build-arkts-shell.sh`）并更新 pack。
  - `test/hello-web/`、`test/maui-platform-verify/`：删除仅测试侧用 `ResolveAppDir()` 绕过 `/system/bin` 的做法，改为断言真实行为。
- **可选联动 `runtime-ohos`**
  - 只有在无法由 host/ArkTS 注入时，才在 `AppContext.AnyOS.cs` / `Environment.GetFolderPathCore.Unix.cs` 增加最小 OpenHarmony fallback；优先避免 BCL 平台硬编码（符合上游 Android app-host 模型）。
- **不涉及：** `sdk-ohos`（CLI 的 `TMPDIR` 由 shell/安装脚本处理）、`aspnetcore-ohos`、`maui-ohos` 代码（仅回归）。

**验收：**
- JIT（允许 ACL 的环境）/NativeAOT 下，`AppContext.BaseDirectory` 指向 payload 目录，而不是 `/system/bin` 或 `/tmp`。
- `Path.GetTempPath()` 可写；`Environment.GetFolderPath(UserProfile/LocalApplicationData/ApplicationData)` 指向沙箱可写目录；默认 culture 与设备 locale 一致或显式按配置。
- 测试覆盖 NativeAOT 共享库入口与 hostfxr 入口两条路径。

---

### P0-2 NativeAOT 标准接线（不含 Mono）

**目标：** 使用上游 SDK/runtime 的标准属性、KnownRuntimePack 和链接机制，消除“每次 publish 必须手传一堆 -p”和 workload 侧改写链接器的做法。

**落点：**
- **主改 `ohos-workload`**
  - `OpenHarmony.PlatformItems.targets` / 新增 NativeAOT props+targets：
    - 默认 `PublishAotUsingRuntimePack=true`、`UseNativeAOTRuntime=true`；
    - 应用项目默认 `NativeLib=Shared`、`CustomNativeMain=false`，并校验冲突（共享库应用禁止 CLR Main split-init）；
    - 在 `BeforeTargets="ProcessFrameworkReferences"` 更新
      `FrameworkReference Update="Microsoft.NETCore.App" RuntimePackLabels="NativeAOT"`，覆盖 restore/clean/publish 全阶段（不能只在 publish 生效）；
    - 未知/非法属性组合提前报错，错误信息给出可操作修复。
  - `OpenHarmony.Hap.targets`：
    - 移除/收敛 `_OpenHarmonyPrepareStaticOpenSsl` 对 `LinkerArg` 的直接改写；
    - 改用上游 `StaticOpenSslLinking=true` 语义，把 `libssl.a`/`libcrypto.a`/`libSystem.Security.Cryptography.Native.OpenSsl.a` 通过 runtime pack/aotsdk 的标准位置或 `StaticSslLibs`/`NativeLibrary` 输入提供；
    - 不得与上游属性冲突（不要保留 `StaticOpenSslLinking=true` 直接报错的二选一逻辑）。
  - `src/Microsoft.OpenHarmony.Tasks/`：如增加校验任务，遵循 netstandard2.0（兼容 Full/Core MSBuild）与错误码/信息规范。
- **联动 `runtime-ohos`**
  - `src/coreclr/nativeaot/BuildIntegration/Microsoft.NETCore.Native.targets`、
    `Microsoft.NETCore.Native.Unix.targets`、
    `Microsoft.DotNet.ILCompiler.SingleEntry.targets`：让 OpenHarmony 的 `NativeLib=Shared`、`CustomNativeMain=false`、`PublishAotUsingRuntimePack` 与静态 OpenSSL 路径正常工作，改动尽量通用（基于目标 OS/ABI 属性，不写 fork-only 文件）。
  - runtime pack / ILCompiler pack 布局：`src/installer/pkg/**`、`eng/ohos-install/build/*`：发布包含正确 native/aotsdk 资产的 pack；完成后跟踪并关闭 `#137243` 的临时 `NativeAotSupported=false` gate。
  - 静态 OpenSSL 归档：`src/native/libs/System.Security.Cryptography.Native/CMakeLists.txt`、`src/native/libs/build-native.sh`、`scripts/build-ohos-aot-static-openssl.sh`：保证上游 `StaticOpenSslLinking` 能拿到 direct archive（非 dlopen shim）。
- **可选联动 `sdk-ohos`**
  - 仅在通用 SDK enablement 内改动（RID/known pack/bundled versions）；不要把平台默认值塞进 SDK fork。

**验收：**
- 全新项目只需 `PublishAot=true`（及必要的 `-r openharmony-arm64`）即可 restore/publish，无需手动 `PublishAotUsingRuntimePack`/`NativeLib`。
- `dotnet clean`、增量 build、`dotnet publish` 使用一致的 NativeAOT runtime pack 选择。
- 真机 NativeAOT 应用启动、`AppContext.BaseDirectory`、静态 OpenSSL/加密、HTTP/TLS 测试通过。
- `StaticOpenSslLinking=true` 不再由 workload 另行改写链接参数；上游 runtime targets 能独立处理。

---

### P0-3 完整 Globalization（System ICU），取消全局 Invariant

**目标：** OpenHarmony 应用默认拥有与其它移动平台一致的完整 culture/排序/时区能力；Invariant 只作为显式 opt-out。

**落点：**
- **主改 `runtime-ohos`**
  - `src/native/libs/System.Globalization.Native/`：
    - 参考上游 Android/Apple 先例，为 OpenHarmony 增加最小平台 ICU 后端（加载设备随系统提供的 `libhmicuuc.z.so` / `libhmicui18n.z.so`，处理 versioned symbol 与 `RTLD_NOLOAD` 语义）；
    - 适配 `pal_icushim.c` / 新增必要的头文件、`CMakeLists.txt`、`configure.cmake`；
    - 设置/读取 `ICU_DATA`，支持从应用沙箱 `files/icu`（或平台可用目录）加载 `icudt*.dat`；
    - 若采用静态 ICU 路线，必须在 `pal_icushim_static.c`/数据封装上完整验证，不能半接入后又静默 fallback invariant。
  - runtime pack/资产：决定 ICU 数据和库的归属（随 runtime pack 或独立 `Microsoft.NETCore.Runtime.ICU.Transport.*` 包），在 `src/installer/pkg/**` / `eng` 中固定版本与校验；记录上游可复用的设计（不要把平台数据文件名硬编码进通用代码，除非是平台分支必需）。
- **联动 `ohos-workload`**
  - 新增 ICU 资产 transport/staging（可参考 `dotnet-harmonyos/src/icu-harmonyos`）：
    - 按 OpenHarmony release/API band 选择数据文件（如 6.0.0.1 → ICU72/`icudt72l.dat`，6.1 → ICU74/`icudt74l.dat`；具体版本以目标设备验证为准）；
    - 校验 ELF class/machine 与 SHA-256，禁止把未校验/错误架构的 `.so` 打进 HAP；
    - 放置：系统 ICU 库放 `libs/<abi>/`（受 HAP 签名覆盖）；数据放 `rawfile` 或 `libs` 按启动方案；启动前解压到 `files/icu` 并导出 `ICU_DATA`；host 预加载 ICU 库后再初始化 `System.Globalization.Native`。
  - `src/OpenHarmonyHost/openharmony_host.c`：去掉“探测 `libicuuc.so` 失败即设置 `DOTNET_SYSTEM_GLOBALIZATION_INVARIANT=1`”的默认行为；仅在显式配置或确实无 ICU 且用户选择 invariant 时启用。
  - 模板/ABC 若涉及 rawfile 解压逻辑，需要重建并刷新 pack。
- **联动 `sdk-ohos`**
  - 删除/收敛全局 invariant 默认：
    - `src/Cli/dotnet/OpenHarmonyEnvironmentDefaults.cs`
    - `src/Layout/redist/redist.csproj` 的 `System.Globalization.Invariant=true`
    - `eng/ohos-install/dotnet-ohos`、安装脚本与文档里的 `DOTNET_SYSTEM_GLOBALIZATION_INVARIANT=1`
  - 若 CLI/工具进程也使用完整 globalization，确保 CLI 安装布局/环境能找到 ICU 库与数据（`eng/ohos-install/**`）。
- **联动环境脚本**
  - `sdk-ohos/eng/ohos-install/build/ohos-ci-env.sh`、`runtime-ohos/eng/docker/openharmony/**`：同步 ICU 构建/头文件/数据版本，保持构建可复现。

**验收：**
- API 20 与 API 26 对应设备均通过 culture/collation/日期/数字/时区测试（JIT/允许 ACL 环境与 NativeAOT 均测）。
- 未设置 invariant 也能启动；错误数据/缺库给出明确诊断，不静默降级为 invariant。
- `dotnet --info` 与 SDK 工具链进程不再因 invariant 默认值掩盖问题。

---

### P1-1 SDK / Workload 规范化（按上游 SDK 模式）

**主改 `ohos-workload`：**

1. **最低 API 版本契约**
   - 校验 `SupportedOSPlatformVersion`、`TargetPlatformVersion`、`OpenHarmonyMinApiVersion` 的一致性，设置 `TargetPlatformMinVersion`；
   - 参考 `dotnet-harmonyos` 的 `_ValidateHarmonyOSMinApiVersion` + `MinimumApiContractTests`：范围、归一化（20 → 20.0）、DesignTimeBuild 同样校验。
2. **Restore / ILLink / NuGet / ProjectReference**
   - 在 `BeforeTargets="ProcessFrameworkReferences"` / restore graph 目标前传播 `RuntimeIdentifierGraphPath`（NuGet 递归 restore 会以 `ExcludeRestorePackageImports=true` 重评估）；
   - 通过 `UndefineProperties` / `GlobalPropertiesToRemove` 隔离 app 运行时属性（`PublishAot`、`SelfContained`、`RuntimeIdentifier` 等），避免污染引用类库项目；
   - NativeAOT 下在 evaluation 阶段无条件发 `PackageDownload Include="Microsoft.NET.ILLink.Tasks"`；restore 阶段不预置 `ILLinkTargetsPath`；按 MSBuild host 选择 `tools/net`（Core）或 `tools/netframework`（Full）任务资产；
   - 按 NuGet 最终目录优先顺序解析 packages root（`RestorePackagesPath` > `NuGetPackageRoot` > `NUGET_PACKAGES` > 用户默认），不要在 restore 期间用旧缓存覆盖新配置；
   - 本地 artifacts fallback 必须发 warning 并提示 pin 版本。
3. **模板与版本元数据**
   - 增加 `kind: template` 的 Template pack 和 `dotnet new` 模板（app/lib/har/test 等）；
   - 按 workload 依赖 schema 整理 `WorkloadDependencies.json`（不要依赖未定义字段）；
   - 用 pack 时生成的 `BundledVersions.targets`（token 替换）替代 `OpenHarmony.PlatformItems.targets` / manifest 中手写版本常量，禁止版本漂移；
   - manifest band 与 SDK feature band 对齐，平台列表/extends 按 workload 规范填写。
4. **构建期校验、Clean/Ownership、可复现**
   - 把 `verify-kit.sh` 可静态判定的 HAP 内容校验前移到 MSBuild task（入口程序集/runtime 文件/payload marker/AOT export/跨 flavor 非法文件/签名布局）；
   - 生成到用户工程或 pack 内文件要有 ownership manifest + 内容 hash，`clean` 只撤销 SDK 自己且未被修改的文件；
   - 所有打包输出保持确定性排序/时间戳/压缩参数（已有 deterministic zip 要继续保持）。
5. **设备测试与部署（仅 workload 层）**
   - VSTest `dotnet test` 在 OpenHarmony testhost 上目前不支持（见 `sdk-ohos/docs/plans/2026-12-09-ohos-11.0.1-release.md`）；不要在 `sdk-ohos` 上游路径里硬改 VSTest。
   - 如需 `dotnet test`/IDE 体验，按华为 workload 的 `Microsoft.Testing.Platform` 自定义 test host 方式在 `ohos-workload` 实现（`IsTestingPlatformApplication`、RunCommand/RunArguments、testmodule manifest、xUnit/MTP adapter、hdc 会话）；`Install/Start/Run` targets 同样只放 workload。
6. **HAR/库生态（可选，按产品需要）**
   - 若支持第三方库/HAR/NuGet 传递引用：从 `project.assets.json` 发现 `har/` 资产；合并权限/资源/启动项时保留开发者原条目与注释，使用 ownership/retract，校验非法格式且失败不修改文件；处理重复 package/文件冲突与确定性输出。
   - 参考 `dotnet-harmonyos` 的 `DiscoverHmosPackageHars` / `MergeHmosPermissions` / `HmosOwnedFileSet` 模式，但实现要遵循本仓风格与上游命名，不引入 Hvigor 强耦合除非产品明确需要。

**`sdk-ohos` 仅做通用部分：**
- 继续推进已评审的通用 RID graph / crossgen2 mapping / build enablement（`#56732/#56733`）；
- 不把平台专属默认值、签名、沙箱、HAP 逻辑加回 `dotnet/sdk`；`eng/ohos-install` 仅负责 SDK 构建/安装/发版。

**`runtime-ohos` 联动：**
- RID graph 只改 `PortableRuntimeIdentifierGraph.json` 作为源，再同步副本；
- ILLink/ILCompiler/runtime pack 元数据与版本按需更新；不夹带平台专属脚本。

---

## 4. 上游化路径与长期策略

### 4.1 三类变更的处理方式

| 类别 | 例子 | 做法 |
|---|---|---|
| 已上游/可上游通用能力 | RID graph、OS 检测、PAL/native sysroot 修复、NativeAOT BuildIntegration、GSSAPI skip、runtime/sdk 通用 build enablement | 小 PR、单主题、按 FreeBSD/Haiku 模型拆分；先查上游是否已有合并方案（如 `#136194`、`#70737`、Arcade `#17723/#17907`），不重复造轮子 |
| 平台层能力 | OpenHarmony TFM、Sdk/Ref/Runtime packs、HAP 打包/签名、host/NAPI、模板、sandbox/env 默认值、ICU 资产搬运、设备测试/部署 target | 实现在 `ohos-workload`；通过 workload manifest/feed 分发，不通过单 PR 塞进 `dotnet/sdk`；长期按 `2026-11-09-ohos-upstream-workload-strategy.md` 迁到 OpenHarmony 组织维护 |
| fork/产品特有安全或发行决策 | SDK host 自签、OpenSSL 静态/PIC 安全 gate、OH X.509 opt-in backend、`PalTls` 实验、MTP 设备 test host | 必须记录上游 issue/提案链接、退出条件、owner；代码放在最贴近职责的层；不在通用代码里新增 fork-only 公共 API；定期复核是否已被上游方案取代 |

### 4.2 下游也必须遵守的标准（即使暂不上游）

1. 每项 fork-only 改动在 `docs/plans/` 有一页记录：动机、上游提案/issue、临时性/退出条件、受影响仓库、验证证据。
2. 新增代码按上游风格：命名规范、短注释、无日期/历史叙事、无本机路径、无无关平台改动、无新增 `NoWarn`/`#pragma`（有退出条件的除外）、不改生成文件。
3. 不复制上游实现到 fork 再改：能通过上游属性/任务/代码流派生的优先派生；遇到上游已合并修复，先 sync 再删本地 workaround。
4. 不新增 Mono 依赖、不引入 `hmos` 平台标识、不在 runtime/sdk 加平台发行/签名/沙箱策略。
5. 任何 “临时 gate”（如 `NativeAotSupported=false`、`RUNTIME_IDENTIFIER` workaround、Linux alias）必须有明确触发条件与移除条件，并在上游 issue 中跟踪。
6. 安全与供应链：runtime/SDK 下载资产要校验哈希/签名，ICU/OpenSSL 等第三方原生库版本与数据必须与设备 API band 对齐并做 ELF 架构/校验和检查；发布前跑 `audit-release-assets.sh` 与 `ohos-crypto-gate`/TLS 矩阵。

---

## 5. 建议执行顺序（交付里程碑）

1. **阶段 0：基线与账本**
   - 冻结当前各仓 tip；按 `2026-12-11-ohos-upstream-sync-audit.md` 复核分支包含关系与未 upstream 的本地补丁；
   - 建立/更新每仓 “upstream-ready / fork-only / host-only” 账本，删除已被上游替代的临时补丁（GSSAPI、SignalR 等）。
2. **阶段 1：Host 与 NativeAOT（P0-1/P0-2）**
   - 先完成 `ohos-workload` host 环境/`APP_CONTEXT_BASE_DIRECTORY`、NativeAOT 标准属性/标签/静态 OpenSSL 接线；
   - 同步 `runtime-ohos` 的 NativeAOT targets/pack 布局并补契约测试；
   - 在设备上用 JIT（允许 ACL 环境）与 NativeAOT 双路径回归。
3. **阶段 2：Globalization / ICU（P0-3）**
   - runtime 侧 ICU 后端 + pack 资产；workload 侧 transport/staging/解压/`ICU_DATA`；sdk 侧移除 invariant 默认；
   - 跑完整 culture/timezone 矩阵（API 20/26、ARM64、JIT/AOT）。
4. **阶段 3：SDK 规范化（P1-1）**
   - 最低 API 校验、restore/ILLink/RID graph 传播、ProjectReference 隔离、模板 pack、BundledVersions、HAP 构建期校验/ownership/clean；
   - 增加与 `dotnet-harmonyos/testframework` 同等级的 L1/l0 契约测试（属性推导、restore、ILLink、权限合并、determinism/atomicity）。
5. **阶段 4：上游 PR 与长期维护**
   - 将阶段 1–3 中通用部分按单主题拆 PR 提交 runtime/sdk/aspnetcore；平台部分发布 workload pack/feed；
   - 复核 NativeAOT `#137243` pack 发布后移除 gate；复核 `IsOpenHarmony()` API proposal 与 Linux alias 的长期形态；
   - 设备测试/部署（MTP test host、Install/Run/Start targets）作为 workload 可选能力推进，不纳入上游 runtime/sdk 验收。

---

## 6. 验收清单（移植方交付前逐项勾选）

- [ ] 未新增 Mono 依赖或 OpenHarmony Mono 子集；CoreCLR + NativeAOT 是唯一支持的 runtime flavor。
- [ ] 所有平台命名/标识符符合 `openharmony` / `TARGET_OPENHARMONY` / `TargetsOpenHarmony` / `IsOSPlatform("openharmony")` 规则；`ohos` 仅限工具链契约。
- [ ] `PortableRuntimeIdentifierGraph.json` 在 runtime/sdk/workload 三处逐字节一致；`runtime.json` 无改动。
- [ ] 未向上游 `dotnet/sdk` 添加 OpenHarmony 专属 distribution/signing/sandbox/defaults；SDK fork 仅保留通用 enablement 与 SDK build 自身逻辑。
- [ ] Host 注入 HOME/TMPDIR/XDG/LANG；NativeAOT 与 hostfxr 路径 `AppContext.BaseDirectory` 均正确。
- [ ] NativeAOT 仅需标准 `PublishAot=true` 即可工作；restore/clean/publish 的 runtime pack 标签一致；`StaticOpenSslLinking` 走 upstream runtime targets。
- [ ] 完整 globalization 已真机验证；默认不再 `DOTNET_SYSTEM_GLOBALIZATION_INVARIANT=1`（显式 escape hatch 除外）；ICU 资产按 API band 校验版本/ELF/哈希。
- [ ] 最低 API 契约校验、restore RID graph 传播、ProjectReference 属性隔离、ILLink restore/任务选择均已实现并有 L1 契约测试。
- [ ] workload 有 template pack / bundled versions 生成逻辑；版本不在 targets/manifest 手写漂移。
- [ ] HAP 构建期内容校验、deterministic 输出、ownership/clean 均有测试；`dotnet clean` 后无残留 SDK 文件。
- [ ] 所有 fork-only 改动有上游 issue/提案链接与退出条件；上游已合并方案（GSSAPI/SignalR 等）没有本地重复绕过。
- [ ] 设备矩阵（JIT 可用环境/NativeAOT、API 20/26、TLS/HTTP、culture/timezone、MTP/构建/安装）通过并附日志与 SHA-256 证据。

---

## 7. 参考文件

- 上游评审规则：`runtime-ohos/docs/plans/2026-09-23-ohos-pr-review-compliance.md`、`runtime-ohos/docs/plans/scans/2026-10-14/review-lessons.md`
- 上游策略与边界：`runtime-ohos/docs/plans/2026-11-09-ohos-upstream-workload-strategy.md`、`runtime-ohos/docs/plans/2026-12-11-ohos-upstream-sync-audit.md`、`runtime-ohos/docs/plans/2026-12-11-ohos-upstream-first-cleanup.md`
- 平台身份/MSBuild：`runtime-ohos/docs/plans/2026-09-15-ohos-platform-identity.md`、`sdk-ohos/docs/plans/2026-12-08-msbuild-openharmony-support.md`
- 当前 12.0 缺口：`runtime-ohos/docs/plans/2026-12-11-ohos-12.0-gap-checklist.md`
- 参考 workload 实现：`dotnet-harmonyos/`（`src/Xamarin.HarmonyOS.Build.Tasks/Microsoft.HarmonyOS.Sdk/targets/*`、`src/Microsoft.HarmonyOS.Runtime.Har/`、`src/icu-harmonyos/`、`testframework/Hmos.Build.Tests/`）
