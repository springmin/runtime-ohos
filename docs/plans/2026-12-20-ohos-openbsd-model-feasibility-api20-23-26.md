# OpenHarmony 对标 OpenBSD 模式：可行性分析与 API 20/23/26 分层方案

**日期:** 2026-12-20  
**目标:** 以 OpenBSD 的 upstream 社区平台模式为参照，结合当前 API 20/23/26 与本机/真机/容器条件，判断哪些能力可以补齐、哪些需要降级、哪些无法支持，并明确每项工作应落在哪一层。  
**性质:** 可行性分析/路线方案；不改变上游 PR、冻结分支或设备策略。

## 1. 结论摘要

OpenHarmony 已经具备“**上游源码平台使能 + 社区/fork 分发**”的基础：runtime 的 OpenHarmony build/RID/NativeAOT/ICU/ILCompiler 支持已部分合入，`IsOfficial=false`，Microsoft 也没有发布 OpenHarmony binaries 的计划（`dotnet/runtime#137243`）。因此对标 OpenBSD 模式是现实的，但目标应是：

- **上游 runtime/sdk 接受通用平台代码和标准源码构建/CI**，不要求 Microsoft 发布 OpenHarmony 官方二进制包；
- **fork/workload/SDK/社区层负责分发**：runtime/SDK packs、workload bundle、HAP 打包/签名、ICU/OpenSSL 资产、自签/安装器和产品默认值；
- **上游代码按平台契约显式化**：可审计的 `TARGET_OPENHARMONY`/平台条件、可维护的测试与 CI，不依赖隐含 Linux/musl 行为；
- **产品限制写清楚**：API 20/23/26 与本地设备支持矩阵、明确降级和不可支持项，不以“隐藏 workaround”冒充完整平台。

核心不可绕过项：

1. 官方 Microsoft OpenHarmony binary packs/SDK/installer：**不计划支持**，按 OpenBSD 模式由社区/fork/workload 分发。
2. 当前设备沙箱下 on-device ptrace/createdump/debugger core dump：**无法支持**；只能做外部 glibc runner/日志/可选 in-process crash report。
3. release/mobile 域无 OpenHarmony ACL/官方 JIT 契约时，合规 JIT：**无法支持**；发布形态应 AOT-only，JIT 依赖 debug/ACL/实验性 JITFORT。
4. API 20 原生 X.509 公有多级链/CRL/OCSP/多根证书：**平台 API 不支持**；只能 OpenSSL fallback；API 26 sorted-chain 可另做 opt-in。
5. 物理 API 20 设备上的 HAP/ArkUI/Ability/权限沙箱矩阵：**容器和 API 26 设备不能替代**，必须有物理 API 20 设备。
6. arm32（`openharmony-arm`）与 API 21/22/24/25 真实验证：**当前缺少设备/镜像/内核条件**，不能宣称支持。
7. DockerHarmony 容器只验证 userland/loader/CLI/ICU；不能验证 OpenHarmony kernel/seccomp、HAP 安装/启动、ArkUI/Ability、cert store/clipboard/hdc。

## 2. “OpenBSD 模式”参照定义与 OpenHarmony 对应关系

### 2.1 OpenBSD 在上游的模式

- `eng/PackageRids.props`：`openbsd-x64/openbsd-arm64` 为社区 RID，`IsOfficial=false`；
- 上游 runtime 有明确平台代码/构建分支：PAL/context/signal、System.Native、System.Net.Security.Native（Heimdal/GSSAPI）、corehost 等；
- 上游有 cross-build 平台矩阵/镜像（OpenBSD 7.9 cross image）；
- 平台能力依系统提供能力选择；没有的依赖/服务明确走 fallback 或不支持；
- 微软不把它当成与 Windows/macOS 同级的官方二进制发行承诺；社区/外部负责分发与产品包装。

### 2.2 OpenHarmony 对标目标

| OpenBSD 模式要素 | OpenHarmony 对应做法 |
| --- | --- |
| `IsOfficial=false` 社区 RID | 已符合：`openharmony-x64/arm64/arm` 均 `IsOfficial=false`；目标不是游说 Microsoft 发官方 binary packs |
| 上游平台代码 + 标准源码构建 | 已合入 build/RID/native libs/NativeAOT/ILCompiler/ICU 等；继续补齐平台条件、测试、CI 与 R2R/SDK 工具链 |
| 上游 CI 平台矩阵 | 当前只有 `runtime-community.yml` 的 `openharmony_arm64` `clr.runtime+libs.native`；扩大到平台/库测试和 x64/arm64 验证 |
| 明确平台依赖与缺口 | OpenHarmony 没有 app-visible 系统 OpenSSL、无 krb5/gssapi、无系统 zoneinfo 可读、ptrace 受限；需要资产/降级/不支持契约 |
| 产品打包/发行在外部层 | HAP/ArkUI shell/NAPI host/签名/selfsign/静态 OpenSSL/ICU 资产留在 `ohos-workload`/`sdk-ohos`/fork；不推给上游核心 |
| 不把“可构建”夸成“官方完整支持” | 对外状态明确区分 dev/pre-release、社区支持、API/设备覆盖和未支持项 |

## 3. 当前本机/设备/验证条件基线（2026-12-20）

| 环境 | 实测/记录状态 | 对方案的含义 |
| --- | --- | --- |
| 当前宿主 | HarmonyOS localhost，HongMeng Kernel 1.13.0，aarch64 GNU/Linux | 宿主本身就是受限 OpenHarmony 环境，JIT/W^X/ptrace/sandbox 与 Linux 桌面不同 |
| hdc/设备 | `hdc list targets` = `127.0.0.1:44041`；对应 HAD-W24/HAD-W32，HarmonyOS 7.0.0.130，**API 26**，aarch64 | API 26 可做真机 HAP/CLI/ICU/X.509/device 测试；不能安装 API 20-target HAP（`code:9568297`） |
| API 20/23/26 用户态 | QEMU TCG + Podman DockerHarmony `6.0`(API20)/`6.1`(API23)/`7.0`(API26) 已有证据：`qemu-alpine-podman/matrix/RESULTS.md`、`2026-12-19-ohos-dockerharmony-api-matrix.md` | 只覆盖 userland/ICU loader/CLI/globalization/MSBuild band；无 HAP/ArkUI/Ability/cert store/clipboard/hdc/OHOS kernel |
| 当前 shell 容器工具 | 2026-12-21 已恢复验证：`brew` 安装的 QEMU 11.1.4（`~/.harmonybrew/opt/qemu`）启动 `qemu-alpine-podman` 的 Alpine Linux 7.3.9 VM；VM 内 Podman 6.2.1 运行 `quay.io/libpod/alpine` 输出 `hello-from-podman`；镜像/ICU/CLI 资产仍在 `qemu-alpine-podman/disk.img`。宿主仍无 Podman formula，VM 启动约 10s（非交互管道需延迟输入）。 | 复跑容器矩阵可直接使用该 QEMU+Podman VM；CI 仍可用 arm64 runner 或扩展工作流 |
| 物理 API 20 设备 | 无 | API 20 HAP/ArkUI/Ability/权限沙箱完整矩阵无法完成；需设备采购/借用 |
| API 21/22/24/25 | 无设备/无官方容器镜像；只有 MSBuild band 配置级验证 | 不能宣称实际运行支持；需要构建对应系统镜像/设备或继续标注 configuration-only |
| 12.0 SDK/资产 | 本机有 `/storage/Users/currentUser/sdk12-minimal-test`、`/storage/Users/currentUser/ohos-aot-static-openssl-12.0.0-3.5.10-pic`；宿主也装有 .NET 11.0.101 SDK；minimal 12 SDK 在宿主直接 `--info` 可能需要 ICU wrapper/env | 本机可做 SDK/CLI/静态 AOT 实验；HAP/设备验证仍需 API26 hdc 或 API20 设备 |
| GitHub/上游 | self-hosted runner offline，clean-machine scheduled run `50542508474` 仍 queued；`#1863` mirror 404 | 自动化/镜像发布依赖外部条件；本地可先做不依赖 runner 的盘点和实验 |
| 已确认 API band | API 20/21/22 -> ICU 72.1，platform band 20.0；API 23/24/25/26 -> ICU 74.2，boundary 由 MSBuild `_OpenHarmonyApiBelow23` 控制（API23 起按 74.2 band） | API 23 是 ICU/平台 band 边界；API 20 workaround override 仍不能替代真实 API20 验证 |

## 4. API 20 / 23 / 26 能力与验证现状矩阵

| 能力 | API 20（6.0 / ICU 72.1） | API 23（6.1 / ICU 74.2） | API 26（7.0 / ICU 74.2，本机真机） |
| --- | --- | --- | --- |
| 用户态/CLI/ICU loader/globalization | 容器验证通过（LoadICU=1、cultures=819）；API26 设备 ICU72 override 也通过 | 容器验证通过（cultures=860、box band 边界） | 真机验证通过（cultures=860） |
| HAP/ArkUI/Ability/权限沙箱 | **缺物理 API 20 设备**；API26 设备拒装 API20 HAP | 无物理 API23 设备/无 HAP 矩阵证据（只有容器 userland） | 真机可做 API26 HAP/Ability/ArkUI/权限测试；部分服务当前镜像缺失（见降级项） |
| 原生 X.509 (`OH_NetStack_CertVerification`) | 只支持自签/直接根/单证书 blob；多级链、多根、CRL/OCSP、自定义时间不支持；只能 opt-in，默认 OpenSSL | 平台接口能力未单独验证；默认可按 OpenSSL fallback | API 26 sorted-chain API 存在；fork opt-in 后端已于 2026-12-21 实现并本地 API26 矩阵通过（多级自定义根成功）；系统信任库多根歧义保守回退 OpenSSL；默认仍 OpenSSL |
| trust store | 无 app-visible 系统 CA 标准化；workload/HAP 自备 `trust.json`/`trust-ca.pem` | 同左；容器无系统 cert store 服务 | 同左；系统服务/对象能力不等于通用 .NET CA store |
| tzdata / TimeZoneInfo | `TZDIR` 可注入；当前宿主 `/system/usr/share/zoneinfo` 不可读/应用沙箱失败；需随 HAP/SDK 带 tzdata。workload 1.0.7 已实现 `OpenHarmonyTzDataDir` -> `tzdata.zip` -> shell 解压到 `filesDir/tzdata` -> host 导出 `TZDIR` | 同左；容器可验证 `TZDIR` 资产 | 实现与 host/打包单测、宿主 .NET `TZDIR` 验证通过；API26 真机 HAP 已签名安装并启动复验通过（`Europe/Berlin` 偏移 02:00、DST=True、419 zones，二次启动跳过解压） |
| GSSAPI/Kerberos/System.Net.Security.Native | 无系统 krb5/gssapi，跳过 native；managed NTLM fallback。本机开发环境已有 MIT krb5 1.22.2_2 与 Heimdal 7.8.0（brew keg-only，含 `gssapi.h`/`libgssapi.so`/`libkrb5.so`） | 同左；开发环境具备头文件/库但目标 OHOS 交叉构建/随包分发未做 | 同左；API 版本不改变目标系统依赖缺失 |
| NativeAOT/clean-machine/静态 OpenSSL 3.5.10 | 通用构建/clean-machine 路径可用（fork feed/SDK 组合） | 同左；无独立 API23 设备证据 | API26 真机 clean-machine/CLI/HAP probe 验证已存在 |
| W^X/JIT | 发布默认 AOT；debug/ACL/JITFORT 受限；匿名 RWX/隐藏 prctl | 同左 | 同左；release/手机域 ACL 未获批 |
| createdump/ptrace/debug | 设备 sandbox ptrace 不可用；无 on-device dump 闭环 | 同左 | 同左；外部 glibc runner/日志为当前替代 |
| `dotnet-aot` SDK helper | 未启用；managed muxer fallback | 同左 | 同左；SDK `_DotnetAotTargetOSSupported` 不含 openharmony |
| 容器验证范围 | 仅 userland/loader/CLI/ICU/MSBuild band；无 HAP/ArkUI | 同上；无 HAP/系统服务 | 容器只能 userland；真机可 HAP，但容器不能验证 kernel/seccomp |

## 5. 可行性分类

### 5.1 可补齐（可行，需要开发/验证/上游评审）

| # | 能力/工作 | 适用 API | 落点层 | 可行方案与前提 |
| --- | --- | --- | --- | --- |
| C1 | Arcade `NativeAotSupported` 移除与 `eng/common` 同步、gate-guard 回归 | 全 API | upstream Arcade + fork 消费仓 | `dotnet/arcade#17948` review/merge 后同步；已有 18-case 属性矩阵与 rollout checker |
| C2 | target-OS/R2R/RID 列表对齐，清理 SDK/workload 本地 mirror/overlay | 全 API | upstream runtime + upstream SDK + fork SDK/workload | 推进 `dotnet/runtime#139424`、`dotnet/sdk#57618`；合入后清理 mirror；同步 `PortableRuntimeIdentifierGraph` 与 SDK Known* 列表 |
| C3 | OpenHarmony in-tree R2R/Crossgen2 默认化 | 全 API | upstream runtime/sdk + fork runtime/sdk | 完成 target-OS 对齐与 in-tree crossgen2 构建/验证，逐步移除 `OpenHarmonyInTreeR2R`/out-of-tree overlay；需要 API26/容器多 band 验证 |
| C4 | 扩展上游 CI/测试覆盖面（PAL tests、libraries 基础测试、x64/staging） | 全 API | upstream runtime + CI/infra | 维持 `clr.runtime+libs.native`，增加 PAL/System.Native 等可跑测试与 x64 cross-build；需要 arm64 runner/容器与 upstream CI 接受 |
| C5 | NativeAOT `dotnet-aot` SDK layout 支持（可选/相对 macOS 补齐） | 全 API | upstream SDK/fork sdk | 在 `src/Layout/Directory.Build.props` 加入 openharmony host/supported 条件并验证 `dotnet-aot` publish；注意 OpenBSD 同样未启用，OpenBSD 模式下可暂不阻塞，先以 managed muxer fallback 为降级 |
| C6 | API 26 原生 sorted-chain X.509 后端（opt-in） | **仅 API 26+** | fork runtime native crypto（可向上游提案） | 使用 `OH_NetStack_CreateAndVerifySortedCertChain`（API26）扩展 opt-in X509；需 API26 真机/权限验证；API20/23 不能使用该 API，继续 OpenSSL fallback |
| C7 | CA/trust store 资产方案（随应用/HAP bundle CA、配置 OpenSSL CA 路径） | 全 API | workload/SDK（runtime 不新增公共 ABI） | 通过 `trust.json`/CA PEM、OpenSSL default paths 或 HAP staging 提供可审计 CA 集；不依赖容器/system cert store；需明确信任策略与更新流程 |
| C8 | tzdata bundle + `TZDIR` | 全 API | workload/SDK/HAP host | `.NET Unix NonAndroid` 原生支持 `TZDIR`；在 HAP 中打包 zoneinfo 并由 `openharmony_host`/SDK 设置 `TZDIR`，API20/23/26 容器与 API26 真机验证 `TimeZoneInfo.FindSystemTimeZoneById`；无需修改 CoreLib |
| C9 | API26 HostApp 真机安装/HAP 验证路径（非共享 shell/bundle identity 或 API26 目标） | API 26 | MAUI fork + workload + device test | 构建非共享 bundle/shell 或 API26-target HAP，签名后在 API26 真机安装运行；API20 target HAP 安装仍需物理 API20 设备 |
| C10 | MAUI 产品实现补齐：Maps/BlazorWebView/PlatformImage 产品路径 | API 26（API20 视设备） | maui-ohos/平台层 | 在 MAUI 分支实现真实平台 handler/薄 proxy，而非 probe fallback；需产品 API/UX 决策和真机测试 |
| C11 | 12.0 社区/OpenBSD 式分发收口：正式 12.0 资产、pin 切换、release notes、workload feed/OpenHarmony 组织迁移 | 全 API | fork sdk/workload/OpenHarmony 分发层 | 官方 Microsoft 不发，社区/fork 可发布；需 `versions.env` 产品 pin 切换、r5/1.0.19 后续版本冻结、SHA 校验、发布说明；11.0.2 等官方 packs 后单独处理 |
| C12 | API 20/23/26 DockerHarmony CI 矩阵工作流（userland 部分） | API20/23/26 | fork CI/workload | 现有 QEMU/Podman 本地证据可提升为可选 arm64 CI matrix（挂载 ICU、运行 native loader/CLI probe）；不能替代 HAP/物理设备 |
| C13 | GSSAPI/Kerberos 可选移植 | 全 API | prereqs/community + upstream native libs | 若产品需要，可在 prereqs 交叉编译 krb5/Heimdal 并提供 `System.Net.Security.Native`；成本高、需安全维护；不在核心路线则明确降级/不支持 |
| C14 | x64 用户态/CLI 验证 | API 26 容器（amd64 main image） | runtime/sdk CI + container | DockerHarmony `main`/API26 有 amd64 镜像，可做 CLI/ICU/loader 验证；x64 物理 HAP/设备仍缺；x64 runtime pack 需 build/CI 验证 |

### 5.2 有降级方案（可工作但不完整/非目标形态）

| # | 限制/缺口 | 降级方案 | 落点层 | API 影响 |
| --- | --- | --- | --- | --- |
| D1 | OpenSSL 静态默认/无系统 OpenSSL/app-visible OpenSSL 缺失 | 继续静态 OpenSSL 3.5.10 LTS + PIC，随 runtime pack/应用链接；`StaticOpenSslLinking` + `build-local.sh` 上游通用路径；fork/workload 保留 direct archive 复用/`StaticOpenSslCryptoArchive` override | fork runtime + workload + SDK | API20/23/26 通用；上游不承担 static OpenSSL 发行策略 |
| D2 | API20/23/26 无通用系统 CA/trust store 服务 | HAP/workload bundle 受控 CA 集 + OpenSSL CA store；原生 OH X509 opt-in（API20 仅 direct/self-signed，公链走 OpenSSL） | workload/SDK + fork crypto | API20/23 用 OpenSSL fallback；API26 渐进 opt-in sorted-chain |
| D3 | `OH_NetStack_CertVerification` 不支持公链/多根/CRL/OCSP/自定义时间 | 保持 OpenSSL fallback；不为不支持输入拼接多证书 blob（避免 SIGSEGV）；文档明确不支持矩阵 | runtime fork opt-in + workload 文档 | API20/23/26 默认 OpenSSL；API26 sorted-chain 另做 |
| D4 | tzdata/zoneinfo 未随系统可读 | 随 HAP/SDK bundle tzdata + `TZDIR`；未提供资产时保持 UTC/`TimeZoneNotFoundException` 并明确错误 | workload/SDK host | API20/23/26 全适用；容器/真机可验证 |
| D5 | 缺 GSSAPI/Kerberos/`System.Net.Security.Native`（无 krb5/gssapi） | 使用 managed NTLM/无原生 GSS 路径；对有 Kerberos/Negotiate 需求的应用明确不支持/外部服务；可选后续移植 Heimdal/krb5 | runtime native + prereqs/community（可选） | 全 API；OpenBSD 有 Heimdal、macOS 有 GSS Framework，OpenHarmony 无 |
| D6 | W^X / JIT 无合规公开路径 | 发布默认 AOT；JIT 仅 debug/ACL/JITFORT 实验或 glibc x64 宿主调试；运行时 `DOTNET_EnableWriteXorExecute=0`；在 schema 中标记非合规 | OpenHarmony 平台/ACL + runtime fork | API20/23/26 均受限；ACL 未获批的手机/release 形态 |
| D7 | on-device ptrace/createdump/debugger 不可用 | 外部 glibc x64 runner/core dump 分析；hilog/宿主日志；可探索 in-process crash report/EventPipe 但非完整 dump；`createdump` 仅随设备外部使用不了时降级 | external runner + runtime diagnostics（探索） | 全 API；不能声称 on-device dump 支持 |
| D8 | R2R in-tree 未默认化 | 保持 IL-only/out-of-tree stock-crossgen2 overlay 产出 R2R images；跨 OS/容器完成验证后再开启 in-tree | fork runtime/sdk + upstream alignment | 全 API；影响启动性能/发布形态，不是功能阻断 |
| D9 | `dotnet-aot` 未启用 | SDK managed muxer/`dotnet.dll` fallback；`dotnet-aot` 作为可选能力后续实现；与 OpenBSD 同类现状 | sdk fork/upstream SDK | 全 API；相对 macOS 缺 native AOT helper |
| D10 | API21/22/24/25 无真实验证 | 用 API20/23/26 容器 + MSBuild band 边界验证作为配置/用户态代理；不得宣称这几个 API 已实机验证 | CI/workload docs | 21/22/24/25 仅配置级；20/23/26 已有用户态证据 |
| D11 | 物理 API20 缺设备/API20 HAP 在 API26 拒装 | API20 只做容器 userland/ICU/CLI/loader 和 API26 override；HAP/ArkUI/Ability 在 API26 真机做 API26 目标验证；API20 完整矩阵标记待设备 | workload/MAUI/device lab | API20 HAP 矩阵必须物理 API20；API26 HAP 可做 |
| D12 | HostApp/MAUI 产品层缺口（Maps/BlazorWebView/PlatformImage、HAP 未真机安装） | probe 分支交付/unsigned gate/本地 debug profile verify-app；API26 真机安装路径补齐后降级解除；Maps/Media 使用 fallback（ArkWeb/HLS/平台 proxy） | maui-ohos + workload | API26 可逐步补齐；API20 视设备；MediaKit 原生/DRM 无则降级 |
| D13 | MediaKit/DRM/剪贴板触屏/无障碍动作/多窗限制 | ArkWeb HLS/MediaElement fallback（DRM/EME 不支持）；键盘 Ctrl+V 替代触屏粘贴；a11y 动作需外部读屏设备；多窗按平台上限/降级策略 | workload/MAUI/OpenHarmony platform | 当前 API26 真机/镜像；不是 runtime 核心修复 |
| D14 | OpenSSL 3.5.10 prereqs 镜像/旧 3.6.5 workflow 断言 | 标准 12.0 CI/脚本继续源码构建 3.5.10 LTS；旧 11.x/历史 workflow 保留 3.6.5 标注；等待 `#1863` mirror/rebuild 后清理 | prereqs-docker + fork CI | 全 API；#1863 是外部维护者动作 |
| D15 | upstream official runtime/SDK/workload packs | 按 OpenBSD 模式由 fork/workload/community feed 分发 runtime/SDK/HAP/workload，带完整 SHA/签名校验；不作为 Microsoft 官方支持宣传 | fork/workload/SDK + community release | 全 API；`#137243` not planned，官方二进制路线不存在 |

### 5.3 不能支持（当前条件下不可行/平台不允许/不能宣称）

| # | 项 | 原因 | 是否可能改变 | 正确对外口径 |
| --- | --- | --- | --- | --- |
| N1 | Microsoft 官方发布 OpenHarmony runtime/aspnetcore/SDK/workload packs/installers | `dotnet/runtime#137243` 明确 no plans to publish OpenHarmony binaries；`#132866` 未定案 | 不应依赖；若生态策略改变另议 | 社区/OpenBSD 模式：`IsOfficial=false`，由 fork/workload/社区提供 |
| N2 | 当前设备沙箱下的 on-device ptrace/createdump/debugger/SOS core dump | OpenHarmony seccomp 限制 ptrace/process_vm_readv 等；设备策略不可 runtime 绕过 | 需 OpenHarmony 平台放宽/提供调试接口或专用签名域 | 明确不支持；使用外部 glibc runner/可选日志/受限 crash 模式 |
| N3 | 无 ACL/无公开 API 的 release/mobile 合规 JIT | 平台拒绝匿名/文件 RX；JITFORT 是隐藏 prctl，非调用者隔离；release 域/手机域 ACL 未批准 | 需 OpenHarmony 官方 ACL/API 与发布 Profile | release/手机默认 AOT-only；不能承诺通用 JIT |
| N4 | API20 平台原生 X.509 公有多级链、CRL/OCSP、自定义验证时间/多信任锚 | `OH_NetStack_CertVerification` 仅支持单证书 blob/直接根；拼接多证书会 SIGSEGV；API26 sorted-chain API 也不覆盖所有策略 | API26 可增加 sorted-chain 子集；API20 不能靠该 API | API20 公链/策略必须 OpenSSL fallback；原生仅 opt-in 限制子集 |
| N5 | 在 API26 真机安装/运行 API20-target HAP | 系统拒绝旧 API SDK：`code:9568297` | 需要物理 API20 设备或改为 API26 target HAP | API20 HAP 矩阵需物理 API20 设备；API26 设备只验证 API26 target |
| N6 | DockerHarmony 容器验证 OpenHarmony kernel/seccomp/sandbox/HAP/ArkUI/Ability/cert store/clipboard/hdc | 容器使用宿主 Linux kernel，无 ArkUI/Ability/HAP/BMS/系统服务，且无 OHOS kernel | 容器种类本身不可能覆盖；只能真机/专门系统仿真 | 容器只声明 userland/ICU/CLI/loader 覆盖 |
| N7 | API 21/22/24/25 真实设备/容器运行验证（当前资产） | 无对应系统镜像/设备；DockerHarmony 仅 6.0/6.1/7.0(API20/23/26) | 可自行构建对应镜像/获取设备（重成本 ~300GB 源、~71GB 源码）或等上游镜像 | 目前只能 configuration-level/MSBuild boundary；不宣称已运行验证 |
| N8 | arm32 `openharmony-arm` 真机/交付验证 | 当前设备/内核/工具链不支持 32 位 ELF，已 PARKED | 需 32 位设备/sysroot/工具链 | 不发 arm32；仅声明 RID 占位，不宣称支持 |
| N9 | 当前镜像上的原生 MediaKit/DRM/EME/MPEG-4P2 等平台媒体能力 | 当前镜像无 MediaKit（`media-kit=missing`）；DRM/EME 需 HMS/权益与设备支持 | 需 HMS/厂商设备与产品授权；非 runtime 移植可解 | 用 ArkWeb/HLS fallback；明确不支持 DRM/EME/原生 MediaKit |
| N10 | 当前镜像/无读屏服务下无辅助的 a11y 动作 e2e、无系统服务时触屏剪贴板、自由窗语义全量 | 系统 `accessible=0`/服务未开放、粘贴板读需 system_basic ACL、自由窗平台语义缺失 | 需要 stock OH/读屏设备/ACL/OEM 预装或新 API | 记录为平台/镜像限制；键盘 Ctrl+V/已支持子窗作为降级 |

## 6. 能力 → 实施层映射

| 层 | 应承担工作 | 不应承担 |
| --- | --- | --- |
| **upstream runtime (`dotnet/runtime`)** | OpenHarmony 通用平台代码：RID/build/PAL/native libs guards、ICU loader、ILCompiler native sources、NativeAOT build integration、crossgen2 target list、PAL/库测试和 CI 接入 | 官方 binary packs 承诺、静态 OpenSSL 3.5.10 资产分发、HAP/签名/沙箱默认值、私人 ACL/JITFORT 策略 |
| **upstream SDK (`dotnet/sdk`)** | 通用 SDK enablement：RID/known pack/crossgen2 resolver 列表、build/layout 通用条件、`dotnet-aot` 平台支持（若接受）、CI 覆盖 | OpenHarmony 专属安装器/签名/沙箱/HAP 默认值；产品 workload manifest |
| **upstream Arcade** | `NativeAotSupported` 去除 OpenHarmony unsupported entry（`#17948`）及 `eng/common` 同步 | OpenHarmony 专属 gate/workaround |
| **fork runtime (`runtime-ohos`)** | 暂未上游的 OpenHarmony 平台使能、static OpenSSL direct archive hook/`StaticOpenSslCryptoArchive` override、OpenHarmony X.509/PalTls opt-in、平台经验证的 guard/fallback、调试/诊断实验、12.x/11.x 代码同步 | 产品发行策略、HAP 打包、自签/安装器、arkts shell |
| **fork SDK (`sdk-ohos`)** | SDK 构建/打包/自签/安装 profile、RID graph mirror、ICU asset staging、标准产品流水线、workflow 默认 pin、SDK CLI ICU wrapper、11.0.2 回移 | 通用 runtime 平台逻辑重复实现、HAP 打包/签名默认值（已在 workload） |
| **workload (`ohos-workload`)** | HAP/ArkUI shell/NAPI host、OpenHarmony TFM/Ref/Runtime/Sdk/Templates、ICU 资产/transport、CA/trust 资产、tzdata bundle/`TZDIR`、签名/DEVCOMPAT、HostApp 壳、workload feed/manifest | 实现 CoreCLR/NativeAOT 内核修复替代品 |
| **MAUI (`maui-ohos`)** | Maps/BlazorWebView/PlatformImage/HostApp 产品实现、MAUI 平台 handler、MAUI 测试资产/真实 HAP | 通用 runtime/SDK 平台 bug 绕过 |
| **external / OpenHarmony platform / infra** | 物理 API20 设备、API21-25 镜像/设备、JIT ACL/API、ptrace/dump 调试接口、系统阅读/媒体/剪贴板服务、OpenSSL 3.5.10 mirror/rebuild (#1863)、self-hosted runner/CI 网络 | 把平台不可用说成 runtime 可修复 |
| **CI / release infra** | arm64 API20/23/26 DockerHarmony userland/ICU matrix、API26 设备 job、x64 container、upstream community CI leg、发布 SHA/签名/校验清单 | 在 DockerHarmony 中伪造 HAP/ArkUI/Ability/kernel 覆盖 |

## 7. API 20/23/26 里程碑与建议顺序

### Phase 0：现在即可推进（不依赖物理 API20/API21-25/新 OS API）

1. **对标 OpenBSD 模式固定边界**：
   - Upstream runtime/sdk 只接收通用平台代码/CI/test/integration；
   - 保留 `IsOfficial=false` 社区 RID 定位；
   - fork/workload/SDK 承担静态 OpenSSL、HAP、签名、自签、ICU/CA/tzdata 资产和产品化；
   - 在文档/支持页明确 API 20/23/26 支持级别和降级。
2. **完成上游收口**：`#17948` merge + `eng/common` sync；推进 `#139424`/`sdk#57618`；准备 R2R/in-tree crossgen2 对齐。
3. **补齐 API 20/23/26 可本地验证的通用能力**：
   - tzdata bundle + `TZDIR`（workload/SDK；容器/API26 真机验证）；
   - CA/trust store bundle 策略（workload/SDK；OpenSSL trust path 验证）；
   - API26 sorted-chain X.509 opt-in 设计/实现（API26 真机；API20/23 明确 OpenSSL fallback）；
   - API20/23/26 DockerHarmony CI matrix 工作流（userland/ICU/CLI）。
4. **API26 真机产品化**：
   - API26-target HostApp/HAP 非共享 shell/bundle identity 安装验证；
   - MAUI Maps/BlazorWebView/PlatformImage 产品路径及 API26 验证；
   - 记录当前设备服务不可用项（read-screen/MediaKit/粘贴板触屏等）为降级。
5. **SDK/workload/Release**：
   - 12.0 社区 release 资产/版本 pin/release notes/workload feed 收口；
   - 11.0.2 等官方 packs 后按 prep checklist 回移；
   - 清理 3.6.5 旧 workflow/镜像引用（等 #1863）。

### Phase 1：需要设备/CI/上游平台资源

6. **获取物理 API 20 设备**：完成 API20 HAP/ArkUI/Ability/权限/签名/hdc 矩阵；验证 ICU72.1。
7. **恢复/扩展 CI**：self-hosted runner 上线（清理 queued `50542508474`）；可选 arm64 GitHub Actions DockerHarmony 3-tag matrix；x64 DockerHarmony `main`/API26 userland 验证；扩展上游 runtime community CI/PAL tests。
8. **诊断方案定案**：在 API26/外部 runner 验证 EventPipe/dotnet-trace/崩溃报告可行性；正式记录 createdump/ptrace 不支持范围与外部 glibc runner 方案。
9. **GitHub/镜像基础设施**：`#1863` OpenSSL 3.5.10 mirror 上传/镜像 rebuild/digest；更新 fork 工作流 digest；清理 3.6.5 断言。

### Phase 2：需要 OpenHarmony 平台/产品/商业决策

10. **JIT/ACL 合规路径**：与 OpenHarmony/Huawei 确认 JIT ACL/发布 Profile；否则正式固定 release/mobile AOT-only。
11. **系统 trust store/API26 sorted-chain/系统 cert store**：推动 OpenHarmony 提供 app-visible 证书/信任接口并接入；否则以 bundle CA + OpenSSL fallback 作为正式支持形态。
12. **GSSAPI/Kerberos**：若产品需要，在 prereqs/community 引入 krb5/Heimdal；否则正式列为不支持（managed NTLM fallback）。
13. **API21/22/24/25 镜像/设备与 arm32**：如业务要求，投入资源构建镜像/设备或正式声明不支持范围。
14. **原生 MediaKit/DRM/阅读服务/多窗完整语义**：平台/厂商/设备专项，不属于 runtime 移植范围。

## 8. 对 OpenBSD 模式的最终判断

- **可以按 OpenBSD 模式成立**：OpenHarmony 已具备上游源码 build/RID/部分 NativeAOT/ICU/ILCompiler 接入，继续补齐通用平台代码、CI/tests、R2R/target list 与上游评审即可；`IsOfficial=false` 社区分发与 Microsoft 不发官方 binaries 并不矛盾。
- **不能照搬 macOS 的“官方完整平台”目标**：在 `#137243` no plans 的前提下，不应把 Microsoft 官方 packs/installer/完整诊断/系统信任链作为路线前提；应明确为 **community-supported with downstream product layer**。
- **最关键的补齐点**（按可行性）：tzdata/TZDIR、CA bundle、API26 sorted-chain X.509 opt-in、API26 HAP/HostApp 真机化、DockerHarmony CI matrix、上游 target-OS/R2R/CI 对齐。
- **最关键的降级点**：API20/23 X.509 公链走 OpenSSL；无 GSSAPI 走 managed NTLM；无合规 JIT 时 release AOT-only；无 ptrace 用外部 glibc runner；API20 HAP 待物理设备；API21-25 只做配置级声明。
- **最关键的不可支持项**：Microsoft 官方 OpenHarmony binary packs、设备沙箱内 ptrace dump、无平台 ACL 的合规 JIT、API20 原生多级 X.509/CRL/OCSP、API21-25 在现有资产下的真实验证、arm32 当前交付、容器覆盖 HAP/ArkUI/kernel。

## 9. 实施进展（2026-12-21）

- **本机环境补齐**：`brew` 安装 Heimdal 7.8.0（带入 `lmdb 1.0.3`，keg-only）后头文件/库齐全；
  QEMU 11.1.4 + Google `qemu-alpine-podman` VM 已重新启动验证，Podman 6.2.1 容器运行成功。
- **API 26 sorted-chain X.509 opt-in（C6，已完成 fork 实现与本地 API26 矩阵）**：
  `runtime-ohos` 扩展 `openharmony_x509.c`/`pal_x509.c`，自定义根 + 中间证书走
  `OH_NetStack_CreateAndVerifySortedCertChain`；自签/直接根/三级链、过期/未生效、untrusted
  与 TLS 1.3 回退结果均与 OpenSSL 一致；API20/23 无该符号继续原 narrow fallback。系统
  信任库多根/歧义场景保守回退 OpenSSL。
- **tzdata bundle + TZDIR（C8，已完成 workload/host 实现与本地测试）**：
  `OpenHarmonyTzDataDir` 在 1.0.7 Sdk pack 中生成确定性 `resources/rawfile/tzdata.zip`；
  headless/UI ArkTS shell 解压到 `filesDir/tzdata` 并写 marker；`host_environment.c` 在
  `<filesDir>/tzdata` 含 `UTC`/`Etc/UTC` 时导出 `TZDIR`。`selftest-host-environment`（29/29）、
  `selftest-12-workload`（38/38）、HAP 构建（646 个 zoneinfo 文件，`tzdata.zip` 310,295 B）、
  host .NET `TimeZoneInfo`（`Europe/Berlin` 夏时制偏移 02:00，419 zones）通过；API26 真机
  HAP 已签名安装并启动复验通过：首启日志 `time-zone data ready in
  /data/storage/el2/base/haps/entry/files/tzdata`，托管探针输出
  `TZPROBE tzdir=.../files/tzdata id=Europe/Berlin offset=02:00:00 dst=True zones=419`，
  二次启动无解压日志且结果一致。CA/trust bundle 策略已在
  `openharmony-hap-packaging.md` 的 "CA trust (OpenSSL)" 明确为 `both`/`app` 两档。
- **仍待推进**：DockerHarmony API20/23/26 CI matrix 工作流已新增（`ohos-workload/.github/workflows/ohos-dockerharmony-matrix.yml`，等待首次 hosted-arm64 运行）、API20/23
  sorted-chain fallback 已完成容器回归（DockerHarmony 6.0/6.1/7.0 注入 fake single-cert `libnet_ssl.so`）、物理 API20 设备。

## 10. 相关证据索引

- `runtime-ohos/docs/plans/2026-12-20-ohos-os-porting-gap-vs-macos-openbsd.md`
- `runtime-ohos/docs/plans/2026-12-17-ohos-target-icu-e2e.md`
- `runtime-ohos/docs/plans/2026-12-19-ohos-dockerharmony-api-matrix.md`
- `runtime-ohos/docs/plans/2026-10-05-ohos-platform-limitations.md`
- `runtime-ohos/docs/plans/2026-09-01-ohos-syscall-audit.md`
- `runtime-ohos/docs/plans/2026-12-11-ohos-x509-api20-optin-plan.md`
- `runtime-ohos/docs/plans/2026-12-18-ohos-nativeaot-unsupported-removal-plan.md`
- `runtime-ohos/docs/plans/2026-12-17-ohos-fork-only-ledger.md`
- `sdk-ohos/docs/plans/2026-12-11-ohos-12.0-readiness.md`
- `sdk-ohos/docs/plans/2026-12-17-ohos-fork-only-ledger.md`
- `ohos-workload/docs/12.0-openharmony-workload.md`
- `ohos-workload/docs/openharmony-hap-packaging.md`
- 本机/容器证据：`qemu-alpine-podman/matrix/RESULTS.md`、`docs/ohos-glibc-runner-setup.md`
- 上游 PR 状态：`dotnet/arcade#17948`、`dotnet/runtime#139424`、`dotnet/sdk#57618`、`dotnet/dotnet-buildtools-prereqs-docker#1863`、`dotnet/runtime#139497`（closed）
