# OpenHarmony x64 中期发布门槛与现状（2027-01-02）

**状态：** x64 仍为 **bounded feasibility**，不是发布/GA/商店支持声明。本文记录把
x64 从可行性推进到正式发布前仍需关闭的四类门槛、当前阻塞与可执行验收标准；本轮仅做
只读资源核查与计划整理，未下载镜像、未运行新设备测试、未对外沟通。

## 1. 门槛总览

| 门槛 | 当前状态 | 现有证据 | 阻塞 / 输入 |
| --- | --- | --- | --- |
| 1. bare-metal / KVM x86_64 时序、性能、长稳 | **功能+长稳 KVM PASS；性能/bare-metal 未关闭** | 2027-01-02 KVM（WSL2 嵌套 + Docker QEMU，`-enable-kvm -cpu host` 非 TCG）6.1.2.00 轮：V0/V1/V2/V4/V5/V6/V7 PASS，V3 原轮严格 FAIL（`3x64probe`）；后续诊断确认 `3` 为回归窗口下移 23 px 导致 `uitest inputText` 坐标 (277,509) 命中软键盘键 `3` 的测试输入污染，默认窗口 (277,486) 下 `inputtext`/`text` 均精确 `x64probe`，非产品逻辑回归；墙钟 809 s vs VMware 766 s（+5.6%，约 45 s 为 entry 等待，背景负载/单次，不作性能结论）；bare-metal 未执行；原 VMware 1.0.25 V0–V7、QEMU TCG 历史验证 | 需用安全输入路径（focus 后 `uiInput text x64probe` 或确认坐标在键盘上方）在安静原生 Linux KVM 与 bare-metal 复跑完整 V0–V7 并满足性能边界；当前本机 HarmonyOS aarch64 无 `/dev/kvm`，仅有 TCG |
| 2. API 26 通用 OpenHarmony 7.0 x86_64 镜像复评 | **未关闭** | API 23 stock VM 全量 V0–V7；API 23+ 同规则构建 | 需通用 API 26 x86_64 镜像（非仅 KaihongOS 6.1 API 23）；本地当前只有 KaihongOS 6.1 x86 rootfs/镜像 |
| 3. 官方/社区 x64 MAUI workload pack | **外部等待** | 本地实验性 MAUI x64 pack/切片与 maui/webview 探针通过 | 上游 `dotnet/maui#42384` 仍未 disposition（2027-01-02 只读检查：open，0 comments，无 labels/assignees，updated 2026-12-24）；无官方/社区包 |
| 4. 平台限制的发布支持策略（createdump / 多窗口） | **待产品确认** | stock API 23 实测：createdump unsupported；多窗口 fail-closed `code=801` | 需产品/支持负责人确认接受为已知限制，或等待平台提供可用契约/厂商变更 |

## 2. 逐项现状与验收标准

### 2.1 bare-metal / KVM x86_64 时序、性能、长稳

**已观察：**

- 1.0.25 / Sdk 1.0.12 在 stock KaihongOS 6.1.2.00 x86_64/API 23 VMware VM 上完成
  V0–V7（完整提交归档于
  `/storage/Users/currentUser/ohos-evidence/openharmony-workload-1.0.25-1.0.12-20270101/evidence/`）：
  V1 TLS/TZ/CRL/zones=419/createdump boundary，V2 webfull 2×23/23 +
  HTTP/3/QUIC，V3 MAUI 绘制/a11y/像素/输入，V4 a11y status=1，V5 subwindow
  fail-closed `code=801`，V6 601 s soak（PID 28622 alive，hilog 6906 行 fatal 0，
  capture 三件套 1280×800），V7 WebView 离线+HTTPS `offline=ok;https=ok`。
- **2027-01-02 KVM attempt（WSL2 嵌套 + Docker QEMU，KaihongOS 6.1.2.00 全新 ISO
  安装）**：回传 `x64-kvm-baremetal-kvm-20270102.zip` sha256 `fdcb5455...`；
  `-enable-kvm -cpu host` 已确认（非 TCG）；主轮 6.1.2.00 的 V0/V1/V2/V4/V5/V6/V7
  PASS，V3 严格 `entry-text:x64probe` FAIL（实际 `3x64probe`，layout 文本一致；两轮
  KVM 均复现，`uitest.log` No Error，根因待排查）。墙钟 809 s vs VMware 766 s
  （+5.6%；其中约 45 s 为 entry 超时等待，减该等待约 764 s/-0.3%），但 host-load 显示
  `arm64-run`/Lean 100% CPU 背景负载、WSL2 嵌套/Docker、单次运行、且 6.1.1.17/6.1.2.00
  不同全新安装盘，不能作为性能结论。bare-metal 未执行；门槛 1 仍 OPEN。
  详细复核见 `ohos-workload/docs/openharmony-x64-kvm-6.1.2.00-validation.md` 与
  `.../evidence/x64-kvm-6.1.2.00-20270102/VERIFICATION.md`。
  后续最小化诊断（2027-01-02，已回传并复核）：回传 ZIP `x64-v3-entry-diag-kvm-20270102.zip`
  sha256 `28e92458...`；同一 KVM 默认窗口 origin 211,146 → Entry (277,486) 下，A
  `inputtext` 与 B `text` 均精确 `entry-text:x64probe`（无前导 `3`，hilog 首键 keyCode=2040
  (x)）；原始 `focus-keyboard.png` 显示软键盘数字键 `3` 区域约 x=263..383、y=488..519，
  回归坐标 (277,509) 位于键区内、诊断坐标 (277,486) 在键区上方。**根因确认：回归窗口
  下移 23 px 使 `uitest inputText` 坐标点击命中软键盘 `3` 键；不是 MAUI 产品逻辑/ISO/IME/
  QEMU 输入设备问题。** 23 px 下移的具体窗口管理器触发序列未在诊断中独立复现（默认
  窗口返回 211,146），仅该触发条件仍属推断；原回归 V3 严格 FAIL 保留，需要安全输入路径
  完整复跑。证据
  `.../evidence/x64-v3-entry-diagnostic-20270102/VERIFICATION.md`；文档/脚本
  `ohos-workload/docs/openharmony-x64-v3-entry-diagnostic.md`、
  `ohos-workload/test/x64-probes/kit/diagnose-entry-input.sh`。
- **2027-01-02 safe-input KVM 复跑（WSL2 嵌套 + Docker QEMU）**：回传
  `x64-kvm-safe-input-1.0.25-20270102.zip` sha256 `d2b01539...`；使用 overlay
  `run-x64-regression.sh`（`uiInput text x64probe`）完成 **V0–V7 全部 PASS**，V3 精确
  `entry-text:x64probe`、layout TextInput `x64probe`、origin 211,146；V6 602 s soak/PID
  4189 alive/draws 16671/hilog 6159 fatal 0/capture 1280x800；V7 offline+HTTPS PASS。
  总耗时 **749 s vs VMware 766 s（-17 s / -2.2%，在建议 <=5% 内）**。但环境仍为
  WSL2 嵌套 + Docker QEMU、宿主机运行前 Lean `arm64-run` 约 83% 单核、运行后 load
  26.77（无运行中采样）、仅单次运行、bare-metal 未执行；因此仅作为积极参考，**性能/
  时序与 bare-metal 门槛仍 OPEN**。证据
  `.../evidence/x64-kvm-safe-input-20270102/VERIFICATION.md`；文档
  `ohos-workload/docs/openharmony-x64-kvm-safe-input-1.0.25-validation.md`。
- 历史 QEMU TCG 阶段 2 证据存在；VMware、QEMU TCG 与 WSL2 嵌套 KVM 均不能替代安静原生
  Linux KVM/bare-metal 的时序与性能结论。

**本机只读核查（2027-01-02）：**

- `uname -a`：HarmonyOS aarch64；无 `/dev/kvm`；存在 `qemu-system-x86_64`、
  `qemu-system-aarch64`（仅 TCG，不具备 x86_64 KVM 加速）。
- 本机没有可直接使用的 x86_64 KVM/bare-metal 执行环境；实际测试需外部 x86_64 KVM 主机、
  或裸机/具备硬件虚拟化的设备。

**关闭条件（建议验收）：**

1. 在真实 x86_64 KVM 或 bare-metal 上使用与归档一致的 stock KaihongOS 6.1 x86_64
   API 23 镜像和精确候选 bundle/Sdk（记录 CPU/主板/内核/KVM 参数/镜像 hash）。
2. 完成 V0–V7 全量回归，原始日志/结果 tar 归档并独立复核；600 s soak 无崩溃/ANR，
   PID 存活，capture 三件套完整。
3. 记录启动、基线交互、渲染/帧与长稳时序，与 VMware VM 基线对比并记录结果；建议沿用
   既有 L7 的 `<=5%` 回归边界作为产品确认后的门限（超界需解释或修复）。
4. 明确记录 KVM 与 bare-metal 的差异（若先做 KVM，需在发布说明中标注 bare-metal 是否
   仍需单独验证）。

### 2.2 API 26 通用 OpenHarmony 7.0 x86_64 镜像复评

**已观察：**

- 1.0.25 / Sdk 1.0.12 的 x64 运行时/宿主按 API 23+ 同规则构建，但设备实测基线只有
  stock KaihongOS 6.1.2.00 / OpenHarmony 6.1.0.35 / API 23（以及历史 QEMU TCG
  API23 测试镜像）。
- API 26 通用 x86_64 镜像尚不在本地归档/资源中；本轮未下载或生成新镜像。
- `OpenHarmony.MinApi.targets` 已在 API <23 fail-closed；API 23–26 映射在配置存在，
  但 API26 设备行为尚未实测。

**关闭条件（建议验收）：**

1. 准备官方通用 OpenHarmony 7.0 x86_64 API 26（或等价公开 x86_64）镜像，记录镜像版本/
   hash/内核/API 级别（不依赖 KaihongOS 私有行为）。
2. 运行 V0–V7 或针对性矩阵：API22 x64 构建 fail-closed、API23/API26 x64 构建通过、
   HAP 安装/权限、TLS/TZDIR/CRL、ASP.NET Core loopback/HTTP3、MAUI 绘制/输入/a11y、
   子窗口 fail-closed/平台差异、WebView、capture/soak。
3. 复核 stock 限制在 API 26 镜像上的实际行为（createdump、多窗口、procfs/hidepid、
   shell/资源 API），更新 `ohos-workload/docs/openharmony-x64-support-matrix.md`。
4. 记录 API 23–26 映射结论和新增/差异项；不声称支持 API20/22 x64。

### 2.3 官方/社区 x64 MAUI workload pack

**已观察：**

- 本地实验性 MAUI x64 切片/工作负载 pack 已用于构建和 V3/V5/V7 探针（不随产品发布，
  不是官方包）。
- 2027-01-02 只读检查上游 `dotnet/maui#42384`：状态 `open`，标题
  `OpenHarmony platform slice: public API disposition for D1-D4`，更新时间
  2026-12-24T13:45:58Z，comments 0，无 labels/assignees；无 disposition/官方包。
- 未向上游发表任何评论/PR/邮件。

**关闭条件（建议验收）：**

1. 上游 `dotnet/maui#42384` 形成 disposition 并发布/确认官方或社区 x64 MAUI workload
   pack（记录版本/来源/SHA）；
2. 用正式 pack 构建 `maui-graphics` 与 `webview` 探针（不依赖本地 `maui-x64-libs`
   切片），4 个 HAP 与 kit 的 V3/V4/V5/V7 在 stock VM（及关闭门槛 1/2 后对应环境）通过；
3. 记录 pack 与 workload 版本兼容矩阵，更新支持矩阵；在此之前保持“本地实验包可用、
   非官方包”的表述。

### 2.4 平台限制发布支持策略（createdump / 多窗口）

**已观察（stock API 23，1.0.25 回归原始结果）：**

- `createdump`：`PROCDIAG` `/proc/self/mem` access denied，`CREATEDUMP exit=255
  exists=False`（`open(/proc/14762/mem) ... No such file or directory`），
  `PROCBLOCK dumpable_before=0`；使用 release profile 后仍受 `hidepid=invisible` /
  dumpable 0 限制。现有决策是**不绕过** `PR_SET_DUMPABLE` / debug profile，不用测试
  镜像特权修改系统状态。
- 多窗口：`createSubWindowWithOptions` 返回 `undefined`，shell guard 受控失败
  `subwindow:Failed:surface=:id=0:bounds=0x0:code=801`，主窗口不崩溃；当前 stock
  KaihongOS 6.1 x86 不支持子窗口 API。
- 备用诊断路径：外部 glibc runner + hilog/host log（作为 createdump 的 fallback）。

**关闭条件（建议产品/支持决策，二选一）：**

- **接受为已知限制（推荐当前现实路径）：** 在发布说明/支持矩阵中明确
  `createdump` 不支持、多窗口 fail-closed `code=801`，不提供 debug profile /
  `PR_SET_DUMPABLE` 绕过；给出 hilog/外部 runner fallback；产品负责人书面确认接受后，
  仍只在门槛 1–3 关闭后讨论 release，而非自动 GA。
- **等待平台能力：** 若平台提供可用的 dumpable/procfs 或子窗口契约，重新评审并补测后再
  更新支持级别。

## 3. 当前可做 / 阻塞项

**现在可做（无需新硬件/镜像）：**

- KVM / bare-metal 操作手册与结果回传模板已整理：
  `ohos-workload/docs/openharmony-x64-kvm-baremetal-test-guide.md`、
  `ohos-workload/docs/openharmony-x64-kvm-baremetal-result-template.md`（`ohos-workload`
  `feature/openharmony-12` @ `0167339`）；
- 保持现有 x64 1.0.25/Sdk 1.0.12 证据与 handoff ZIP 冻结不变；
- 维护 11.0.2 发布检查清单与 x64 合并顺序（见
  `2027-01-02-ohos-11.0.2-release-checklist.md`）；
- 继续只读监控上游 `dotnet/maui#42384` 与官方 11.0.2/OpenSSL mirror 状态；
- 若需要新一轮 bare-metal/API26 测试，可基于现有 `x64-regression-handoff` kit 生成新的
  handoff（保留旧 ZIP，另建新文件）。

**当前阻塞：**

- 门槛 1：safe-input overlay KVM（WSL2 嵌套 + Docker QEMU）复跑已 **V0–V7 全部 PASS**，
  V3 精确 `entry-text:x64probe`，总耗时 749 s vs 766 s（-2.2%，在建议 <=5% 内）；但
  宿主机存在 Lean `arm64-run` 背景任务（运行前 83% 单核、运行后 load 26.77）、单次运行、
  无运行中 host 采样、非安静原生 KVM 且 **bare-metal 未执行**；仍需在安静原生 Linux KVM
  与 bare-metal 复跑最终确认性能/时序与 bare-metal；本机无 x86_64 资源；
- 门槛 2：无通用 API 26 x86_64 镜像；
- 门槛 3：上游 MAUI API disposition 未完成；
- 门槛 4：需产品/支持负责人确认限制策略。

## 4. 与发布/合并顺序的关系

- 本文四项是 x64 **正式发布/GA 前**的门槛，不阻塞 11.0.2 主发布线，也不阻塞按
  `2027-01-02-ohos-11.0.2-release-checklist.md` 的先后顺序推进 11.0.2 与 x64 focused
  merge。
- 在四项关闭前，任何对外表述仍保持 **bounded x64 feasibility（API 23+）**，不宣称
  API 20/22 x64、不宣称 GA/商店支持、不要求 KaihongOS API 26。
- 不因本计划修改任何冻结/11.0.2/cleanup 分支、已交付 ZIP 或现有归档哈希。
