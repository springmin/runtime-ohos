- 创建时间: 2026-12-29
- RFC（请求评论） PR: https://gitcode.com/openharmony/community/pull/1831
- Issue: openharmony/community#369（https://gitcode.com/openharmony/community/issues/369）
- 发起人: 待招募（需要对应领域 SIG/PMC 的 Committer 或 Leader）
- 状态: 草案（已提交 OpenHarmony 社区 RFC PR，待评审）

# OpenHarmony 上的 .NET runtime / SDK / ASP.NET Core / MAUI 支持与社区维护

## 概括

本 RFC 提议 OpenHarmony 社区接收并共同维护 OpenHarmony 上的 .NET 平台支持，包括
`dotnet/runtime`、`dotnet/sdk`、`dotnet/aspnetcore`、MAUI 平台切片以及共享的
`ohos-workload` 平台层。

方案采用 **OpenBSD 式 `IsOfficial=false` 社区支持 + 下游产品层**：上游 .NET 仓库承载
通用平台使能代码；OpenHarmony 社区/SIG 指定维护者、仓库、workload feed、签名和发布
责任；平台相关发行、HAP 打包/签名、ICU/TZDIR/CA 资产和生命周期测试由社区或指定下游
维护。

本 RFC 不以要求 Microsoft 发布官方 OpenHarmony 二进制包为前提，不改变
`Microsoft.Maui` 公共 API 的最终裁定（D1–D4 仍由 `dotnet/maui#42384` API board 处理），
也不要求修改 OpenHarmony 系统 trust store。

## 目的

当前通用平台使能已在 `.NET` 上游持续推进（例如 OpenHarmony RID/PAL/native libs、
ICU loader、NativeAOT/ILCompiler、ASP.NET Core RID 支持等），但 OpenHarmony 专属的
workload、SDK 安装、HAP 打包/签名、静态 OpenSSL、ICU/TZDIR/CA 资产、测试夹具和发布
目前主要位于 fork 中。`dotnet/runtime#137243` 已明确 Microsoft 无计划发布 OpenHarmony
ILCompiler/NativeAOT runtime packs 或官方二进制支持包，因此需要 OpenHarmony 社区明确
长期承接方式。

本 RFC 支持以下用户场景：

- 开发者在 OpenHarmony 设备/主机上构建和发布 .NET CLI、ASP.NET Core 与 .NET MAUI HAP；
- 在 API 20/23/26 arm64 设备上使用 NativeAOT/JIT（JIT 受平台契约限制）和静态 OpenSSL；
- 在 x64/KaihongOS 上开展兼容性验证，并在条件满足时评估产品化；
- 在 OpenHarmony CI/设备实验室中运行可审计的构建、容器、真机和上游社区测试。

预期结果：

1. 明确 OpenHarmony 社区归属（CPF PMC / SIG_crossplatformui / TPC / 新 SIG）、维护者和
   评审责任；
2. 确认支持矩阵（API level、架构、x64/KaihongOS、arm32、已验证/实验/不支持）；
3. 对平台契约形成结论：W^X/JIT ACL、raw TLS NDK、X.509/trust/CRL/OCSP、
   diagnostics/ptrace/createdump、PAL/syscall、GSSAPI/Kerberos、OH Crypto；
4. 明确 workload/feed、SDK 安装器、签名、静态 OpenSSL、ICU/TZDIR/CA、
   ASP.NET Core runtime pack/`libmsquic` 的长期维护和发布责任；
5. 明确 MAUI OpenHarmony 侧的 D3 capability 承诺、D4 pre-stable trim 承诺和平台
   能力/权限边界；
6. 明确物理设备、CI runner 和发布节奏的资源来源。

## 设计细节

### 1. 背景与当前状态

- 当前产品线为 11.0.x；11.0.2 等待官方 .NET 11.0.2 packs（预计 2027-01-12），冻结分支
  不提前创建 tag 或发布资产。
- 12.0 dev/pre-release 用于上游化和验证；正式 12.0 社区发布计划对齐上游 .NET 12
  RTM/GA（预计 2027-10+），不提前冻结 official 12.0 或切换产品 `versions.env` pin。
- 已建立的发布约束包括：资产不可变；刷新使用 `-rN`；tag 统一
  `v<version>-openharmony`（不新建 `-ohos` tag）；发布前运行
  `audit-release-assets.sh`、clean-machine、crypto、MTP/JIT/AOT/设备矩阵和 SHA 校验。
- 现有实现与验证记录位于 fork 的 `runtime-ohos`、`sdk-ohos`、`aspnetcore-ohos`、
  `maui-ohos`、`ohos-workload` 仓库；正式社区仓库归属待本 RFC 确认。

### 2. 社区归属与长期维护

需要 OpenHarmony 社区确认：

1. `.NET runtime / SDK / ASP.NET Core / MAUI` 是否纳入 OpenHarmony 跨平台框架社区；
   归 `CPF PMC`、`sig_crossplatformui`、TPC，还是新建/指定专门 SIG；
2. 指定 OpenHarmony 侧 maintainer/reviewer、联络人和安全披露联系人；
3. 是否接收 `ohos-workload` 以及 workload packs、manifests、templates、TestHost、feed、
   `dotnet-ohos` 安装器和相关脚本，迁入 OpenHarmony 组织/公共 feed（例如
   `openharmony/ohos-workload` 或 `openharmony/dotnet-workload` 一类）；
4. 谁负责版本、签名密钥/证书、发布 cadence、文档、支持矩阵和 CVE 响应；
5. 是否维持 **community-supported with downstream product layer** 的对外口径，
   `IsOfficial=false`，明确其不是 Microsoft 官方支持。

### 3. 平台支持矩阵（D5 及共享范围）

当前建议的初始支持矩阵：

| 范围 | 当前状态/建议 |
| --- | --- |
| arm64 API 20/23/26 | 主发布目标；API 26、API 22 真机已验证阶段能力；API 20/23 物理设备仍是发布门槛 |
| API 22 | 仅证明 API 20–22 band 兼容，不替代物理 API 20/23 |
| API 21/24/25 | 无官方容器/设备，当前仅 MSBuild/配置级验证，不应宣称运行支持 |
| arm32 | 已 PARKED，不交付 |
| x64 / KaihongOS 6.1 x86 API 23 | bounded feasibility：DockerHarmony amd64、QEMU/stock VMware 已验证部分场景；无 release/GA；物理/KVM、createdump、官方 x64 MAUI workload pack 等未完成 |
| 最低 API / ICU band | 最低 API 20（`60000020`）；API 20–22 使用 ICU 72.1，API ≥23 使用 ICU 74.2 |

需要社区决定：

1. 明确哪些 API level/架构属于**社区支持、兼容、实验或不支持**；API 21/24/25 和 arm32
   是否正式列为不支持；
2. 明确 x64/KaihongOS 是否只作为兼容目标，还是计划进入发布支持；如进入支持，需要产品
   决定、物理/KVM 验证、x64 MAUI workload pack、createdump/procfs 策略和厂商差异声明；
3. 明确新 API level/OpenHarmony release 的维护流程：谁更新 API→ICU/platform pack band、
   HAP `minAPIVersion/targetAPIVersion`、SDK/workload 映射和相关回归；
4. 明确物理 API 20/23 设备和 API 21–25 验证资源来源；API 26 设备不能替代旧 API 设备
   （API 20-target HAP 在当前 API 26 设备上会因 `code:9568297` 被拒绝安装）。

### 4. 平台契约与 API 议题

#### 4.1 W^X / JIT ACL 与发布签名域（runtime，影响 ASP.NET Core/MAUI）

现状：

- release/mobile 默认 AOT-only；
- JIT 目前依赖 `DOTNET_EnableWriteXorExecute=0`、匿名 RWX、隐藏
  `prctl(0x6a6974)`/JITFORT、实验性 JIT ACL，不是稳定公开契约；
- release/mobile JIT ACL 未获平台批准，上游不应接收 fork 私有绕过。

请求 OpenHarmony 平台/产品 owner 二选一：

1. 提供官方 **JIT ACL/可执行内存 API** 和 release signing profile/domain 矩阵；或
2. 正式冻结 release/mobile 为 **AOT-only**，JIT 仅作为 debug/实验路径写入支持矩阵。

无平台契约前，不做 release JIT 实现或上游 PR。

#### 4.2 Raw TLS NDK（`OH_TlsClient_*`；runtime，影响 ASP.NET Core/MAUI）

现状：OpenHarmony 无 app-visible raw TLS NDK；`libnet_ssl`/`OH_NetStack_CertVerification`
只提供证书校验；netstack 内部有 OpenSSL-backed `TLSSocket`。当前 .NET TLS/X.509 使用静态
OpenSSL 3.5.10 LTS + PIC（默认路径，禁止 `no-shared`）。

请求 `communication_netstack`/相关 SIG 讨论是否接受 **client-only raw TLS C API** 提案
（建议新 `libnet_tls.so` 或扩展 `libnet_ssl`），范围包括 Create/Connect/Read/Write/Close、
CA/客户端证书/私钥/CRL、TLS 版本与 ALPN、对端证书信息、默认校验证书与主机名、错误映射，
复用现有 inner TLS 栈并安排 `@since`/API review。若接受再做原型、XTS 和设备验证；否则
正式维持静态 OpenSSL 长期策略。runtime `PalTls_*` 保持内部，不新增 fork 本地 `OH_*` ABI。

#### 4.3 X.509 / 信任库 / CRL/OCSP（runtime，影响 ASP.NET Core/MAUI）

现状：

- API 20/23 的 `OH_NetStack_CertVerification` 仅支持单证书/直接根，不支持公有多级链、
  多信任锚、CRL/OCSP、自定义验证时间；多证书 blob 会 SIGSEGV；
- API 26 的 sorted-chain API 仅被作为 opt-in 子集使用，默认仍回退 OpenSSL；
- HAP/workload 携带 `trust-ca.pem` + `trust.json`，支持 `system/app/both`，默认 `both`；
  系统 CA 目录 `/system/etc/security/certificates`；不改系统 trust store，不新增 runtime
  公共 ABI。

请求 OpenHarmony 社区/`communication_netstack`：

1. 接收并修复 `OH_NetStack_CertVerification` 多证书链/多证书 blob 的 SIGSEGV（尚未向
   OpenHarmony 提交该缺陷）；
2. 评估扩展 app-visible 证书校验 API：多级链、多根/系统 trust anchor、CRL/OCSP、
   自定义验证时间、明确错误映射；
3. 明确 stock 系统 CA/trust store 政策、是否允许应用长期依赖系统信任库，以及
   `system/app/both` bundle 是否作为长期方案；
4. 明确 public-network/revocation 能力与系统 trust store/CRL/OCSP 语义的责任归属。
   当前 public-network 检查是独立验证轨道，不进入 stock 离线基线，不修改系统 trust store。

#### 4.4 Diagnostics / ptrace / createdump / EventPipe（runtime，影响 ASP.NET Core/MAUI）

现状：

- JIT app-internal `createdump -f` 已在 API 26 按 scoped 口径验证；
- host CLI crash-time minidump 因 `open(/proc/<pid>/mem) Permission denied (13)` 失败；
- 外部 `dotnet-dump`/SOS/dotnet-stack/EventPipe 通过 diagnostics IPC 失败
  （`ServerNotAvailableException`，无可达 `dotnet-diagnostic-*` socket）；
- AOT 无 CoreCLR/DAC，不能 dump；
- 外部 glibc x64 runner + hilog/host 日志为当前 fallback；x64/KaihongOS stock 环境同样
  受 procfs/hidepid 限制。

请求 OpenHarmony 平台确认：是否提供受支持的应用沙箱诊断/调试接口或专用签名域，包括
`/proc` 可见性/hidepid、ptrace/process_vm_readv、diagnostics IPC/EventPipe、crash-time
dump；若暂不提供，请确认支持矩阵中“外部 attach/SOS/EventPipe/AOT dump 不支持”的正式口径。

#### 4.5 PAL / 应用沙箱 syscall 契约（runtime）

现状：OpenHarmony 多数行为继承 Linux/musl，但存在以下边界：

- `/etc/os-release` 缺失，部分 `/sys`、`/system` 不可读；
- `close_range` 使用 `/proc/self/fd` + `getdents64` fallback；
- `get_mempolicy`/`mbind` 在 app 域被拒绝（SIGSYS），runtime 已排除；
- `rseq`/`openat2`/`epoll_pwait2` 等使用 musl/runtime fallback；
- `ptrace`/`process_vm_readv`/`perf_event_open` 受限；
- `inotify_init1`、`memfd_create`、futex 可用；当前审计未发现新的通用 runtime bug。

请求 OpenHarmony 平台/社区提供或确认：

1. 权威的 app-domain seccomp/syscall allowlist 与文件系统可见性契约及变更流程；
2. `/proc/self/fd`、`getdents64`、`memfd_create`、`close_range`、`inotify` 等路径的
   稳定性承诺；
3. OpenHarmony 7.1 `close_range` 支持及现有跟踪项状态；
4. 若继续不提供 `/etc/os-release` 或完整 `/sys`/`/system`，确认 runtime 维护 fallback
   是否可接受。

#### 4.6 GSSAPI / Kerberos（runtime，影响 ASP.NET Core）

现状：OpenHarmony NDK/sysroot 没有 `krb5`/`gssapi`，`System.Net.Security.Native` 在
OpenHarmony 跳过；仅有 managed NTLM/其他 HTTP auth fallback。

请求确认：OpenHarmony 产品/生态是否需要 Negotiate/Kerberos/SSO。若不需要，正式写入支持
矩阵为 unsupported（注明 managed NTLM fallback）；若需要，需要 OpenHarmony 社区/prereqs
侧交叉构建和分发 MIT/Heimdal `libkrb5`/`libgssapi`、提供 keytab/KDC 测试环境并决定资产
归属，再做 runtime 接入。

#### 4.7 OH Crypto provider（可选，runtime）

现状：`libohcrypto.so`/HUKS 覆盖 Digest/HMAC/KDF/AES/RSA/ECC/SM2/DH/X25519/RNG 等
primitives，但不覆盖 X.509/ASN.1/BIO/EVP/PKCS#7/CMS/OCSP/TLS；静态 OpenSSL 仍为必需。

请求确认：OpenHarmony 社区是否希望开展 4–6 周 OH_Crypto-backed managed provider spike，
以及是否愿意补齐平台 API/NDK 覆盖；否则保持 deferred，不阻塞 12.0。

### 5. 打包、分发、签名与安全资产

#### 5.1 Workload / 安装器 / 自签名 / 分发

当前平台层（`ohos-workload` + `sdk-ohos`）承载：

- Sdk/Ref/Runtime packs、templates、TestHost、HAP targets、ArkUI/NAPI host、host sandbox
  环境（`TMPDIR`、`APP_CONTEXT_BASE_DIRECTORY`、ICU/TZDIR/LD_LIBRARY_PATH）；
- HAP 打包和签名：SDK local-execution `ElfSigner/.codesign` 与 workload
  `OpenHarmonyCodesign`/`hap-sign-tool` 两套签名；
- selfsign、UDID/debug profile 与 AGC release 签名材料；
- SDK 安装 wrapper `dotnet-ohos`、profile 默认值、API band ICU 选择、SDK tarball selfsign；
- 按 `dotnet/sdk#56732/#56733` 评审结果，这些平台/发行专属能力保留在 workload/SDK 侧，
  不进入上游 `dotnet/sdk`。

请求 OpenHarmony 社区确认：是否接收 workload/feed 和 SDK 安装分发的长期 ownership；
谁提供/管理 release key、debug profile、签名流程、`dotnet-ohos` 入口和公共 feed；旧 fork
release 与社区 release 如何衔接。

#### 5.2 静态 OpenSSL 3.5.10 LTS + PIC 安全基线

当前策略：

- 静态 OpenSSL 3.5.10 LTS + `OPENSSL_PIC`；禁止 `no-shared`；
- runtime shim 与 NativeAOT static archive 静态链接，OpenSSL 3.5 LTS 上游支持到
  2030-04-08；
- 已有 CVE 响应 runbook（检测、2 个工作日 triage、高危 10 个工作日刷新 `-rN`、
  LICENSE/NOTICE 随包）；
- `dotnet/dotnet-buildtools-prereqs-docker#1863` 的 `openssl-3.5.10.tar.gz` mirror/rebuild
  仍受 .NET 侧存储流程阻塞；当前 fork/标准构建从源码 tarball 构建并校验 SHA。

请求 OpenHarmony 社区确认：是否接受静态 OpenSSL 作为 .NET for OpenHarmony 的长期安全
基线，并共担资产构建、mirror、CVE 响应、安全披露和发布刷新；是否要求推动 app-local
dynamic OpenSSL 或依赖 raw TLS NDK（见 4.2）。

#### 5.3 ICU 资产、TZDIR、CA bundle

- ICU：当前由 workload pack-local 携带 ICU 72.1/74.2 资产，按 API band 选择并做
  ELF/SHA 校验；SDK tarball 嵌入两个 band；x86_64 ICU 由上游 ICU 构建 OpenHarmony-style
  shared libs（KaihongOS 系统 ICU 缺失 17 个 PAL 所需 API）。长期需要 ICU transport/feed
  或官方资产来源。
- TZDIR：系统 zoneinfo 不可读，当前 HAP 携带 `tzdata.zip` 解压到 `filesDir/tzdata` 并由
  host 导出 `TZDIR`（646 文件、419 zones）。
- CA：同 4.3，HAP 携带 `trust-ca.pem` + `trust.json`，支持 `system/app/both`。

请求确认：ICU 资产 provider/版本/ABI/feed、TZDIR bundle 或系统数据源及更新责任、CA
bundle 与系统 trust store 的长期维护责任。

#### 5.4 ASP.NET Core runtime pack、HTTP/3 / `libmsquic`

- `Microsoft.AspNetCore.App.Runtime.openharmony-arm64` 不在 nuget.org，当前从 fork
  release 或 workload feed 消费；11.0.1 pack 已发布，11.0.2 等待官方 upstream packs，
  12.0 仅有 dev/pre-release，正式 12.0 资产/pin 待上游 12 RTM。
- `libmsquic.so` 尚未随 runtime pack 分发；HTTP/3 应用需要自行用 `MsQuicLibrary` 注入
  `msquic-ohos` 构建，已完成设备 JIT/AOT 验证；x64、PGO mibc 和是否将 `libmsquic`
  纳入 runtime pack 仍是 open item。

请求确认：OpenHarmony 社区 feed 是否发布 ASP.NET Core runtime pack 和
`libmsquic`/HTTP3 资产，x64 pack 是否进入正式发布，以及 PGO/性能调优和官方 12.0 资产
pin 的维护责任。

#### 5.5 权限、ACL、AGC/Profile、HAP 签名

当前 `OpenHarmonyFeatures` 权限矩阵：

- 默认 `network` 声明 `ohos.permission.INTERNET`；
- `bluetooth`、`location`、`calendar`、`print` 等按 feature 声明；
- `contacts`（`READ_CONTACTS`）和 `clipboard`（`READ_PASTEBOARD`）属于 ACL /
  `system_basic`：普通自签名 debug bundle 声明会被安装器拒绝（`bm 9568289`），需要 AGC/
  profile 中带 ACL 的签名材料；`all` 会跳过 ACL feature，仅显式 feature 才声明并提示
  安装风险；未授权剪贴板读取只能走用户主动粘贴（Ctrl+V/PasteButton）或 ACL profile；
- Map/Account/Push/LiveView 等 HMS/AGC Kit 需要 AGC 服务/entitlement/profile 指纹匹配；
  TTS/CoreSpeechKit 依赖设备语音能力与离线数据；SecureStorage 使用 HUKS 核心服务。

请求 OpenHarmony 社区/产品侧明确：

1. 普通 OpenHarmony 应用如何获取含 `READ_PASTEBOARD`/`READ_CONTACTS` 等 system_basic
   ACL 的合法 profile/签名，是否仍依赖 AGC/厂商流程；
2. 公开 OpenHarmony SDK 与 HarmonyOS/HMS Kit 的边界：哪些 capability（Map/Account/
   Push/LiveView 等）属于社区支持，哪些仅 HarmonyOS/AGC/华为设备可用；
3. 发布签名、debug profile/UDID、ACL 政策和 permission reason/usedScene 规范由谁制定、
   审核和维护。

### 6. MAUI OpenHarmony 侧承诺与平台能力问题

> `D1` handler API 形态、`D2` media surface 成员裁剪、`D4` `OpenHarmonyView` 可见性
> 最终裁定属于 `dotnet/maui#42384` API board，不属于本 RFC 的 OpenHarmony 社区裁定；
> 以下仅列 OpenHarmony 侧需要确认的部分。

1. **D3 capability API 承诺与长期归属**：23 个 OpenHarmony capability 类型（Map 7、
   Account 3、Push 3、LiveView 3、TTS/SecureStorage/SubWindow+result 7）以及 3 个入口
   类型（`MauiOpenHarmonyExtensions`、`OpenHarmonyMauiAppHost`、
   `OpenHarmonyPlatformApplication`）。需要 OpenHarmony 平台/product owner 确认能力语义、
   支持范围、权限/隐私/ACL/AGC 边界、初始 PR 保持 public 还是拆分 extension package，
   以及长期维护归属和测试设备承诺；同时澄清 Map（`@kit.MapKit` MapComponent，需 harmony
   flavor + AGC 服务）、Push/Account/LiveView 的 AGC entitlement、TTS 设备语音数据、
   SecureStorage HUKS 的公开 OpenHarmony 与 HarmonyOS/AGC 边界。
2. **D4 `OpenHarmonyView` pre-stable trim**：当前公共成员面较大（决策包记 322 public
   members / 338 baseline lines）；内部建议接受当前基线，并在首个 stable API ship 前完成
   分类 trim（优先内部 compositor/input/render 成员）。需要 OpenHarmony 平台/product
   owner、应用与 toolkit 提供使用证据并确认哪些成员属于稳定契约，谁负责 trim 前置证据和
   兼容承诺。
3. **D2 / toolkit adapter**：`OpenHarmonyMediaElementSurface` 10 个生命周期/构造成员
   internalize 已由内部 proposal 实现参考；需确认 OpenHarmony toolkit adapter 是否接受
   通过 handler 访问并承担相应验收。
4. **MAUI 平台限制/待平台支持事项**：
   - **MediaKit/DRM/EME/MPEG-4P2**：当前镜像 `media-kit=missing`，DRM/EME 需要 HMS/
     厂商权益与设备支持；当前采用 ArkWeb/HLS fallback。需确认是否计划在 OpenHarmony/
     目标设备提供完整 MediaKit/DRM，还是正式列为不支持；
   - **无障碍/读屏**：设备镜像 `accessible=0`/系统服务未开放，外部 a11y action e2e 无法
     验证；需要 stock OpenHarmony/读屏设备或平台服务支持，否则记录为平台限制；
   - **自由窗/多窗/子窗**：部分镜像/设备（含 KaihongOS x86）`createSubWindowWithOptions`
     无子窗（`findWindow` 1300002 / 801）；需要确认 OpenHarmony 多窗/自由窗 API 与支持
     矩阵；
   - **Map Launcher / URI 查询**：`MapLaunchOptions.NavigationMode` 无通用 carrier，
     `TryOpenAsync` 只能报告 dispatch，缺少同步 URI-handler 查询 API；如社区希望完整支持，
     需要平台提供查询/Intent 能力；
   - **系统字体缩放**：当前为 process-wide 缩放，仅文字和部分自绘元素跟随；可作为平台
     设计限制记录，若平台需要统一非 text scale 再评估。
   - MAUI 的其他 RTL/bidi、TableView、CarouselView、flyout 等 UI 限制多数属于 fork
     修复或上游 MAUI API 议题，不需要 OpenHarmony 社区裁定。

### 7. 测试设备与 CI 资源

- 当前设备：只有 API 22 phone（`DEL-AL20`，仅证明 API 20–22 band 兼容）和 API 26
  （`HAD-W32`/`HAD-W24`）；**物理 API 20 与 API 23 arm64 设备缺失，仍是发布门槛**；
  API 21/24/25 无官方镜像/设备。
- x64：KaihongOS 6.1 x86 可用 QEMU/stock VMware 验证部分场景，但物理 x86_64/KVM 时序、
  createdump/procfs 策略、x64 MAUI workload pack 和 release 决策未完成。
- arm64 native host：缺少 arm64 NDK/ILCompiler host asset，需要 OpenHarmony 工具链/
  社区提供或明确仅支持 x64 cross host。
- CI：上游 runtime community CI 目前仅 `openharmony_arm64` 的
  `clr.runtime+libs.native` cross-build；self-hosted runner 曾离线/排队；DockerHarmony
  容器只覆盖 userland/ICU/CLI/TZDIR/trust，不覆盖 HAP/ArkUI/Ability/kernel/seccomp。

请求 OpenHarmony 社区/设备实验室确认是否可提供：物理 API 20、API 23 arm64 设备或远程
借用/设备云；API 26 CI 设备/runner、x64 物理/KVM 或 stock VMware 环境；arm64 native
host toolchain/NDK asset；如需 API 21/24/25 的官方镜像或明确不支持；社区 CI runner/
带宽/设备队列支持。

### 8. 发布与版本策略

- 11.0.x 是当前已发布产品线；11.0.2 等待官方 11.0.2 packs（预计 2027-01-12），冻结分支
  不提前创建 tag/资产；12.0 dev/prerelease 是上游化/验证平台，正式 12.0 社区发布对齐
  上游 .NET 12 RTM/GA（预计 2027-10+）。
- 发布约束：资产不可变、刷新用 `-rN`、tag 统一 `v<version>-openharmony`、版本 pin 与
  已发布字节一致、发布前运行 clean-machine/crypto/MTP/JIT/AOT/设备矩阵和
  `audit-release-assets.sh`。
- 需要 OpenHarmony 社区确认：是否托管正式 12.0 社区 release/feed，由谁维护发布 cadence、
  发布说明/support matrix、11.0.x 与 12.0 支持周期、安全维护联系人和公告渠道。

### 9. 明确不属于本 RFC/OpenHarmony 社区裁定的内容

- `dotnet/maui#42384` 的 D1 handler API 形态、D2 media surface 裁剪、D4
  `OpenHarmonyView` 可见性最终裁定；
- `dotnet/runtime#139424`、`dotnet/sdk#57753`、`dotnet/runtime#139965`、
  `dotnet/arcade#17963/#17948`、`dotnet/dotnet-buildtools-prereqs-docker#1863` 等 .NET
  上游仓库维护者流程；
- `dotnet/runtime#132866` 是 .NET runtime 中的 OpenHarmony 支持跟踪 issue，不是
  OpenHarmony 官方社区讨论帖；
- OpenHarmony SIG_API 只评审 OpenHarmony 自身 ArkTS/C API，不评审 `Microsoft.Maui` API；
- 普通 fork 内部修复、上游 .NET 通用平台使能代码、MAUI fork UI 限制中不需要平台变更的
  部分。

## 缺点

- OpenHarmony 社区将承担跨生态的维护成本：仓库托管、签名密钥/证书、release/feed、CVE
  响应、静态 OpenSSL 重建与分发、ICU/TZDIR/CA 资产更新、设备实验室和 CI runner；
- 上游 `.NET` 可能继续调整平台接口、版本节奏和发布政策，社区需要持续同步；
- 平台 API 提案（JIT ACL、raw TLS NDK、证书校验/CRL/OCSP、诊断接口）需要 SIG/架构评审
  和平台研发投入，周期可能跨越多个版本，不能保证立即落地；
- 静态 OpenSSL 的 CVE 修复需要全量重建并重新发布 `-rN` 资产，存在包体积、合规和响应
  时间成本；若平台不提供 raw TLS NDK/完整 OH Crypto，该负担长期存在；
- 物理 API 20/23、x64 物理/KVM、arm64 native host 等资源投入较大，短期可能只能维持
  “部分支持/明确不支持”矩阵；
- RFC 通过不保证实现或资源立即到位，仍需后续 SIG/PMC 立项、维护者招募和发布计划；
- 若社区不接收，资产继续留在个人 fork，存在 bus factor、可持续性和安全维护风险。

## 基本原理和替代方案

**方案 A（推荐）：OpenBSD 式社区支持**

- 上游 `.NET` 仓库继续只接收通用平台使能；
- OpenHarmony 社区/SIG 指定维护者、仓库、feed、签名和发布责任；
- workload/HAP/资产/发行由社区或指定下游产品层维护；
- 对平台 API、支持矩阵和不支持项做显式决策，公开可审计。

**方案 B：继续 fork-only / 单人维护**

- 风险：发布、安全、设备资源和人员可持续性不足；外部贡献者难以接手；不应作为长期方案。

**方案 C：等待 Microsoft 官方平台支持（`IsOfficial=true`）**

- `dotnet/runtime#137243` 明确 no plans；官方完整平台需要 Microsoft 承担二进制 pack、
  安装器、诊断与长期支持，周期和可控性不可接受，不作为前提。

**方案 D：最小化范围（仅 arm64 API 20/23/26 + AOT-only，拒绝平台 API 扩展）**

- 成本低但缺少 release JIT、raw TLS、完整证书/CRL/OCSP、诊断/attach、GSSAPI、
  MediaKit/DRM/无障碍等能力；需要明确将其列为不支持，用户和产品会受影响。

推荐 A，并可在此基础上显式列出短期不支持项（D 中的限制），而不是阻塞全部工作。

## 现有技术

- **OpenBSD 平台模式**：上游只保留通用平台代码，社区提供工具链/发行/资产，`IsOfficial=false`；
  与本提案的 OpenHarmony `IsOfficial=false` 模型一致。
- **Android/iOS/macOS .NET 平台模型**：平台专属 workload、HAP/App bundle、签名和发行在
  平台仓库/feed，不把平台默认值塞入 `dotnet/sdk`；与 `dotnet/sdk#56732/#56733` 的评审
  口径一致。
- **OpenHarmony 跨平台框架社区**：已有 RN/Flutter/Electron/Cordova 等 SIG/PMC 治理与仓库
  模式，可作为 `.NET/MAUI` 社区归属、维护者与发布流程的参考。
- **已有 OpenHarmony/.NET 社区实践**：`OpenHarmony-NET` 社区、`dotnet-harmonyos` workload
  参考实现，以及当前 fork 的 runtime/SDK/ASP.NET Core/MAUI/ohos-workload 端到端验证
  （API 20/23/26 容器、API 22/26 真机、x64 KaihongOS VM）。
- **静态 OpenSSL/ICU/TZDIR/CA bundle 方案**：当前实现通过显式 SHA/ELF 校验和
  LICENSE/NOTICE 随包解决缺失系统依赖的问题；已有 CVE runbook 和资产不可变策略。

## 遗留问题

在 RFC 合并/批准前，希望 OpenHarmony 社区明确以下问题：

1. 本 RFC 应归入哪个 SIG/PMC（`CPF PMC`、`sig_crossplatformui`、TPC 或新 SIG）？谁担任
   RFC 发起人和长期 maintainer/reviewer？
2. 是否接收 `ohos-workload`、workload packs/feed、SDK 安装器/自签名、release key/签名和
   发布 cadence？安全披露/CVE 响应由谁承担？
3. 支持矩阵如何定稿：API 20/23/26 arm64、API 21/24/25、arm32、x64/KaihongOS；谁负责
   新 API/ICU band 更新？
4. 平台契约决策：JIT ACL/发布 profile 还是正式 AOT-only；raw TLS NDK 是否立项；
   `communication_netstack` 证书校验 API 扩展与多证书 SIGSEGV 修复；诊断/ptrace/dump
   接口；PAL/syscall 契约；GSSAPI/Kerberos；OH Crypto spike。
5. 分发与资产：静态 OpenSSL 3.5.10 LTS/PIC 长期策略、ICU transport/TZDIR/CA bundle、
   ASP.NET Core runtime pack 与 `libmsquic`/HTTP3/x64 pack 的社区 feed 归属。
6. 权限与 Kit 边界：普通应用 ACL profile 获取路径；公开 OpenHarmony 与 HarmonyOS/AGC
   Kit 的支持边界；HAP 签名/debug profile/UDID 政策。
7. MAUI 侧：D3 capability 长期承诺、D4 pre-stable trim 证据与兼容承诺、D2 toolkit
   adapter 确认；MediaKit/DRM、无障碍、剪贴板 ACL、自由窗/多窗、Map Launcher 等平台
   能力是否由 OpenHarmony/厂商支持或列为不支持。
8. 设备与 CI：物理 API 20/23 设备、API 21/24/25 镜像/设备、x64 物理/KVM、arm64 native
   host toolchain、社区 runner/设备实验室资源。
9. 发布：正式 12.0 社区 release/feed 由谁托管？11.0.x/12.0 支持周期、安全维护联系人和
   文档/公告渠道如何确定？

超出本 RFC 范围、可后续独立处理的问题：

- 具体上游 `.NET` PR 的代码审查和合并；
- MAUI API board 的 D1–D4 具体 API 可见性裁定；
- 具体设备/驱动/Kit 厂商的商业授权和产品发布决定。

---

关联上游链接：

- .NET runtime OpenHarmony tracking：https://github.com/dotnet/runtime/issues/132866
- .NET runtime no official OpenHarmony packs：https://github.com/dotnet/runtime/issues/137243
- MAUI API board disposition request（API board 范围）：https://github.com/dotnet/maui/issues/42384
- OpenHarmony RFC 流程：https://gitcode.com/openharmony/community/blob/master/rfcs/README.md
