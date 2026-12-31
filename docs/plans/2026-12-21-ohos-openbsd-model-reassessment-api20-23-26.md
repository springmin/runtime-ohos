# OpenHarmony 再次对标 OpenBSD 模式：API 20/23/26 与本机现状可行性分析

**日期:** 2026-12-21  
**更新:** 2026-12-23（补充 API 26 CI 设备复核：JIT app-internal `createdump -f` 已按 scoped 口径验证通过；后续 host CLI probe `51351989683` 记录 crash-time minidump `Permission denied (/proc/<pid>/mem)`、外部 attach/EventPipe `ServerNotAvailableException`，AOT negative control passed (run `51355806403`; AOT HAP contains no `createdump`/`libcoreclr`/`libmscordaccore`; `DiagClient` reported `createdump missing` without crash)；外部 attach/SOS/ptrace 与 AOT dump 仍不支持；官方 12.0 正式社区发布后移到上游 12.0 RTM/GA（预计 2027-10+），当前 12.0 dev 线用于上游化与验证，内部上游合并目标 2027-06-30；物理 API 20/23 与正式发布资产仍待；详见 `2026-12-22-ohos-longterm-platform-schedule.md`、`2026-12-23-ohos-diagnostics-revalidation.md`）
**更新 (2026-12-31):** 补充 AGC 云调试物理设备 API 20/23 核心门禁验证：门禁接受“云端物理真机 + Cloud Debug 日志/截图 + 已签名 HAP SHA-256”作为物理设备验证；HostApp AOT 产品 smoke+benchmark、ICU 72.1/74.2、TZDIR、trust/TLS app/both、L7 in-tree R2R 启动回归全部通过，物理 API 20/23 核心门禁关闭；扩展本地 hdc 交互式矩阵仍未测。详见 `2026-12-31-ohos-api20-api23-device-results.md`。
**更新 (2026-12-31，本地扩展验证):** 在本地 API 26 PC 设备（HAD-W32，OpenHarmony-7.0.0.130）与 API 22 手机（DEL-AL20，OpenHarmony-6.0.2.130）完成 HostApp AOT 产品 smoke+benchmark、hello-web JIT 全栈（HTTP/1.1、h2c/HTTPS HTTP/2、HTTP/3、SignalR、Blazor render、DataProtection 持久化）、API 26 Blazor A/B、双机动态槽/a11y/deeplink/1 分钟 soak 与 host 侧测试；API 22 手机 Blazor A/B 因 ArkWeb 不支持 .NET 11 WASM exception handling 失败，a11y 自检均读到 provider status=4（provider refused）。完整 Controls/Appium、剪贴板 ACL、受限权限矩阵、MTP 与长 soak 仍未覆盖；详见 `2026-12-31-ohos-local-pc-phone-test-results.md`。
**目标:** 以 OpenBSD 的 upstream 社区平台模式为参照，结合 API 20/23/26 证据、本机/HarmonyOS 设备环境和 2026-12-20/21 已落地的实现，重新划分“可补齐 / 可降级 / 不能支持”，并明确每项能力的归属层。  
**性质:** 方案可行性分析与实施边界说明；不改变上游 PR、冻结分支或设备策略。

## 1. 结论摘要

OpenHarmony 适合采用 **OpenBSD 式 upstream 社区平台 + downstream 产品分层**，不适合按 macOS 的“Microsoft 官方完整平台（`IsOfficial=true`、官方二进制/安装器/完整诊断）”目标推进：

- **上游 runtime/sdk/Arcade 接受通用平台代码、测试与 CI**：RID/build/PAL/native libs/ICU loader/NativeAOT/ILCompiler/静态 OpenSSL 通用链接路径等；不要求 Microsoft 发布 OpenHarmony 二进制包（`dotnet/runtime#137243` 已明确 no plans）。
- **fork/workload/SDK/社区负责分发与产品化**：runtime/SDK packs、workload feed、静态 OpenSSL 3.5.10 LTS 资产、ICU/CA/tzdata 资产、HAP 包装/签名/selfsign、ArkTS shell、HostApp/MAUI 产品路径。
- **平台契约显式化**：继续使用 `OpenHarmony`/`openharmony` 规范命名（native `TARGET_OPENHARMONY`、MSBuild `TargetsOpenHarmony`、C# `OperatingSystem.IsOSPlatform("openharmony")`；`ohos` 仅保留 toolchain/release 兼容）。
- **本轮已从“方案”变为“验证通过”的能力**：
  1. **tzdata bundle + `TZDIR`**：workload 1.0.7（12.0 开发分支）已实现 HAP `OpenHarmonyTzDataDir` -> `resources/rawfile/tzdata.zip` -> ArkTS shell 解压到 `filesDir/tzdata` + marker -> native host 导出 `TZDIR`；API 26 真机首启/二次启动、`Europe/Berlin`（偏移 02:00、DST=True、419 zones）验证通过。
  2. **API 26 sorted-chain X.509 opt-in**：fork runtime 已实现 `OH_NetStack_CreateAndVerifySortedCertChain` 动态加载、自定义单根 + 中间证书多级链、签名锚点匹配；本地 API 26 矩阵与 OpenSSL 对照通过；API 20/23 保持 fallback。
  3. **本机容器环境恢复**：QEMU 11.1.4 -> Alpine VM -> Podman 6.2.1 已复跑验证；Heimdal 7.8.0（keg-only）与 MIT krb5 1.22.2 已可用于本地 Kerberos 编译/接口原型（尚未目标交叉构建/分发）。
  4. **API 20/23 云端物理真机核心门禁**：2026-12-31 使用已注册 `maui demo` 调试签名 HAP，在 AGC Cloud Debugging 的 Pura 80 Ultra（API 20，`OpenHarmony-6.0.0.107`）与 Pura 80 Ultra / nova 14 Pro（API 23）上完成 HostApp AOT 产品 smoke+benchmark、ICU 72.1/74.2（cultures=819/860）、TZDIR（Europe/Berlin，419 zones）、trust/TLS app/both（API 23 `both` 公共 HTTPS 200；API 20 无 app-visible 系统 CA 目录，按设计回退 app CA）、L7 baseline vs in-tree R2R（181/246→101/246；启动中位 +1.9% API 20 / +1.1% API 23，均 <5%）；门禁接受云端物理真机 + Cloud Debug 日志/截图 + 已签名 HAP SHA-256 作为物理设备验证。
- **仍不可宣称的能力**：Microsoft 官方 OpenHarmony binary packs/SDK、设备沙箱内外部 attach ptrace/SOS/debugger dump 与 AOT dump（JIT app-internal `createdump -f` 已于 2026-12-23 CI run `51343797080` 按 scoped 口径复核通过）、无平台 ACL 的 release JIT、API 20 原生公链 X.509，以及 API 21/24/25 的实机/容器运行验证、API 20/23 云端未覆盖的完整交互式 Controls UI/Appium、剪贴板 ACL/受限权限矩阵/MTP/长 soak 和 arm32 交付（API22 仅完成 API20–22 band 兼容真机验证；本地 API 22 手机 ArkWeb 尚不支持 .NET 11 WASM exception handling）。

## 2. OpenBSD 模式对照定义

| OpenBSD 模式要素 | OpenHarmony 对应 | 现状判断 |
| --- | --- | --- |
| 社区 RID，`IsOfficial=false` | `openharmony-x64/arm64/arm` 均为 `IsOfficial=false` | 已对齐；不追求 Microsoft 发官方 binary packs |
| 上游平台代码 + 标准源码构建 | PAL/context/native libs/ICU loader/NativeAOT/ILCompiler/通用静态 OpenSSL 链接 | 已合入多项；继续补齐 target-OS/R2R/测试/CI 对齐 |
| 上游有明确平台构建/CI 矩阵 | 当前 runtime community CI 仅 `openharmony_arm64` 的 `clr.runtime+libs.native`；OpenBSD 有 cross-build/CI leg | 可补齐，受 runner/基础设施影响 |
| 系统依赖缺失显式降级/不支持 | 无系统 OpenSSL/krb5/zoneinfo；ptrace/匿名 RWX 受限 | 通过静态 OpenSSL、CA/tzdata bundle、managed NTLM、AOT-only、外部 runner 降级 |
| 产品打包/发行在外部层 | HAP/ArkUI/NAPI host/签名/selfsign/ICU/OpenSSL 资产/产品默认值 | workload/SDK/fork/社区负责，不推给上游核心 |
| 不把“可构建”夸成“官方完整支持” | 明确 `IsOfficial=false`、API/设备/服务覆盖、降级与未支持矩阵 | 本文档与支持页持续固定口径 |

**核心判断：** OpenBSD 模式在 OpenHarmony 上成立，但必须以 **community-supported with downstream product layer** 对外表述；上游只承担通用平台使能和可审计 CI，资产和发行由 fork/workload/SDK/社区提供。

## 3. 本机与验证条件基线（2026-12-21）

| 环境/资产 | 实测/记录状态 | 含义 |
| --- | --- | --- |
| 当前宿主 | HarmonyOS localhost，HongMeng Kernel 1.13.0，aarch64 GNU/Linux | 宿主是受限 OpenHarmony 环境；W^X/JIT/ptrace/沙箱与 Linux 桌面不同 |
| hdc 设备（本地 PC，API 26） | `127.0.0.1:44041`，HAD-W32 / HAD-W24 `7.0.0.136`，`OpenHarmony-7.0.0.130`，**API 26**，aarch64 | 可验证 HAP 安装/启动、CLI/ICU/X.509/tzdata、HostApp/PlatformImage/Maps/Blazor 产品 smoke；**2026-12-31 本地扩展**通过 HostApp AOT smoke+bench、hello-web JIT 全栈、Blazor A/B（default/no-CSP）、动态槽、deeplink 热激活、a11y 自检（status=4 provider refused，nodeCount=72）和 1 分钟 soak；不能安装 API 20-target HAP（`code:9568297`） |
| hdc 设备（本地手机，API 22） | `DEL-AL20`，`OpenHarmony-6.0.2.130`，**API 22**，UDID `AE871664...` | 2026-12-22 完成 API 20–22 band HostApp smoke+benchmark、ICU 72.1 `cultures=819`、trust `app`/`both`；**2026-12-31 本地扩展**通过 HostApp AOT smoke+bench、hello-web JIT 全栈、动态槽（显式坐标 create=2/destroy=1/restore+replay）、deeplink 热激活、a11y 自检（status=4，nodeCount=72）、1 分钟 soak；Blazor A/B 失败（ArkWeb 不支持 .NET 11 WASM exception handling）。需外部 debug profile、API20-band compileSdk override；不能替代物理 API 20/23 |
| API 20/23/26 容器 | QEMU TCG + Podman DockerHarmony `6.0`(API20)/`6.1`(API23)/`7.0`(API26) 已有 userland/ICU/CLI/TZDIR/X.509 fallback/trust 证据（`qemu-alpine-podman/matrix/RESULTS.md`、`2026-12-19-ohos-dockerharmony-api-matrix.md`） | 只覆盖 userland/loader/CLI/ICU/MSBuild band；不能覆盖 HAP/ArkUI/Ability/系统服务/kernel |
| 当前 QEMU/Podman 环境 | `brew` 安装 QEMU 11.1.4；`qemu-alpine-podman/run-vm.sh` 启动 Alpine Linux 7.3.9 VM，Podman 6.2.1 可运行容器（`hello-from-podman`）；镜像/ICU/CLI 资产仍在 `disk.img` | 可本地复跑 DockerHarmony 矩阵；宿主仍无 Podman formula，VM 串口非交互输入需延迟 |
| 云端物理 API 20 真机 | AGC Cloud Debugging Pura 80 Ultra `LMU-AL10 6.0.0.107(SP12C00E107R7P4)`，API 20，`OpenHarmony-6.0.0.107`，`HarmonyOS HongMeng Kernel 1.11.0`，.NET 12.0.0-dev；共享商用真机 | 2026-12-31 完成 HostApp AOT smoke+bench、ICU 72.1 (819)、TZDIR、trust/TLS app/both、L7 baseline/in-tree；共享非持久真机，无本地 hdc/root lab 控制 |
| 云端物理 API 23 真机 | AGC Cloud Debugging Pura 80 Ultra（`LMU-AL10`，`OpenHarmony-6.1.0.115`，Kernel 1.12.0）与 nova 14 Pro（`MIA-AL00`，HarmonyOS 6.1.0.117，arm64-v8a）；共享商用真机 | 2026-12-31 完成 ICU 74.2 (860)、TZDIR、trust/TLS app/both（含公共 HTTPS 200）及 HostApp AOT smoke+bench、L7 baseline/in-tree；共享非持久真机 |
| 物理 API 20 设备（本地 lab） | 仍无 | 核心物理门禁已由 2026-12-31 云端 API 20 真机按门禁口径关闭；完整交互式 Controls UI/a11y/剪贴板/权限/soak 等扩展矩阵仍可在本地设备补做 |
| 物理 API 23 设备（本地 lab） | 仍无（仅 API 23 HostApp build-only 与容器验证之外的云端真机覆盖） | 核心物理门禁已由 2026-12-31 云端 API 23 真机按门禁口径关闭；扩展本地 lab 矩阵仍可后续补做 |
| API 21/24/25 | 无设备/无官方容器镜像；仅有 MSBuild band/配置级验证 | 不能宣称运行支持，只能标注 configuration-only；API 22 已有真机但仅证明 API 20–22 band 兼容；2026-12-31 云端 API 20/23 核心验证不改变 API 21/24/25 状态 |
| 12.0 SDK/资产 | `sdk12-minimal-test`、`ohos-aot-static-openssl-12.0.0-3.5.10-pic`；宿主 .NET 11.0.101 SDK；workload `1.0.22`（Sdk pack `1.0.9`）已发布 `ci-openharmony-workload-12-r8`，SDK 标准 workflow 已切 pin，full build run `50960686167` **success**（SDK tarball SHA-256 `ce5187c5...03e370b6`，artifact id `17506727307`） | 可做 SDK/CLI/静态 AOT/本地 HAP 实验；官方 12.0 资产/发布仍未完成 |
| Kerberos 开发环境 | MIT krb5 1.22.2_2；Heimdal 7.8.0（brew，keg-only，含 `gssapi.h`/`libgssapi.so`/`libkrb5.so`） | 可做本地接口/编译原型；OHOS 目标交叉构建/随包分发未做 |
| 上游与 CI | `#139493`/`#139498`/`#17948`/`#139424`/`#139965`/`#17963`/`sdk#57753` 已合入（`#17948` 2026-12-27，`#139424`/`#139965`/`#17963` 2026-12-29，`sdk#57753` 2026-12-30）；`sdk#57618` closed（由替代设计覆盖）；`#1863` mirror 仍 open，维护者 2026-12-29 表示节后处理 netcorenative 变更；`#132866` 状态更新已发布 | 上游收口继续推进；本地先做不依赖 runner 的验证与实现 |
| 冻结分支/版本 | 11.0.2 release 分支冻结，等待官方 packs（预期 2027-01-12）；不新增 `-ohos` tag | 未来新 tag 使用 `v<version>-openharmony`；不在本轮改动冻结分支 |

## 4. API 20/23/26 能力与验证现状

| 能力 | API 20（6.0 / ICU 72.1） | API 23（6.1 / ICU 74.2） | API 26（7.0 / ICU 74.2，本机真机） |
| --- | --- | --- | --- |
| 用户态/CLI/ICU loader/globalization | **云端真机通过**：ICU 72.1 `cultures=819`，`invariant=False`，全部 globalization 断言通过，ICU 路径 `files/icu/`；容器通过 LoadICU=1、cultures=819 | **云端真机通过**：ICU 74.2 `cultures=860`，`invariant=False`，全部 globalization 断言通过；容器通过 cultures=860；MSBuild 边界确认（20-22->72.1，23+->74.2） | 真机通过：cultures=860；API26 真机可运行 .NET/HAP |
| HAP/ArkUI/Ability/权限沙箱 | **2026-12-31 云端物理真机核心通过**：API 20-target 签名 HAP 安装/启动，HostApp AOT `CoreNavigationPage`/首帧、产品 smoke+bench、ICU/TLS/TZDIR 探针通过；完整交互式 Controls UI/权限/剪贴板/a11y/soak 未在云端测 | **2026-12-31 云端物理真机核心通过**：签名 HAP 安装/启动，HostApp AOT 产品 smoke+bench、ICU/TLS/TZDIR 探针通过；完整交互式 Controls UI/权限/剪贴板/a11y/soak 未在云端测 | 真机 API26 HAP 安装/启动、HostApp AOT HAP、PlatformImage/Maps/Blazor 产品 smoke 与 12MP benchmark 通过（Sdk 1.0.9 回归亦通过）；**2026-12-31 本地扩展**通过 HostApp AOT smoke+bench、hello-web JIT 全栈、Blazor A/B（default/no-CSP）、动态槽、a11y 自检（status=4，nodeCount=72）、deeplink 热激活、1 分钟 soak；完整 Controls UI/Appium、剪贴板 ACL、受限权限矩阵、MTP、长 soak 仍待补 |
| API 22 真机（补充） | API 20–22 band HostApp smoke+benchmark、ICU 72.1、trust 通过；不会用 API 22 替代 API 20/23 | n/a | 仅 band 兼容；核心 API 20/23 物理门禁已由 2026-12-31 云端真机覆盖。**2026-12-31 本地扩展**通过 HostApp AOT smoke+bench、hello-web JIT 全栈、动态槽（显式坐标）、a11y 自检（status=4，nodeCount=72）、deeplink 热激活、1 分钟 soak；**Blazor A/B 失败**（ArkWeb 不支持 .NET 11 WASM exception handling：`invalid value type 'exn'`） |
| 原生 X.509 | `OH_NetStack_CertVerification` 仅单证书/自签/直接根；云端真机 OpenSSL fallback 状态映射通过（custom 正例、system `PartialChain`、self `UntrustedRoot`、expired `NotTimeValid`、TLS custom Tls13，无崩溃）；默认 OpenSSL | 无 sorted-chain 符号；云端真机 OpenSSL fallback/trust 状态映射同 API 20 通过；默认 OpenSSL fallback | sorted-chain API 可用；fork opt-in 后端已实现：自定义单根+中间证书多级链本地 API26 矩阵通过；系统信任库多根歧义保守回退 OpenSSL；默认 OpenSSL |
| trust store / CA bundle | workload HAP `trust.json`/`trust-ca.pem`，`system/app/both` 三模式；**云端真机**：`app`/`both` custom 正例通过，self/expired/wrong_host 负例拒绝；该 API20 镜像无 app-visible 系统 CA 目录，`both` 按设计回退 app CA | workload `trust.json`/`trust-ca.pem`；**云端真机**：`both` 实际使用 `/system/etc/security/certificates`，公共 HTTPS `example.com` 返回 200；`app` 模式保持公共负例（容器无系统 cert store 服务） | 同左；`app` 模式可控 CA 集、`both` 私有 CA+系统；文档已确定 bundle 策略；不新增 runtime 公共 ABI |
| tzdata / TimeZoneInfo | **云端真机通过**：`TZDIR=.../files/tzdata`，`Europe/Berlin` jan=01:00:00/jul=02:00:00，419 zones；容器已通过 `TZDIR`/419 zones | **云端真机通过**：`TZDIR=.../files/tzdata`，`Europe/Berlin` jan=01:00:00/jul=02:00:00，419 zones；容器已通过 `TZDIR`/419 zones | **已闭环验证**：HAP 646 文件 `tzdata.zip` 310,295 B；首启解压 `filesDir/tzdata`，host 导出 `TZDIR`；托管 `Europe/Berlin` 偏移 02:00、DST=True、419 zones；二次启动 marker 跳过解压；真机安装/启动通过 |
| GSSAPI/Kerberos/System.Net.Security.Native | 目标系统无 krb5/gssapi，跳过 native；managed NTLM fallback；本机 dev 有 MIT/Heimdal | 同左 | 同左；API 版本不改变目标依赖缺失；本地 dev 头文件/库已具备 |
| NativeAOT/静态 OpenSSL 3.5.10 LTS | **云端真机 HostApp AOT smoke+bench 通过**：`openharmony_app_main`、NEEDED 仅 `libc.so`、静态 OpenSSL 3.5.10 PIC、`CoreNavigationPage`/首帧；通用构建/clean-machine/fork feed+SDK 组合可用；`no-shared` 禁止 | **云端真机 HostApp AOT smoke+bench 通过**：NEEDED 仅 `libc.so`、静态 OpenSSL 3.5.10 PIC；官方 11.0.2 clean-machine 待重跑 | API26 真机 clean-machine/CLI/HAP probe 验证已存在；API22 HostApp static AOT smoke 通过；默认 runtime-pack direct archive 复用 hook 在 fork 保留 |
| W^X/JIT | 发布默认 AOT；debug/ACL/JITFORT 受限；匿名 RWX/隐藏 prctl | 同左 | 同左；release/手机域无合规 JIT 契约，AOT-only |
| createdump/ptrace/debug | 设备沙箱外部 attach ptrace 不可用；未做独立 dump 复核 | 同左 | JIT app-internal `createdump -f` 已复核通过（2026-12-23 CI run `51343797080`，2,049,306,624 B、`DUMP` header、exit=0）；host CLI probe `51351989683`：crash-time minidump 因 `open(/proc/<pid>/mem) Permission denied (13)` 失败，外部 attach/EventPipe 因 diagnostics IPC 不可连接（`ServerNotAvailableException`）失败，AOT negative control passed (run `51355806403`; AOT HAP contains no `createdump`/`libcoreclr`/`libmscordaccore`; `DiagClient` reported `createdump missing` without crash)；AOT 无 CoreCLR/DAC；外部 glibc runner/日志为外部 attach 路径替代 |
| `dotnet-aot` SDK helper | SDK `_DotnetAotTargetOSSupported` 不含 openharmony；managed muxer fallback | 同左 | 同左；可选能力，不阻塞 OpenBSD 模式 |
| 容器验证范围 | 仅 userland/loader/CLI/ICU/MSBuild band | 容器只能 userland；无 HAP/系统服务/kernel | 容器不能验证 kernel/seccomp/HAP/ArkUI/Ability；真机可做 API26 HAP |

## 5. 可补齐（C 类）与实施层

| # | 能力/工作 | 适用 API | 当前状态 | 落点层 | 可行方案/前提 |
| --- | --- | --- | --- | --- | --- |
| C1 | Arcade `NativeAotSupported` 移除、`eng/common` 同步与 gate 回归 | 全 API | **PR 已开** `dotnet/arcade#17948`；CI 绿等 review；rollout checker 11 PASS | upstream Arcade + fork 消费仓 | review/merge 后执行 `scripts/check-arcade-removal-rollout.sh`、同步 `eng/common`、更新 ledger；保持 fork direct-archive hook |
| C2 | target-OS / R2R / RID 列表与 SDK/Workload 对齐，清理 mirror/overlay | 全 API | `#139424`、`sdk#57618` 仍 open；本地已有对齐/回移方案 | upstream runtime + upstream SDK + fork SDK/workload | 推进评审；合入后清理 `PortableRuntimeIdentifierGraph`/Known* 本地覆盖；保持 11.0.2 冻结 |
| C3 | OpenHarmony in-tree R2R/Crossgen2 默认化 | 全 API | 未默认化，已有 stock-crossgen2 overlay 降级 | upstream runtime/sdk + fork runtime/sdk | 完成 target-OS 对齐，在 API26 真机/容器多 band 验证后切换 |
| C4 | 扩展上游 CI/测试（PAL/libs 基础测试、x64/cross-build） | 全 API | 当前仅 `clr.runtime+libs.native` 小覆盖面 | upstream runtime + CI/infra | 需要可用的 arm64/容器 runner；先恢复 self-hosted/排队 clean-machine |
| C5 | `dotnet-aot` SDK layout 支持 | 全 API | 未启用；OpenBSD 同样未启用 | upstream SDK / fork sdk | 在 `src/Layout/Directory.Build.props` 增加 openharmony 条件并验证 publish；非阻塞项，保留 managed muxer fallback |
| C6 | **API 26 sorted-chain X.509 opt-in 后端** | **API 26+（API20/23 不适用）** | **已完成 fork 实现 + 本地 API26 矩阵 + 自动化容器回归**；`shim-ohos-check` hosted run `50787662331` 通过 API20/23/26 fallback 矩阵（API20/23 单证书路径/multilevel 回退/untrusted/expired 映射） | fork runtime native crypto（可向上游提案通用化） | 保持 opt-in `DOTNET_OPENHARMONY_X509_BACKEND=openharmony`；API20/23 fallback；明确系统多根歧义与 CRL/OCSP/自定义时间为 OpenSSL |
| C7 | CA/trust store bundle 策略与验证 | 全 API | **已完成实现 + API26 真机 app/both 复验 + API20/23/26 容器链回归**（hosted run `50788219650`）+ **2026-12-31 云端 API20/23 真机 app/both 验证**（API23 both 公共 HTTPS 200；API20 无系统 CA 目录按设计回退 app CA）：`OpenHarmonyTrustMode=system/app/both`、`OpenHarmonyCaBundle`、`OpenHarmonySystemCaDir` | workload/SDK（runtime 不新增公共 ABI） | 保持 `both` 默认、`app` 可控 CA 集、审计更新 HAP 内 PEM；CI 继续跑容器链回归 |
| C8 | **tzdata bundle + `TZDIR`** | 全 API（API 无关机制） | **已完成 workload/host/shell + API26 真机 + API20/23/26 容器 + 2026-12-31 云端 API20/23 真机验证**（`Europe/Berlin` 偏移、419 zones、`TZDIR` 路径）；host 单测 29/29、12.0 selftest 38/38；bundle `1.0.21`/r7 升级 Sdk pack `1.0.8`，`ohos-standard-full-build` r7 run `50778582382` 通过 | workload/SDK/HAP host | 保持 bundle asset 可审计/版本化；11.0.2 官方 packs 后按 prep 清单回移（11.0.100 仍用 Sdk 1.0.3） |
| C9 | API 26 HostApp/HAP 真机安装与运行路径（非共享 shell/bundle identity 或 API26 target） | API 20/23/26 / API 20–22 band | **已完成 API 26/API 22 + 2026-12-31 云端 API 20/API 23**：HostApp AOT 静态 OpenSSL HAP 在 API26/API22 真机及云端 API20/API23 真机安装并启动，AOT `openharmony_app_main`、MAUI `CoreNavigationPage` 与首帧绘制成功；API23 云端 product smoke+bench 通过；API20-target HAP 已由云端 API20 真机验证 | MAUI fork + workload + device test | 保持外部设备签名材料与自建 shell abc；扩展本地 lab 交互矩阵可选补做 |
| C10 | MAUI 产品实现补齐：Maps / BlazorWebView / PlatformImage | API 20/23/26 | **已完成产品 smoke**：BlazorWebView 真 handler 已编译进 package 并由 `AddMauiBlazorWebView()` 注册；Maps 为非抛错 OpenHarmony handlers；`PlatformImage` 已实现 ImageKit decode/downsize/resize/format 转换/EXIF/元数据保持与 large-image benchmark，16 项 host tests 通过并接入 `openharmony-platformimage.yml`（run `50934402137` success）；API26/API22 HostApp 产品 smoke `image/maps/blazor/draw` 通过；**2026-12-31 云端 API20/API23 HostApp 产品 smoke+benchmark 通过**；**2026-12-31 本地 API26/API22 HostApp AOT smoke+bench 通过**，API26 Blazor WASM A/B（default/no-CSP）通过，API22 Blazor WASM A/B 因 ArkWeb 不支持 WASM exception handling 失败；**2026-12-31 本地后续**：Appium 3.9.1 + appium-harmonyos-driver 1.0.1 安装并连通双设备；Controls gallery 15/16 页在双设备打开（CheckBox/Switch/Slider/DatePicker/TimePicker/Picker/ScrollView 交互通过；Entry 文本输入 API22 `APP_INPUT_BLOCK` 被杀/API26 无响应、HostApp AOT 列表标签空白、TableView 无入口、API26 WebView 空白）；受限权限矩阵 camera/location grant+deny 通过、Notifications shell 失败（`notificationManager` undefined）、Push 不可用；MTP 设备测试 host 2/2 双设备通过；5 分钟 soak 双设备通过；`READ_PASTEBOARD` ACL 已提交审核中 | maui-ohos 平台层 | 后续补“文档记录的产品限制/降级项”（API review、XML docs、UI 限制见 `docs/openharmony-slice-notes.md`）；剪贴板 ACL 验收待审核/新 Profile；Entry 输入、Notifications shell、AOT gallery 标签按 bug/限制记录；API22 ArkWeb 需升级或非 exnref WASM 构建（legacy-EH 尝试仍失败） |
| C11 | 12.0 社区/OpenBSD 式分发收口：发布资产、pin、release notes、workload feed/组织迁移 | 全 API | r5/1.0.19 已验证并发布；r7/1.0.21（Sdk 1.0.8）为历史不可变 prerelease；**r8/1.0.22（Sdk 1.0.9，API 22 host dlsym 修复）已发布为 `springmin/ohos-workload@ci-openharmony-workload-12-r8`**（`openharmony-workload-1.0.22.tar.gz` 54,831,369 B, SHA-256 `0aa27cf2...7dd7221` + `SHA256SUMS`），SDK 标准 workflow 已切 r8 pin，full build run `50960686167` **success**（SDK tarball SHA-256 `ce5187c5...03e370b6`，4,650 entries，artifact id `17506727307`）；官方 12.0 资产/pin 未发布 | fork sdk/workload/OpenHarmony 分发层 | 保持 r7/r8 历史资产不可变，后续发布正式社区资产、SHA/签名清单、切换 `versions.env` 产品 pin、发布 notes；不创建 `-ohos` 新 tag |
| C12 | API 20/23/26 DockerHarmony CI matrix 工作流（userland/ICU/CLI/TZDIR/trust） | API20/23/26 | **GitHub workflow 已新增并通过**：`50774968502`（ICU loader+CLI/TZDIR）、`50778460684`（r7 repack）、`50788219650`（增加 app/both trust chain matrix 全 API band） | fork CI/workload | 继续在 arm64 runner 跑 3-tag 容器；不能替代 HAP/物理设备 |
| C13 | GSSAPI/Kerberos 可选移植 | 全 API | 本机 MIT/Heimdal dev 环境已具备；未做 OHOS 目标构建 | prereqs/community + upstream native libs | 若产品需要，在 prereqs 交叉编译 krb5/Heimdal 并随 runtime/应用提供 `System.Net.Security.Native`；否则保持 D5 降级 |
| C14 | x64 用户态/CLI 验证 | API 26 容器（amd64 main image） | 未做；有 amd64 API26 DockerHarmony 镜像 | runtime/sdk CI + container | 增加 x64 runtime pack build/CI 与 CLI/ICU/loader 验证；x64 HAP/设备仍缺 |

## 6. 有降级方案（D 类）

| # | 限制/缺口 | 降级方案 | 落点层 | API 影响 |
| --- | --- | --- | --- | --- |
| D1 | 无 app-visible 系统 OpenSSL；静态链接是发行基线 | 继续静态 OpenSSL 3.5.10 LTS + PIC 默认；`no-shared` 禁止；fork 保留 direct archive 复用/`StaticOpenSslCryptoArchive` override | fork runtime + workload/SDK | API20/23/26 通用；上游不承担静态资产分发策略 |
| D2 | 无通用系统 CA/trust store | HAP/workload 携带 `trust-ca.pem` + `trust.json`；`app` 可控 CA，`both` 私有 CA+系统；默认 OpenSSL | workload/SDK + fork crypto | API20/23 OpenSSL fallback；API26 可 opt-in sorted-chain |
| D3 | API20 原生 X.509 只支持单证书/直接根；API26 sorted-chain 也不覆盖全部策略 | API20/23 公链继续 OpenSSL；API26 opt-in 仅处理明确支持子集；多系统根/CRL/OCSP/自定义时间 fallback | runtime fork + workload 文档 | 默认 OpenSSL；不拼接多证书 blob（避免 SIGSEGV） |
| D4 | 系统 zoneinfo 不可读 | HAP/SDK bundle `OpenHarmonyTzDataDir` -> `tzdata.zip` -> `filesDir/tzdata` + host `TZDIR`；无 bundle 时保持系统/UTC fallback | workload/SDK/HAP host | 全 API；本轮已实现，API26 真机通过 |
| D5 | 无系统 krb5/gssapi/`System.Net.Security.Native` | managed NTLM/无原生 GSS 路径；有需求时用 C13 可选移植；本机可先用 MIT/Heimdal 原型 | runtime native + prereqs/community（可选） | 全 API；OpenBSD 有 Heimdal、macOS 有 GSS 框架，OpenHarmony 目标系统没有 |
| D6 | W^X/JIT 无合规公开路径 | 发布 AOT-only；debug/ACL/JITFORT 仅实验；`DOTNET_EnableWriteXorExecute=0`；不宣称合规 JIT | OpenHarmony 平台/ACL + runtime fork | 全 API；release/手机域受限 |
| D7 | 外部 attach/SOS/ptrace/debugger dump 设备沙箱不支持；JIT app-internal `createdump -f` 已验证（scoped，2026-12-23） | 外部 glibc x64 runner + hilog/宿主日志；可选 in-process crash report/EventPipe 探索；不宣称完整 dump | external runner + diagnostics | 全 API |
| D8 | R2R in-tree 未默认化 | IL-only/out-of-tree stock-crossgen2 overlay；先保证功能与签名 | fork runtime/sdk + upstream 对齐 | 全 API；影响启动性能/发布形态 |
| D9 | `dotnet-aot` SDK helper 未启用 | SDK managed muxer/`dotnet.dll` fallback（与 OpenBSD 同类） | sdk fork/upstream SDK | 全 API |
| D10 | API 21/24/25 缺设备/官方镜像；API 22 有真机但仅覆盖 20–22 band | 用 API20/23/26 容器 + API22 真机 band 兼容 + MSBuild band 边界做配置/userland 代理；不宣称 API21/24/25 实机验证 | CI/workload docs | 仅 configuration-only（API22 额外有 band 兼容实证） |
| D11 | 本地物理 API20/23 仍缺；API26 拒装 API20-target HAP | **2026-12-31 云端物理真机完成 API20/23 核心门禁**（HostApp AOT smoke+bench、ICU/TZDIR/trust/TLS、L7 R2R）；API22 真机做 API20–22 band 兼容；API26 真机做 API26 target HAP/CLI/ICU/产品 smoke；扩展本地 lab 交互矩阵仍可选补做 | workload/MAUI/device lab | 云端 API20/23 核心门禁已关闭（接受云端真机+日志/截图+签名 HAP 哈希）；API26/API22 已有实证；完整 hdc 交互矩阵未测 |
| D12 | HostApp/MAUI 产品层缺口：扩展 UI 矩阵与已记录 UI 降级项 | API26/API22 HostApp 与 2026-12-31 云端 API20/API23 HostApp、PlatformImage、Maps、BlazorWebView 产品 smoke+benchmark 已通过；2026-12-31 本地 follow-up 完成 Appium 安装、Controls gallery 打开与部分交互、权限矩阵、MTP 2/2、5 分钟 soak；**发现未通过项**：Entry 文本输入（API22 `APP_INPUT_BLOCK` 被杀、API26 Not Responding）、Notifications shell `notificationManager` undefined（权限请求与 publish 失败）、HostApp AOT 列表标签空白、API26 WebView 空白、TableView 无 gallery 入口；剪贴板 ACL 已提交审核中；其余按 `openharmony-slice-notes.md` 记录的限制降级/后续处理 | maui-ohos + workload | API20/23 云端产品 smoke 已覆盖；优先处理 API review/文档与已确认 UI 降级/失败项（Entry/Notifications/AOT binding） |
| D13 | 当前镜像 MediaKit/DRM/剪贴板触屏/无障碍动作/多窗限制；API22 ArkWeb 缺少 WASM exception handling | ArkWeb HLS/MediaElement fallback（DRM/EME 不支持）；键盘 Ctrl+V 替代触屏粘贴；a11y 动作需外部读屏设备（2026-12-31 本地 API26/API22 自检均 status=4 provider refused，nodeCount=72）；多窗按平台上限降级；API22 Blazor WASM 使用不支持 exnref 的旧 ArkWeb 时渲染失败（API26 通过；2026-12-31 用 `WasmEnableExceptionHandling=false` 干净重建仍报 runtime final-EH assert/`invalid value type 'exn'`），需 ArkWeb 升级或兼容运行时 | workload/MAUI/平台 | 当前 API26/API22 镜像/设备；非 runtime 核心修复 |
| D14 | OpenSSL 3.5.10 prereqs 镜像/旧 3.6.5 workflow 断言 | 标准 12.0 CI/脚本继续源码构建 3.5.10 LTS；历史 11.x workflow 保留 3.6.5 标注；等 `#1863` mirror/rebuild 后清理 | prereqs-docker + fork CI | 全 API；#1863 待外部维护者 |
| D15 | 无 Microsoft 官方 OpenHarmony runtime/SDK/workload packs | 按 OpenBSD 社区模式由 fork/workload/社区分发，带 SHA/签名校验清单；不作为官方支持宣传 | fork/workload/SDK/community | 全 API；#137243 not planned |

## 7. 不能支持（N 类）

| # | 项 | 原因 | 何时可能改变 | 对外口径 |
| --- | --- | --- | --- | --- |
| N1 | Microsoft 官方发布 OpenHarmony runtime/aspnetcore/SDK/workload packs/installers | `dotnet/runtime#137243` 明确 no plans；`#132866` 未定案 | 生态策略改变另议 | 社区/OpenBSD 模式：`IsOfficial=false`，fork/workload/社区提供 |
| N2 | 当前设备沙箱下外部 attach ptrace/SOS/debugger core dump；AOT dump | OpenHarmony seccomp 限制 ptrace/process_vm_readv 等；设备策略不可 runtime 绕过；JIT app-internal `createdump -f` 是父进程内调用，已 scoped 验证通过（2026-12-23） | 平台放宽或提供调试接口/专用签名域 | 外部 attach 明确不支持；使用外部 glibc runner/日志/受限 crash 模式；JIT app-internal dump 仅按 scoped 口径记录 |
| N3 | 无 ACL/公开 API 的 release/mobile 合规 JIT | 平台拒绝匿名/文件 RX；JITFORT 是隐藏 prctl 非调用者隔离；release/手机域 ACL 未批准 | 需 OpenHarmony 官方 ACL/API/发布 Profile | release/手机默认 AOT-only；不承诺通用 JIT |
| N4 | API20 原生公有多级链、CRL/OCSP、自定义验证时间/多信任锚；API26 sorted-chain 也不覆盖全部策略 | `OH_NetStack_CertVerification` 仅单证书/直接根，多证书 blob 会 SIGSEGV；API26 API 只覆盖其语义子集 | API26 可扩展 opt-in 子集；API20 不能依赖该 API | API20 公链/策略必须 OpenSSL fallback；API26 opt-in 范围明确 |
| N5 | 在 API26 真机安装/运行 API20-target HAP | 系统拒绝旧 API SDK：`code:9568297`；2026-12-31 云端 API20 真机已接受 API20-target 签名 HAP 并完成核心验证 | API20-target HAP 仍需 API20 或 API20-band 设备；API26 设备只验证 API26 target（或用 band 兼容 target） | API26 设备不安装 API20-target HAP；API20 核心门禁由云端 API20 真机覆盖 |
| N6 | DockerHarmony 容器验证 OpenHarmony kernel/seccomp/sandbox/HAP/ArkUI/Ability/cert store/clipboard/hdc | 容器用宿主 Linux kernel，无 ArkUI/Ability/HAP/BMS/系统服务/OHOS kernel | 容器类型本身不可能；需真机/专门系统仿真 | 容器只声明 userland/ICU/CLI/loader 覆盖 |
| N7 | API 21/24/25 真实设备/容器运行验证（当前资产）；API 22 已有真机 band 兼容验证 | 无对应系统镜像/设备；DockerHarmony 仅 6.0/6.1/7.0（API20/23/26）；API22 phone 已覆盖 API20–22 band | 自建镜像/获取设备（成本高）或等上游镜像 | API21/24/25 只能 configuration-level/MSBuild boundary；API22 不宣称独立完整 OS 支持 |
| N8 | arm32 `openharmony-arm` 真机/交付验证 | 当前设备/内核/工具链不支持 32 位 ELF，已 PARKED | 需 32 位设备/sysroot/工具链 | 不发 arm32；仅声明 RID 占位 |
| N9 | 当前镜像/设备原生 MediaKit/DRM/EME/MPEG-4P2 等完整媒体能力 | 当前镜像 `media-kit=missing`；DRM/EME 需 HMS/权益/设备支持，可能需厂商授权 | 需 HMS/厂商设备与产品授权 | 用 ArkWeb/HLS fallback；明确不支持 DRM/EME/原生 MediaKit |
| N10 | 无读屏/无系统服务下辅助 a11y 动作 e2e、无系统服务触屏剪贴板、自由窗完整语义 | 系统 `accessible=0`/服务未开放、粘贴板读需 system_basic ACL、自由窗平台语义缺失 | 需 stock OH/读屏设备/ACL/OEM 预装或新 API | 记录为平台/镜像限制；键盘 Ctrl+V/已支持子窗降级 |

## 8. 能力 -> 实施层映射

| 层 | 应承担 | 不应承担 |
| --- | --- | --- |
| **upstream runtime (`dotnet/runtime`)** | 通用 OpenHarmony 平台代码：RID/build/PAL/native libs guards、ICU loader、ILCompiler native sources、NativeAOT build integration、crossgen2 target list、通用 static OpenSSL 链接路径、PAL/libs 测试与 CI | Microsoft 官方 binary packs 承诺、静态 OpenSSL 3.5.10 资产发行、HAP/签名/沙箱默认值、私有 ACL/JITFORT、平台 X.509 产品策略 |
| **upstream SDK (`dotnet/sdk`)** | 通用 SDK enablement：RID/known pack/crossgen2 resolver 列表、通用 layout 条件、可选 `dotnet-aot` 平台支持、CI 覆盖 | OpenHarmony 专属安装器/签名/沙箱/HAP 默认值、产品 workload manifest |
| **upstream Arcade** | `NativeAotSupported` 去除 OpenHarmony unsupported entry（`#17948`）及 `eng/common` 同步 | OpenHarmony 专属 gate/workaround |
| **fork runtime (`runtime-ohos`)** | 暂未上游的平台使能、static OpenSSL direct archive hook/`StaticOpenSslCryptoArchive` override、OpenHarmony X.509/PalTls opt-in（API26 sorted-chain）、平台 guard/fallback、12.x/11.x 同步 | 产品发行策略、HAP 打包、签名/安装器、ArkTS shell |
| **fork SDK (`sdk-ohos`)** | SDK 构建/打包/自签/安装 profile、RID graph mirror、ICU asset staging、标准产品流水线、workflow 默认 pin、SDK CLI ICU wrapper、11.0.2 回移 | 通用 runtime 平台逻辑重复实现、HAP 打包/签名默认值 |
| **workload (`ohos-workload`)** | HAP/ArkUI shell/NAPI host、TFM/Ref/Runtime/Sdk/Templates、ICU 资产/transport、CA/trust 资产、tzdata bundle/`TZDIR`、签名/DEVCOMPAT、HostApp 壳、workload feed/manifest | 实现 CoreCLR/NativeAOT 内核修复替代品 |
| **MAUI (`maui-ohos`)** | Maps/BlazorWebView/PlatformImage/HostApp 产品实现、MAUI handler、MAUI 测试资产/真实 HAP | 通用 runtime/SDK 平台 bug 绕过 |
| **external / OpenHarmony platform / infra** | 物理 API20 设备、API21-25 镜像/设备、JIT ACL/API、ptrace/dump 接口、系统读屏/媒体/剪贴板服务、OpenSSL mirror/rebuild（#1863）、runner/CI 网络 | 把平台不可用说成 runtime 可修复 |
| **CI / release infra** | arm64 API20/23/26 DockerHarmony userland/ICU matrix（本地 QEMU/Podman VM 已恢复）、API26 设备 job、x64 container、upstream community CI leg、发布 SHA/签名/校验清单 | 在 DockerHarmony 中伪造 HAP/ArkUI/Ability/kernel 覆盖 |

## 9. 分阶段路线（更新）

### Phase 0：当前即可推进（不依赖物理 API20/API21-25/新 OS API）

1. **上游收口**：等待/review `dotnet/arcade#17948`（合并后运行 `scripts/check-arcade-removal-rollout.sh`、同步 `eng/common`、更新 ledger）；推进 `#139424`、`sdk#57618`；准备 R2R/in-tree crossgen2 对齐。
2. **已完成落地项回归/推广**：
   - tzdata + `TZDIR`：API26 真机与 API20/23/26 容器已通过；12.0 bundle 升级到 r7/1.0.21 + Sdk pack 1.0.8 修复同版本 pack 跳过升级，`ohos-standard-full-build` r7 通过；11.0.2 等官方 packs 后回移。
   - API26 sorted-chain X.509 opt-in：保持 opt-in 默认 OpenSSL；`shim-ohos-check` hosted run `50787662331` 自动回归 API20/23/26 fallback 矩阵通过。
   - CA/trust bundle：`test/trust-probe` API26 真机 app/both 验证通过（自定义根/公共根/负向控制），API20/23/26 容器链矩阵 hosted run `50788219650` 通过。
3. **CI/环境**：`API20/23/26 DockerHarmony CI matrix` 已在 arm64 runner 运行（ICU loader/CLI/TZDIR/trust）；本地 QEMU/Podman VM 仍可复现；x64 CLI/ICU 与 self-hosted runner 仍待补。
4. **API20/23/26/API22 产品化**：HostApp AOT HAP、非共享 shell/bundle 已签名、安装并在 API26/API22 真机及 2026-12-31 云端 API20/API23 真机启动渲染；BlazorWebView/Maps/PlatformImage 产品 smoke、EXIF/benchmark 通过；PlatformImage host tests CI run `50934402137` success；后续补已记录 UI 降级项与完整本地 lab 交互矩阵。
5. **SDK/workload/Release**：r8/1.0.22（Sdk 1.0.9）已发布为 `ci-openharmony-workload-12-r8`，SDK 标准 workflow 已切 r8 pin，full build run `50960686167` **success**（2026-12-22，SDK tarball SHA-256 `ce5187c5a856c575c7cba46e80596113b33d584c6d38057a3001f3ba03e370b6`，artifact id `17506727307`）；r7/1.0.21 保留为历史 prerelease；正式 12.0 社区发布资产/pin/release notes/workload feed 收口继续；11.0.2 等官方 packs 后按 prep checklist 回移；清理旧 3.6.5 引用等 `#1863`。

### Phase 1：需要设备/CI/上游平台资源

6. 2026-12-31 已在 AGC 云端物理 API 20/23 真机完成核心门禁（HostApp AOT smoke+bench、ICU 72.1/74.2、TZDIR、trust/TLS、L7 R2R）；如后续需要，补本地持久设备上的完整 Controls UI/Appium、a11y/剪贴板/权限/持久化/soak/hello-web MTP/Kestrel 矩阵（API 22 仅为 band 兼容，API 26 已覆盖 74.2，不能替代 API20/23）。
7. 扩展 CI：self-hosted runner 上线/清理 queued `50542508474`（2026-12-22 又有新的 clean-machine runs 排队）；可选 arm64 GitHub Actions DockerHarmony 3-tag matrix；x64 验证；扩展上游 runtime community CI/PAL tests。
8. 诊断方案定案：API26/外部 runner 验证 EventPipe/dotnet-trace/崩溃报告；正式记录外部 attach ptrace/SOS 不支持范围、JIT app-internal `createdump -f` scoped 验证（2026-12-23 CI run `51343797080`）与外部 glibc runner 方案。
9. `#1863` OpenSSL 3.5.10 mirror/rebuild/digest 与 fork workflow digest 更新。

### Phase 2：需要 OpenHarmony 平台/产品/商业决策

10. JIT/ACL 合规路径：与 OpenHarmony/Huawei 确认 JIT ACL/发布 Profile；否则正式固定 release/mobile AOT-only。
11. 系统 trust store/API26 sorted-chain 完整策略（多根/CRL/OCSP/自定义时间/系统 cert store）与平台接口推动；否则保持 bundle CA + OpenSSL fallback 正式支持形态。
12. GSSAPI/Kerberos：若产品需要，在 prereqs/community 引入目标交叉编译 krb5/Heimdal；否则正式列为不支持（managed NTLM fallback）。
13. API21/22/24/25 镜像/设备与 arm32：如业务要求投入资源，否则正式声明不支持范围。
14. 原生 MediaKit/DRM/读屏/多窗完整语义：平台/厂商/设备专项，不属于 runtime 移植范围。

## 10. 最终判断

- **可按 OpenBSD 模式成立**：上游 runtime/sdk/Arcade 继续接收通用平台代码、测试与 CI；`IsOfficial=false`，由 fork/workload/SDK/社区分发 runtime/SDK/HAP/workload 资产。Microsoft 官方 OpenHarmony 二进制路线不存在，不应成为方案前提。
- **已经补齐并验证的关键缺口**：tzdata/`TZDIR`（API26 真机 + 2026-12-31 云端 API20/23 真机）、API26 sorted-chain X.509 opt-in 后端（本地矩阵）、CA bundle/trust 策略文档与云端 API20/23 真机 app/both 验证、API20/23 云端物理设备核心门禁（HostApp AOT smoke+bench、ICU 72.1/74.2、L7 R2R）、QEMU/Podman 容器环境恢复、Heimdal/MIT Kerberos 本地开发环境。
- **仍以降级/外部支持为主**：API20/23 X.509 公链走 OpenSSL；无 GSSAPI 走 managed NTLM；无合规 JIT 时 release AOT-only；无 ptrace 用外部 glibc runner；API20/23 物理设备核心门禁已由云端真机覆盖，2026-12-31 本地 follow-up 已覆盖 Appium/Controls gallery/权限矩阵/MTP 2/2/5 分钟 soak，剩余剪贴板 ACL 待审核/新 Profile、Entry 输入、Notifications shell、API22 Blazor 等失败/限制项；API21/24/25 只做配置级（API22 有 band 兼容真机实证）；HostApp/MAUI 产品 smoke 已覆盖 API20/23/26/API22，剩余 UI 限制、API review 按阶段补。
- **不能支持的红线**：Microsoft 官方 OpenHarmony binary packs、设备沙箱内外部 attach ptrace/SOS dump 与 AOT dump、无 ACL 的合规 JIT、API20 原生多级 X.509/CRL/OCSP、API21/24/25 在当前资产下的真实设备验证、arm32 当前交付、DockerHarmony 对 HAP/ArkUI/kernel 的覆盖；云端物理门禁记录以 `2026-12-31-ohos-api20-api23-device-results.md` 与签名 HAP 清单为准。

## 11. 相关证据索引

- `runtime-ohos/docs/plans/2026-12-20-ohos-openbsd-model-feasibility-api20-23-26.md`（上一版方案与 2026-12-21 实施进展）
- `runtime-ohos/docs/plans/2026-12-31-ohos-api20-api23-device-results.md`（2026-12-31 AGC 云端物理 API20/23 验证结果、签名 HAP SHA-256 清单与证据归档）
- `runtime-ohos/docs/plans/2026-12-31-ohos-local-pc-phone-test-results.md`（2026-12-31 本地 PC/API26 与手机/API22 扩展测试结果、fail/gap 与证据路径）
- `runtime-ohos/docs/plans/2026-12-11-ohos-x509-api20-optin-plan.md`（API20 opt-in 与 API26 sorted-chain 实现/矩阵）
- `runtime-ohos/docs/plans/2026-12-19-ohos-dockerharmony-api-matrix.md`
- `runtime-ohos/docs/plans/2026-12-17-ohos-target-icu-e2e.md`（ICU band 与验证历史）
- `runtime-ohos/docs/plans/2026-10-05-ohos-platform-limitations.md`
- `runtime-ohos/docs/plans/2026-09-01-ohos-syscall-audit.md`
- `runtime-ohos/docs/plans/2026-12-17-ohos-fork-only-ledger.md`
- `runtime-ohos/scripts/ohos-cert-probe/README.md` 与 `run-matrix.sh`
- `sdk-ohos/docs/plans/2026-12-11-ohos-12.0-readiness.md`
- `sdk-ohos/docs/plans/2026-12-17-ohos-fork-only-ledger.md`
- `ohos-workload/docs/12.0-openharmony-workload.md`（tzdata/TZDIR、PlatformImage P1、API22/API26 真机验证、workload 1.0.22/r8 已发布与 SDK pin 切换状态）
- `ohos-workload/docs/openharmony-hap-packaging.md`（CA trust、Host environment、TZDIR 章节）
- `maui-ohos/.github/workflows/openharmony-platformimage.yml`（PlatformImage host tests CI，run `50934402137`）
- `qemu-alpine-podman/matrix/RESULTS.md`（2026-12-21 QEMU/Podman 环境复验）
- 环境/上游证据：`dotnet/arcade#17948`、`dotnet/runtime#139424`、`dotnet/sdk#57618`、`dotnet/dotnet-buildtools-prereqs-docker#1863`、`dotnet/runtime#139497`（closed）
