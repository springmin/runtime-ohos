# OpenHarmony .NET 移植缺口对比分析（对照 macOS 与 OpenBSD）

**日期:** 2026-12-20  
**更新:** 2026-12-22（本文为 2026-12-20 调研快照；API 22 真机、tzdata/TZDIR、API26 sorted-chain、PlatformImage/Maps/Blazor 产品 smoke、r8/1.0.22 本地包等后续进展见文末“2026-12-22 状态修订”，与本文冲突处以修订为准）
**范围:** runtime / NativeAOT / SDK / workload / MAUI 的平台移植完整性；与 macOS（官方支持平台）和 OpenBSD（上游社区 RID）对照。  
**状态来源:** 仓库当前分支、`docs/plans/` 收口记录、GitHub 上游 PR/CI 状态。  
**说明:** 本文区分“12.0 dev/CI 已跑通”与“平台级完整移植完成”；不把 macOS 专属的 Apple 框架、`.pkg`/notarization 等桌面能力当作必须照搬项，也不把 workload/MAUI 产品能力误记为 runtime 缺口。

## 1. 总体结论

OpenHarmony 的 **CoreCLR/NativeAOT 12.0 dev 构建、pack、标准产品链和 clean-machine 验证已闭环**，上游也已有 OpenHarmony build/RID/NativeAOT/ICU/ILCompiler 基础使能；但与 macOS 和 OpenBSD 相比，仍主要缺在：

1. **官方/上游发布与完整 CI 验证**：无官方 runtime/SDK/workload/installer/packs；上游 CI 仅覆盖 `ohos-arm64` 的 `clr.runtime+libs.native` cross-build；
2. **安全与信任链**：X.509/TLS 原生后端和不依赖系统 OpenSSL 的 static OpenSSL 策略主要仍在 fork/workload；trust store/public chain/CRL/OCSP 未闭环；
3. **沙箱与执行契约**：W^X/JIT 依赖隐藏 prctl/JITFORT/ACL 与匿名 RWX，缺少合规 JIT 契约；部分 Linux syscall/path 仅是实测可用，未完成平台契约审计；
4. **系统服务能力**：tzdata/zoneinfo 在应用沙箱不可用，GSSAPI/Kerberos 缺失，on-device createdump/debug/diagnostics 不可用；
5. **完整测试/架构/产品层**：仅 arm64 真机验证，API 21/22/24/25 缺设备/镜像，物理 API 20 HAP/ArkUI/Ability 矩阵未完成；MAUI/HAP 仍处 probe/产品化过渡。

## 2. 与 macOS / OpenBSD 的定位对比

| 维度 | macOS | OpenBSD | OpenHarmony 当前 |
| --- | --- | --- | --- |
| 支持级别 | 官方支持；`eng/PackageRids.props` 中 `osx-x64/osx-arm64` `IsOfficial=true` | 上游社区 RID；`openbsd-x64/openbsd-arm64` `IsOfficial=false`，有上游平台代码/CI build leg | 上游社区/下游 fork；`openharmony-x64/arm64/arm` `IsOfficial=false`；`dotnet/runtime#137243` 明确 Microsoft 无计划发布 OpenHarmony binaries |
| 上游 CI | 完整官方 CI/测试矩阵 | upstream runtime 有 OpenBSD 平台矩阵/cross-build 路径 | `eng/pipelines/runtime-community.yml` 仅 `openharmony_arm64` 的 `clr.runtime+libs.native -c Release` cross-build；无完整 runtime/库测试矩阵 |
| 分发 | 官方 SDK/runtime/installer/.pkg | 上游 build 配置 + 社区打包 | fork prerelease feed/workload/SDK tarball；无官方 runtime packs/SDK/installer；official 12.0 release 未发布 |
| 平台 native 栈 | 完整 Apple/Mach-O/Keychain/Security 路径 | 上游 POSIX/BSD/OpenBSD 平台条件与测试 | 已合入核心 build/RID/NativeAOT/ICU/ILCompiler 路径；大量发行/安全/HAP 平台策略仍在 fork/workload |
| 架构覆盖 | 官方 x64 + arm64 | 声明 x64 + arm64 社区 RID，有上游构建路径 | 实测/发布以 arm64 为主；x64 仅声明、缺完整验证；arm32 PARKED |

## 3. 已完成、不能列为缺口的部分

- 上游已合入：OpenHarmony build infrastructure/RID、平台身份、native libs 修复、NativeAOT/ILCompiler/runtime pack 集成、ICU loader、ILCompiler native sources、crossgen2 target OS 识别等（相关 PR 包括 `#132953`、`#134670`、`#136194`、`#136185`、`#139493`、`#139498`、`#137328` 等）。
- 12.0 dev/CI 已通：runtime `allpacks` run `50489877861` SUCCESS（direct-archive feed `17311880564`，无 `opensslshim.c.o`、569 undefined OpenSSL symbols）；SDK standard full build run `50494228448` SUCCESS（SDK tarball SHA-256 `a3c25061558d325aaafb9b270a69e32e9c222de4b493ed72969f2503e7a0f0af`）；clean-machine NativeAOT 矩阵 PASS。
- 上游 RID graph 已包含 `openharmony`（`PortableRuntimeIdentifierGraph.json`）；本地 SDK/workload 仍保留镜像/overlay 与待清理项，而非完全缺失 RID。
- 12.0 workload 12.0.100 band：manifest `1.0.19`、Sdk `1.0.7`、Ref/Runtime `1.0.2`、Templates `1.0.4`、runtime packs `12.0.0-dev`；r5 bundle 已验证。
- ICU loader 与 API 20/23/26 容器 userland/CLI 矩阵通过；API 20/23/26 容器不提供 ArkUI/Ability/HAP install。
- Arcade unsupported 条目已在 fork 活跃分支移除并加 gate-guard；上游 `dotnet/arcade#17948` 已提交、CI 10/10 success、等待 review。
- `dotnet/runtime#139497` 已关闭并下游化（final `closed_at 2026-12-20T07:30:06Z`；期间误 reopen 后重关）；direct-archive reuse hook/static OpenSSL 策略保留在 fork。

## 4. 尚未完成的移植工作

### 4.1 上游平台集成与发布

1. **官方 runtime/NativeAOT/ILCompiler packs 缺失**
   - `eng/PackageRids.props` 中 OpenHarmony 仍 `IsOfficial=false`；`dotnet/runtime#137243` closed as not planned；无官方 `Microsoft.NETCore.App.Runtime.*` / `runtime.openharmony-*` NativeAOT/ILCompiler packs。
   - 目前依赖 fork feed/workload 分发；与 macOS 官方 packs 差距最大，也与 OpenBSD 的“上游社区 RID 配置”不同（OpenBSD 至少已被上游 build 配置覆盖）。

2. **官方 SDK/workload/installer 与正式 12.0 release 未完成**
   - 无 `v12.0.0-openharmony` / `v12.0.100-openharmony` 正式资产；当前只有 fork prerelease（r5/1.0.19、`standard-sdk-12-3510` 等）。
   - `sdk-ohos/eng/ohos-install/versions.env` 产品 pin 仍为 `SDK_BAND=11.0.100`、`WORKLOAD_BUNDLE_VERSION=1.0.14`（等待官方 12.0 assets 后整体切换）；12.0 CI workflow 的 r5/1.0.19 是独立 workflow 默认，不是产品 pin。
   - 相关分发/安装器/自签/证书策略仍 fork/workload；无 macOS 式官方 installer/notarization 或 OpenBSD 式上游构建+社区打包的标准发行闭包。
   - `dotnet/runtime#132866` 仍 open；OpenHarmony 官方支持状态未定案。

3. **上游协调 PR 尚未收口**
   - `dotnet/arcade#17948`：open，CI 10/10 success，等待 Arcade review/merge；合并后仍需同步 `eng/common` 并重跑 rollout checker。
   - `dotnet/runtime#139424`、`dotnet/sdk#57618`：仍 open，等待 reviewer/approval；target-OS/R2R 列表对齐未合入。
   - `dotnet/dotnet-buildtools-prereqs-docker#1863`：open，`openssl-3.5.10.tar.gz` mirror 仍 404，维护者镜像 rebuild/digest 未交付；旧 fork workflow/image 仍有 OpenSSL 3.6.5 引用/断言待清理。

### 4.2 PAL / syscall / sandbox / W^X / JIT

4. **Linux/musl 继承尚未完成逐项平台契约审计**
   - 代码中 `TARGET_OPENHARMONY` 条件明显少于 macOS/OpenBSD（例如当前约 `src/coreclr/pal` 1 个文件、`System.Native` 3 个文件提及，而 `TARGET_OSX`/`TARGET_OPENBSD` 各约 6/4 个），大多数行为依赖 Linux/musl 继承。
   - `docs/plans/2026-09-01-ohos-syscall-audit.md` 明确说明 `TARGET_LINUX` 逐 guard 审计仍在继续；syscall 编号只是实测可用，不是平台长期契约。
   - 已知 sandbox 限制：`close_range` 被拦截（已有 `/proc/self/fd` fallback，7.1 才计划放宽）；`get_mempolicy`/NUMA 跳过；`rseq` 只能降级；`clone3` 依赖 musl fallback；`ptrace`/`process_vm_readv`/`perf_event_open` 等不可用；`/etc/os-release` 缺失、部分 `/sys`/`/system` 路径在应用沙箱不可读。

5. **W^X / JIT 缺少合规公开路径**
   - OpenHarmony 依赖 `DOTNET_EnableWriteXorExecute=0`、匿名 RWX、隐藏 `prctl(0x6a6974)`（JITFORT）和 JIT ACL 实验；`memfd`/文件 RX、双映射均被拒绝（`docs/plans/2026-10-05-ohos-platform-limitations.md` A1–A5）。
   - release 域/手机域 JIT ACL 未获批；当前发布件默认 AOT；缺少可上架的合规 JIT 契约。
   - macOS 有 `MAP_JIT`/hardened runtime 的正规内存执行机制；OpenBSD 有 `PT_OPENBSD_WXNEEDED`/`wxallowed` 模型；OpenHarmony 尚未达到类似“无需隐藏接口”的平台契约。

6. **原生 GSSAPI / Kerberos 缺失**
   - `System.Net.Security.Native` 不在 OpenHarmony 构建中；`System.Net.Security.Native/extra_libs.cmake` 对 OpenHarmony 设置 `LIBGSS=""`（sysroot 无 krb5/gssapi），`eng/Subsets.props`/`Native.Unix.targets` 跳过该库。
   - 对比：macOS 使用 GSS.Framework；OpenBSD 有 Heimdal/libgssapi 路径；OpenHarmony 缺少原生 GSSAPI/Negotiate/Kerberos 能力，需明确“不支持”契约或补齐依赖/实现。

### 4.3 安全 / OpenSSL / X.509 / TLS / trust store

7. **OpenHarmony 没有应用可见系统 OpenSSL，静态 OpenSSL 策略仍是 fork/downstream**
   - 平台 OpenSSL 是 inner API（`libssl_openssl`/`libcrypto_openssl`，非 NDK/app-visible）；runtime 默认静态 OpenSSL 3.5.10 LTS + PIC，fork 构建配置/镜像/资产策略未进入上游官方策略。
   - `dotnet/runtime#139497` 已关闭；上游通用静态链接依赖 `#139498` 的 `build-local.sh` 路径；runtime-pack direct archive reuse hook / `StaticOpenSslCryptoArchive` 仅 fork 保留。
   - 预置 `openssl-3.5.10.tar.gz` mirror 与 prereqs 镜像 rebuild（`#1863`）未完成；OpenSSL 3.6.5 旧 workflow/断言清理待后续。

8. **X.509 / TLS 生产后端与 trust store 未闭环**
   - 原生 X.509 后端（`openharmony_x509.c` / `PalTls`）目前为 fork-only opt-in，默认仍 OpenSSL：
     - API 20 `OH_NetStack_CertVerification` 仅支持自签/直接根证书单证书 blob；公有多级链、多根证书、ExtraStore、自定义验证时间、CRL/OCSP 策略等未实现或 fallback OpenSSL；
     - API 26 sorted-chain backend 仍 deferred；
     - `PalTls_*` opaque-handle swap 仍 future work；
     - OH Crypto primitives provider optional/not started。
   - 系统 CA/trust store 打包未形成 macOS Keychain/Security Trust 或 OpenBSD 系统 cert path 级别的通用机制；当前依赖 workload/HAP 的 `trust.json`/`trust-ca.pem` 或 OpenSSL CA 配置，缺乏完整系统信任生命周期。
   - 12.0 的 X.509/TLS 旧矩阵项虽已有脚本/既有运行记录，但缺少最新 12.0 产品线完整重跑证据。

### 4.4 Globalization / timezone / ICU

9. **ICU 主链已完成，但 tzdata/sandbox 与中间 API 覆盖未完成**
   - ICU loader 已合入 `#139493`；API 20/23/26 容器矩阵通过（API 20 + ICU 72.1，API 23/26 + ICU 74.2，API 23 band 边界确认）。
   - `TimeZoneInfo.FindSystemTimeZoneById("Asia/Shanghai")` 在应用沙箱抛 `TimeZoneNotFoundException`，`TimeZoneInfo.Local` 为 UTC；`/system/usr/share/zoneinfo` 不可读（`docs/plans/2026-12-17-ohos-target-icu-e2e.md`）。需要 tzdata 打包/沙箱路径方案并验证。
   - API 21/22/24/25 无真实设备/容器验证；物理 API 20 HAP/ArkUI/Ability 矩阵仍未完成。
   - ICU 资产 transport/feed 仍为 workload pack-local 方案，官方 transport package/feed 是后续方向。

### 4.5 诊断 / 调试 / dump

10. **on-device createdump / debug / diagnostics 未形成可用闭环**
    - `createdump` 虽可构建（generic Unix ELF 路径，无单独 `TARGET_OPENHARMONY` 实现），但设备 sandbox 禁用 ptrace/受限路径，当前无法在真机可靠生成 dump；HAP `libs` 签名/无扩展名规则还要求 `createdump` 走 `createdump.so`/DEVCOMPAT 重写。
    - 对比：macOS 有 Mach-O createdump + entitlements/Apple crash report 链路；OpenBSD 走 Unix ELF 上游路径；OpenHarmony 缺少可用的 on-device minidump、dotnet-dump/SOS、profiler/EventPipe 完整工具链验证。
    - `docs/ohos-glibc-runner-setup.md` 明确当前 OHOS 设备 `createdump`/ptrace 不可用，只能依赖 glibc x64 自托管 runner/外部诊断。

### 4.6 NativeAOT / R2R / SDK tooling

11. **NativeAOT 构建/打包已接通，但产品化/上游化缺项**
    - 已合入 `#136185`、`#139498`；OpenHarmony 12.0 dev feed/NativeAOT clean-machine 已 PASS。
    - 仍缺：
      - runtime-pack direct-call static OpenSSL archive 复用（`#139497` 关闭，仅 fork 保留）；
      - OpenHarmony 静态 OpenSSL 3.5.10 LTS + PIC 构建配置/资产策略不在上游；
      - `dotnet/arcade#17948` 未合并，上游 `NativeAotSupported` gate 移除待完成；
      - ILCompiler/runtime packs 非官方发布（`IsOfficial=false`；`#137243` 不发布）；
      - SDK `dotnet-aot` 未对 OpenHarmony 启用：`src/Layout/Directory.Build.props` 的 `_DotnetAotTargetOSSupported` 仅 `windows/linux/osx`；`GenerateLayout.targets` 注释明确 OpenHarmony 未启用（OpenBSD 同样未启用，但相对 macOS 是缺口）；
      - `#139424`/`sdk#57618` target-OS 列表对齐未合入。

12. **R2R/Crossgen2 默认路径仍为 fork/overlay 状态**
    - fork `Microsoft.NETCore.App.Runtime.CoreCLR.sfxproj` 默认关闭 OpenHarmony in-tree R2R（`OpenHarmonyInTreeR2R` 开关；依赖 out-of-tree stock-crossgen2 overlay），而 macOS/OpenBSD 走上游 R2R 路径。
    - 需要完成上游 target-OS 列表对齐、in-tree crossgen2/R2R 验证并移除/收敛 fork overlay/临时开关。

### 4.7 架构 / API 版本 / 测试矩阵

13. **架构覆盖不足**
    - macOS 官方 x64 + arm64；OpenBSD 声明 x64 + arm64 社区 RID；OpenHarmony 实际验证和发布以 `openharmony-arm64` 为主。
    - `openharmony-x64` 缺少完整工具链/真机/CI 验证；`openharmony-arm`（arm32）已明确 PARKED（当前设备/工具链不支持 32 位 ELF）。

14. **完整测试与物理设备矩阵缺失**
    - 上游 CI 仅 `clr.runtime+libs.native`；缺少 PAL tests、完整 libraries tests、JIT/GC/Stress、Helix 测试矩阵、诊断工具测试。
    - 下游已有 runtime→aspnetcore→SDK 标准链、PackageConsumer 117 tests、clean-machine NativeAOT、ICU 容器、MAUI HostApp probe 证据；仍缺：
      - 物理 API 20 HAP/ArkUI/Ability 完整矩阵；
      - API 21/22/24/25 系统覆盖；
      - 12.0 全量 TLS/X.509 矩阵重跑；
      - NativeAOT/GC/JIT 长稳、性能、全库测试；
      - API 20 设备上 HAP 安装/启动/权限沙箱/hdc round-trip。

### 4.8 SDK / workload / MAUI / 平台产品层

15. **SDK/workload 发行工具链仍是 fork 方案**
    - HAP 打包/签名/ArkTS shell/NAPI host/selfsign/安装 profile 均在 workload/SDK fork；自定义 host 注入 `HOME/TMPDIR/XDG/LANG/APP_CONTEXT_BASE_DIRECTORY`。
    - OpenHarmony 应用入口不是标准 apphost 形态；shell `dotnet exec` 可运行，但 HAP/设备执行依赖 `libopenharmonyhost.so`/ArkTS shell/NAPI 或 NativeAOT shared library 路径。
    - 签名/DEVCOMPAT 需处理无扩展名文件（`createdump` -> `.so`）、4096 B fs-verity 边界等；真机非共享 shell/bundle identity HAP 尚未安装验证。
    - 11.0.2 线等官方 runtime/aspnetcore 11.0.2 packs（预计 2027-01-12），当前冻结分支仍保留旧 deny props、旧 workload 1.0.8、旧 shim verifier，`ohos-install-tests` 仍有 Codesign FileWrites/NativeAOT mirror 两个失败项。

16. **MAUI / UI / 平台能力缺口（workload/MAUI 层，非 CoreCLR 本体）**
    - HostApp 12.0 验证主要基于 `ci/hostapp-12-aot-probe` probe 分支，未在真机安装运行；产品分支的 Maps/BlazorWebView/PlatformImage 真实产品实现仍待做。
    - 原生 MediaKit 缺失，MediaElement 走 ArkWeb 降级；DRM/EME/MPEG-4P2 不可用；触屏剪贴板读取缺壳级 `PasteButton`（键盘 Ctrl+V 可用）；无障碍动作 e2e 受系统读屏服务限制；多自由窗/OpenWindow 语义、子窗 IME/池满、部分降级项仍存在（见 `docs/plans/2026-10-05-ohos-platform-limitations.md`）。
    - macOS 的完整 AppKit/UIKit/MAUI 官方支持与 OpenHarmony 的 ArkUI shell/NAPI 自研桥不可同日而语；这些属于平台产品层长期工作，不应伪装成已经上游化。

### 4.9 测试补丁/文档/维护收尾

17. **其余已记录的工程/维护项**
    - OpenHarmony FileWrites 真实 publish + `dotnet clean` 功能回归仍 scheduled with RELEASE-25（静态契约测试已存在）。
    - `sdk-ohos` 文档/ledger 与 12.0 readiness 已补当前进展，但仍有历史文档（3.6.5 镜像/旧 11.x runner/dump 说明）需持续标明 historical/superseded。
    - OpenSSL 3.6.5 旧 workflow/image/断言清理等待 `#1863` 新镜像 digest；API 20 容器镜像/CI 矩阵（DockerHarmony）目前只有本地/QEMU 证据，无 upstream/fork workflow。
    - `dotnet/arcade#17948` 合并后 `eng/common` 同步 + rollout checker 仍需执行。

## 5. 与 macOS / OpenBSD 的关键差距归因

| 缺口 | macOS | OpenBSD | OpenHarmony |
| --- | --- | --- | --- |
| 官方发行/官方 packs | ✅ 官方 IsOfficial | 社区 RID，上游构建接入 | ❌ `IsOfficial=false`，无官方 packs；`#137243` not planned |
| 上游完整测试/CI | ✅ | 有 cross-build/CI 路径 | 仅 `clr.runtime+libs.native` community job |
| 系统 crypto/trust store | Apple Security/Keychain/Trust | 系统 OpenSSL/LibreSSL + cert 路径 | 无 app-visible 系统 OpenSSL；static OpenSSL + opt-in X509；trust store 未标准化 |
| GSSAPI/Kerberos | GSS.Framework | Heimdal | ❌ 无 krb5/gssapi，跳过 `System.Net.Security.Native` |
| tzdata | 系统 tzdata | 系统 tzdata | ❌ 沙箱读不到 `/system/usr/share/zoneinfo` |
| JIT/W^X 合规 | MAP_JIT/hardened runtime | W^X note/wxallowed | JITFORT/ACL/匿名 RWX 未产品化；默认 W^X off |
| createdump/debug | Mach-O createdump/entitlements | ELF Unix 路径 | ptrace 被沙箱限制，无 on-device dump 闭环 |
| `dotnet-aot` | ✅ 启用 | 未启用（与 OH 同类） | ❌ 未启用（`_DotnetAotTargetOSSupported` 不含 openharmony） |
| 架构 | x64 + arm64 官方 | x64 + arm64 社区声明 | 实际 arm64；x64 未验，arm32 PARKED |
| 设备/API 矩阵 | 官方测试覆盖 | upstream build + 社区设备反馈 | API20 物理与 API21-25 缺覆盖；HAP/ArkUI/Ability 未闭环 |

## 6. 建议优先级

### P0：决定能否成为稳定平台支持
1. **X.509/TLS/trust store 生产方案**：system trust store、public chain、API 26 sorted-chain、CRL/OCSP、OpenSSL fallback 边界与上游化决策。
2. **W^X/JIT 合规契约**：消除 JITFORT/ACL/匿名 RWX 依赖，明确 release/mobile 是否 AOT-only，并完成 syscall/Linux guard 逐项审计。
3. **tzdata/sandbox 修复**：HAP 沙箱内完整 `TimeZoneInfo` 支持。
4. **GSSAPI/Kerberos 缺口定案**：支持或明确不支持契约。
5. **on-device diagnostics/createdump 定案**：实现可用 dump/debug 或作为明确平台限制记录并用外部 glibc runner 覆盖。

### P1：上游化/官方化/测试覆盖
6. 合并 `dotnet/arcade#17948`，同步 `eng/common`，完成 rollout 检查。
7. 处理 `#139424`、`sdk#57618` target-OS/R2R 列表对齐，清理 SDK/workload RID/R2R 镜像与 fork overlay。
8. 处理 `#1863` OpenSSL 3.5.10/PIC mirror 与镜像 rebuild，清理旧 3.6.5 workflow/断言。
9. 推进 OpenHarmony runtime/NativeAOT/SDK/workload 官方或社区标准发布路径，补齐 `dotnet-aot`、apphost/安装器/发行说明/正式 12.0 release pin。
10. 扩展上游/下游 CI：PAL tests、libraries tests、JIT/GC、诊断、x64/arm64、API 20 物理 HAP/ArkUI/Ability、API 21-25 系统覆盖。

### P2：平台产品能力
11. MAUI HostApp 真机安装、Maps/BlazorWebView/PlatformImage 产品实现。
12. MediaKit/DRM/剪贴板触屏/无障碍动作/多窗完整语义。
13. 11.0.2 等冻结服务线在官方 packs 发布后的回移验证（预计 2027-01-12）。
14. 历史文档/旧镜像与临时 workaround 的最终归档。

## 7. 关键证据索引

- 上游支持/包：`eng/PackageRids.props`、`src/installer/pkg/projects/netcoreappRIDs.props`、`dotnet/runtime#137243`、`#132866`。
- CI：`eng/pipelines/runtime-community.yml`（`clr.runtime+libs.native`）、`eng/pipelines/common/platform-matrix.yml`。
- PAL/syscall：`docs/plans/2026-09-01-ohos-syscall-audit.md`、`docs/plans/2026-10-05-ohos-platform-limitations.md`、`src/coreclr/pal/src/CMakeLists.txt`。
- ICU/tzdata：`docs/plans/2026-12-17-ohos-target-icu-e2e.md`、`docs/plans/2026-12-19-ohos-dockerharmony-api-matrix.md`。
- Crypto/X.509：`docs/plans/2026-12-11-ohos-x509-api20-optin-plan.md`、`docs/plans/2026-12-17-ohos-openssl-boundary-decision.md`、`docs/plans/2026-12-18-ohos-nativeaot-unsupported-removal-plan.md`。
- 12.0 收口：`docs/plans/2026-12-17-ohos-fork-only-ledger.md`、`docs/plans/2026-12-18-ohos-nativeaot-unsupported-removal-plan.md`、`docs/plans/2026-12-20-ohos-11.0.2-backport-prep.md`、`sdk-ohos/docs/plans/2026-12-11-ohos-12.0-readiness.md`、`sdk-ohos/docs/plans/2026-12-17-ohos-fork-only-ledger.md`。
- 上游 PR 状态（2026-12-20）：`dotnet/arcade#17948`、`dotnet/runtime#139424`、`dotnet/sdk#57618`、`dotnet/dotnet-buildtools-prereqs-docker#1863`、已关闭的 `dotnet/runtime#139497`。

## 7. 2026-12-22 状态修订

以下事项已在 2026-12-21/22 完成或更新，本文第 1、3、4.3、4.4、4.8、4.9、6 节中对应的旧表述视为历史快照：

- **tzdata/TimeZoneInfo**：workload Sdk 1.0.8/1.0.9 已实现 `OpenHarmonyTzDataDir` -> `tzdata.zip` -> `filesDir/tzdata` + `TZDIR`；API26 真机（首启/二次启动）与 API20/23/26 容器验证通过（646 files / 310,295 B；Europe/Berlin 419 zones）。
- **API26 sorted-chain X.509**：fork 已实现 `OH_NetStack_CreateAndVerifySortedCertChain` opt-in 后端并完成本地 API26 矩阵与 API20/23/26 DockerHarmony fallback 自动化回归（`shim-ohos-check` run `50787662331`）；保持默认 OpenSSL，系统多根/CRL/OCSP/自定义时间仍回退。
- **CA/trust**：`OpenHarmonyTrustMode=system|app|both` 等已实现；API26 与 API22 真机均完成 `app`/`both` 校验（自定义根/公共根/负向），API20/23/26 容器链矩阵 run `50788219650` 通过。
- **API22 真机**：`DEL-AL20` / `OpenHarmony-6.0.2.130` / API22 完成 API20–22 band HostApp AOT smoke+12MP benchmark、ICU 72.1 `cultures=819`、trust `app`/`both`；需 dlsym host 修复（Sdk 1.0.9）与 API20-band compileSdk override；不替代物理 API20/API23 门槛。
- **MAUI 产品层**：PlatformImage 已完成 ImageKit 实现、EXIF/metadata、resize/format 转换、benchmark，16 项 host tests + CI run `50934402137` success；Maps/BlazorWebView/PlatformImage HostApp 产品 smoke 与 AOT HAP 在 API26/API22 通过；API20 HostApp 仍待物理设备，已记录 UI 降级项仍见 `maui-ohos/docs/openharmony-slice-notes.md`。
- **workload/r8**：r8/1.0.22（Sdk 1.0.9）已发布为 `springmin/ohos-workload@ci-openharmony-workload-12-r8`（`openharmony-workload-1.0.22.tar.gz` 54,831,369 B，SHA-256 `0aa27cf2b483ecc8ec508c5c1448ae809031046745ee0652b32fc4a5a7dd7221` + `SHA256SUMS`）；SDK 标准 workflow 已切到 1.0.22/r8 pin（sdk commit `1b0678d9e1`），标准 full build run `50960686167` 于 2026-12-22 **success**（12m22s，SDK tarball SHA-256 `ce5187c5a856c575c7cba46e80596113b33d584c6d38057a3001f3ba03e370b6`，artifact id `17506727307`）；r7/1.0.21 为历史不可变 prerelease。
- **上游状态（2026-12-22）**：`#139493`/`#139498` 已合入；`#139497` 已关闭下游化；`#17948` open，CI 10/10 success、mergeable clean，等 review；`#139424`、`sdk#57618` 仍 open（CI 红项为不相关 Wasm/locale/timing/signal/Helix 失败）；`#1863` 仍等 mirror 上传/rebuild。
- **仍未完成项以 `2026-12-21-ohos-openbsd-model-reassessment-api20-23-26.md` 与 `2026-12-22-ohos-longterm-platform-schedule.md` 为准**；物理 API20/API23、API21/24/25 覆盖、arm32、官方 12.0 资产/11.0.2 官方 packs 等限制未改变。
