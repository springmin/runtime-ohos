# RFC community#1831 announcement email draft (awaiting user confirmation)

**Status:** draft only; **not sent**. Sending requires explicit user confirmation.
**To:** `dev@openharmony.io`
**Cc:** CPF PMC / relevant SIG contacts (complete from the public OpenHarmony community channels before sending)
**Subject:** `[RFC] OpenHarmony .NET runtime / SDK / ASP.NET Core / MAUI support and maintenance (community#1831)`

```text
各位 OpenHarmony 社区开发者、CPF PMC 和跨平台框架相关 SIG 老师好：

我们提交了一份社区 RFC，提议 OpenHarmony 社区接收并共同维护 OpenHarmony 上的
.NET 平台支持（runtime / SDK / ASP.NET Core / MAUI 平台切片以及共享的
ohos-workload 平台层），并明确长期治理、维护和发布责任：

RFC PR: https://gitcode.com/openharmony/community/pull/1831
RFC 文件: rfcs/20261229-dotnet-openharmony-support.md
关联 Issue: https://gitcode.com/openharmony/community/issues/369
当前门禁：DCO/静态检查/格式化检查已通过，waiting_on_author 已移除，等待评审与发起人。

RFC 提议采用 OpenBSD 式 “社区支持（IsOfficial=false）+ 下游产品层” 模式：
不要求 Microsoft 发布官方 OpenHarmony 二进制包，不要求修改 OpenHarmony 系统
trust store，也不改变 Microsoft.Maui 公共 API 的最终裁定（D1–D4 仍由
https://github.com/dotnet/maui/issues/42384 处理）。upstream .NET 继续接收通用
平台使能代码与 CI；OpenHarmony 社区/SIG 负责治理、维护者、workload feed、签名
与发布/安全响应；HAP 打包、ICU/TZDIR/CA、静态 OpenSSL 等资产策略留在
workload/平台层。

希望社区优先帮助确认以下事项：
1. 归口与发起人：归 CPF PMC / sig_crossplatformui / TPC，还是新 SIG/工作组？
   sig_crossplatformui 当前公开范围未列 .NET/MAUI，请帮助确认 RFC sponsor
   （需要对应领域 Committer/Leader）及评审路径，并安排技术评审。
2. 支持矩阵：arm64 API 20/23/26 为主发布门禁，API 22 仅 band 兼容，API 21/24/25
   为配置/容器级，arm32 暂停，x64/KaihongOS 仅 bounded feasibility；需要确认状态
   标签及设备/CI 资源归属。
3. 平台契约：release/mobile 默认 AOT-only 与 JIT ACL/发布签名域、raw TLS NDK 提案、
   X.509/trust/CRL/OCSP API 与多证书校验问题、诊断/ptrace/createdump、syscall/seccomp
   契约、GSSAPI/Kerberos 需求、可选 OH Crypto provider。
4. 分发与安全资产：workload/feed、SDK 安装器/selfsign、静态 OpenSSL 3.5.10 LTS + PIC
   与 CVE 响应、ICU/TZDIR/CA bundle、ASP.NET Core runtime pack/libmsquic/x64 归属。
5. 设备与发布：设备 lab/CI runner 资源，以及 11.0.x / 12.0 发布节奏、支持周期与
   安全披露联系人。

最新验证进展（2026-12-31）：在 AGC 云调试的 API 20/23 物理真机上，使用已注册
mauidemo.dotnet.springmin.com 调试签名 HAP 完成了 HostApp AOT 产品 smoke+benchmark、
ICU 72.1/74.2、TZDIR、trust/TLS app/both 与 L7 baseline/in-tree R2R 启动回归；
门禁接受“云端物理真机 + Cloud Debug 日志/截图 + 已签名 HAP SHA-256”作为物理设备
验证。相关记录：
https://github.com/springmin/runtime-ohos/blob/feasibility/openharmony-x64-20261224/docs/plans/2026-12-31-ohos-api20-api23-device-results.md

本阶段不涉及代码 PR，也不影响 11.0.2 冻结/发布分支（等待官方 11.0.2 packs，预计
2027-01-12；12.0 正式社区发布对齐 upstream .NET 12 RTM/GA）。如果评审认为 RFC 范围
较大，建议保留本 RFC 作为总纲，将治理/支持矩阵、workload/发布、平台契约和 MAUI
OpenHarmony 侧承诺拆成专题 issue/RFC 分别评审。

感谢评审与指正！

[Name / GitCode / GitHub handle]
```

## Notes before sending

- Fill in the sender's name/handle and any public Cc addresses from the OpenHarmony community
  channels; do not guess private addresses.
- Sending the email, posting the paste-ready PR comment, or modifying upstream PR/issues still
  requires explicit user confirmation.
- The review packet `2026-12-29-ohos-rfc-1831-review-packet.md` remains the detailed reviewer
  decision summary and paste-ready PR comment source.
