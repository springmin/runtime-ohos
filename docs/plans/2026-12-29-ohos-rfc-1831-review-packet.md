# OpenHarmony RFC `community#1831` review packet

**Date:** 2026-12-29  
**RFC PR:** https://gitcode.com/openharmony/community/pull/1831  
**RFC file:** `rfcs/20261229-dotnet-openharmony-support.md`  
**Status:** PR open; DCO/静态检查/格式化检查 passed (gate `6b34e63c64650f998bf0de9e`,
2026-12-30 19:23 +08:00; codeCheck 0 issues, format_check success); linked Issue `#369`;
`waiting_on_author` removed; sponsor/SIG review pending.
**Purpose:** one-page decision summary for reviewers and a paste-ready PR comment. This is an
internal preparation document; it does not replace the RFC file or the OpenHarmony review.

## 1. Review summary

This RFC is an umbrella governance/architecture proposal for maintaining .NET on OpenHarmony
(`runtime`, `sdk`, `aspnetcore`, MAUI platform slice and the shared `ohos-workload` platform
layer) under the OpenBSD-style **community-supported with downstream product layer** model
(`IsOfficial=false`). It does not require Microsoft to publish official OpenHarmony binary
packs, does not change `Microsoft.Maui` API dispositions, and does not ask OpenHarmony to
modify system trust stores.

The model is: upstream `.NET` repositories keep generic platform enablement; OpenHarmony
community/SIG owns governance, maintainers, workload feed, signing and release/security
responsibilities; platform-specific HAP/asset/package policy stays in the workload/platform
layer.

## 2. Decisions requested from OpenHarmony reviewers

| # | Topic | Proposed default / current evidence | Decision owner / ask |
| --- | --- | --- | --- |
| 1 | Community home + RFC sponsor | `CPF PMC` / `sig_crossplatformui` / TPC / a new SIG or working group; `sig_crossplatformui` currently does not list .NET/MAUI; auto-assignees are `dong_jinguang`, `im-off-this-week` | Assign a **SIG Leader/Committer sponsor** and confirm the owning SIG/PMC; request SIG technical review meeting |
| 2 | Workload, repositories, feed, signing | Move workload packs/templates/TestHost/HAP targets/feed and SDK install wrapper/selfsign to OpenHarmony organization ownership; release integrity (`v<version>-openharmony`, immutable assets, `-rN`, SHA/signature audit) | Confirm receiving org/feed and owner for version cadence, release keys/certs, security disclosure and CVE response |
| 3 | Support matrix (D5/shared) | arm64 API 20/23/26 is the primary release gate; API 22 is band-compat only; API 21/24/25 currently configuration/container-level only; arm32 parked; x64/KaihongOS is bounded feasibility with no release/GA claim; minimum API 20; ICU API 20–22 → 72.1, API >=23 → 74.2 | Confirm supported/compatible/experimental/unsupported labels, x64 product boundary, physical API 20/23 and future API-band resource owners |
| 4 | Platform API / sandbox contracts | Release/mobile AOT-only by default; JIT ACL/platform contract ask; raw TLS NDK proposal for `communication_netstack`; expand X.509/trust/CRL/OCSP API and fix multi-cert `OH_NetStack_CertVerification` SIGSEGV; diagnostics/ptrace/createdump/EventPipe support boundary; app-domain syscall/seccomp contract; GSSAPI/Kerberos requirement decision; optional OH Crypto provider | Record decisions/proposals with the relevant platform SIG/component owners; no fork-only public ABI or hidden JIT/ACL bypass in upstream |
| 5 | Packaging, security and distribution assets | Static OpenSSL 3.5.10 LTS + PIC default/`no-shared` forbidden and CVE runbook; ICU/TZDIR/CA bundle policy; ASP.NET Core runtime pack + `libmsquic`/HTTP3/x64 pack ownership; ACL/AGC/signing-profile policy (e.g. `READ_PASTEBOARD`, `READ_CONTACTS`, Kit entitlements) | Confirm long-term owner and hosting for assets/feed; clarify public OpenHarmony vs HarmonyOS/HMS Kit scope and ACL profile path for ordinary apps |
| 6 | MAUI OpenHarmony-side commitments and limits | D3: 23 capability types (Map/Account/Push/LiveView/TTS/SecureStorage/SubWindow) + 3 entry types need support/ownership/permission boundaries; D4: `OpenHarmonyView` pre-stable trim commitment/evidence; D2 toolkit adapter confirmation; MediaKit/DRM/EME/MPEG-4P2, a11y service, clipboard ACL, freeform/multi-window and Map launcher query API are platform limitations/questions | Confirm OpenHarmony-side support boundary and owner for each capability; **MAUI API board D1/D2/D4 remains `dotnet/maui#42384` and is not decided by this RFC** |
| 7 | Device and CI resources | Physical API 20/23 arm64 devices are missing release-gate assets; API 26 CI device and API 22 band device exist; x64 physical/KVM, stock VMware and arm64 native-host toolchain remain external/resources | Identify device lab/borrow source, CI runner resources and owner for running API 20/23, x64 and container matrices |
| 8 | Release and support policy | 11.0.x is the shipped line; 11.0.2 waits official packs (expected 2027-01-12); formal 12.0 community release aligns with upstream .NET 12 RTM/GA (expected 2027-10+); no new `-ohos` tags; release gates and support-matrix ownership | Confirm release cadence owner, 11.0.x/12.0 support period, security contact and community release/feed hosting |

## 3. Suggested scope split if reviewers consider the RFC too broad

Keep `community#1831` as the umbrella governance/support model, then resolve detailed design
in focused follow-up issues/RFCs under the confirmed SIG/PMC:

1. **Governance/support matrix/device-CI** — SIG home, maintainers, support labels and device
   lab ownership.
2. **Workload/feed/release/signing/security assets** — OpenHarmony org/feed migration,
   `dotnet-ohos`/selfsign, static OpenSSL/CVE, ICU/TZDIR/CA, ASP.NET Core runtime pack and
   `libmsquic`.
3. **Runtime/platform contracts** — JIT ACL/release profile, raw TLS NDK, X.509/trust/CRL/OCSP,
   diagnostics/ptrace/createdump, syscall/seccomp contract, GSSAPI/Kerberos, optional OH Crypto.
4. **MAUI OpenHarmony commitments** — D3 capability/ownership/Kit boundaries and D4 pre-stable
   trim evidence; D1/D2/D4 API-board decisions stay in `dotnet/maui#42384`.

## 4. Paste-ready PR comment

```markdown
@dong_jinguang @im-off-this-week 您好，补充一个便于评审的一页决策摘要。RFC 是跨
runtime / SDK / ASP.NET Core / MAUI 及 workload 平台层的总纲，目标是在 OpenBSD 式
`IsOfficial=false` 社区支持 + 下游产品层模式下明确长期维护分工；不要求 Microsoft
发布官方 OpenHarmony 二进制包，不改变 `Microsoft.Maui` API board 的 D1–D4 裁定，也不
要求修改系统 trust store。

需要社区优先确认：
1. **归口与发起人**：归 CPF PMC / `sig_crossplatformui` / TPC，还是新 SIG/工作组？
   `sig_crossplatformui` 当前公开范围未列 .NET/MAUI，请帮助确认 RFC sponsor 与评审路径。
2. **支持矩阵**：arm64 API 20/23/26 为主发布门禁；API 21/24/25 当前仅配置/容器级；
   arm32 暂停；x64/KaihongOS 仅为 bounded feasibility、无 release/GA 声明；需要确认
   各状态标签及设备/CI 资源归属。
3. **平台契约**：JIT ACL/发布签名域（否则 release/mobile 默认 AOT-only）、raw TLS NDK
   提案、X.509/trust/CRL/OCSP API 扩展与多证书校验 SIGSEGV 修复、诊断/ptrace/createdump、
   app-domain syscall/seccomp 契约、GSSAPI/Kerberos 需求、可选 OH Crypto provider。
4. **分发与安全资产**：workload/feed、SDK 安装器/selfsign、静态 OpenSSL 3.5.10 LTS + PIC
   及 CVE 响应、ICU/TZDIR/CA bundle、ASP.NET Core runtime pack/`libmsquic`/x64 归属。
5. **MAUI OpenHarmony 侧**：D3 capability APIs（Map/Account/Push/LiveView/TTS/SecureStorage/
   SubWindow）的支持边界与长期维护、D4 `OpenHarmonyView` pre-stable trim 证据、Kit/ACL/
   签名 profile 路径及 MediaKit/DRM/无障碍/自由窗等平台限制。D1/D2/D4 的 API 可见性仍由
   `dotnet/maui#42384` MAUI API board 决定，不在本 RFC 内裁定。

如果评审认为范围较大，建议保留本 RFC 作为总纲，将上述 1–4 项拆成专题 issue/RFC 分别
评审；当前阶段不涉及代码 PR，也不影响 11.0.2 冻结/发布分支。相关背景：
https://github.com/dotnet/runtime/issues/132866 （.NET upstream tracking）；
https://github.com/dotnet/maui/issues/42384 （MAUI API board，独立于本 RFC）。
```
