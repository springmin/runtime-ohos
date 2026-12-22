# OpenHarmony .NET long-term platform work schedule

**Date:** 2026-12-22
**Status:** planning / scheduling record. No upstream PR, frozen branch, or release artifact is
modified by this document.
**Scope:** long-term platform items that are not part of the immediate 12.0 release/device gate
(see `2026-12-21-ohos-openbsd-model-reassessment-api20-23-26.md`): W^X/JIT, PAL/syscall
contract, diagnostics, GSSAPI/Kerberos, OH Crypto primitives, raw TLS NDK, in-tree R2R,
x64/upstream CI, and MAUI API board/upstream PR preparation.
**Related:** `2026-12-17-ohos-fork-only-ledger.md`,
`2026-12-20-ohos-os-porting-gap-vs-macos-openbsd.md`,
`2026-12-21-ohos-openbsd-model-reassessment-api20-23-26.md`,
`sdk-ohos/docs/plans/2026-12-11-ohos-12.0-readiness.md`,
`maui-ohos/docs/openharmony-api-review.md`.

## 1. Priority rules

1. **Release gates first:** r8/1.0.22 upload/SDK pin, official 12.0 assets/pin/release notes,
   physical API 20/23 device matrix, and 11.0.2 backport prep stay ahead of long-term work.
2. **Fork-first where upstream is not ready:** do not add fork-only public ABI or platform
   policy to upstream runtime/sdk. Keep generic platform enablement small and upstreamable;
   keep distribution/HAP/OpenSSL policy in workload/SDK.
3. **Decision before implementation:** platform-dependent items (W^X/JIT, diagnostics, raw
   TLS NDK) start with a written decision packet / upstream proposal; implementation only
   after a confirmed platform/API/signing contract or explicit product decision.
4. **Preserve constraints:** static OpenSSL 3.5.10 LTS + PIC remains the default; `no-shared`
   is forbidden; ICU bands 11–22 -> 72.1 and API >=23 -> 74.2; frozen 11.0.2/release branches
   are not touched; no new `-ohos` tags; upstream PRs/branches are not opened/modified without
   explicit confirmation.

## 2. Workstreams

| ID | Workstream | Layer / owner | Current state | Dependencies / gates | First concrete step | Exit / decision gate | Target phase |
| --- | --- | --- | --- | --- | --- | --- | --- |
| L1 | W^X / JIT compliance path | OpenHarmony platform + runtime | Release/mobile default AOT-only; JIT relies on `DOTNET_EnableWriteXorExecute=0`, anonymous RWX, hidden JITFORT prctl / experimental ACL | Needs OpenHarmony official JIT ACL/API + release signing profile; otherwise accept AOT-only policy | Write one-page decision packet: options, risks, what would be required from OpenHarmony/Huawei; confirm with platform contact | Approved ACL/JIT API and release-profile matrix, **or** formally freeze release/mobile AOT-only and document debug/experimental-only JIT limits | Phase D (external dependency) |
| L2 | PAL/syscall contract audit | runtime-ohos | Most behavior inherits Linux/musl; known gaps: `close_range` fallback, `get_mempolicy`/NUMA skip, `rseq` fallback, `clone3` musl fallback, `ptrace`/`process_vm_readv`/`perf_event_open` unavailable, `/etc/os-release` and parts of `/sys`/`/system` unreadable | None for audit; runtime tests/CI | Turn `2026-09-01-ohos-syscall-audit.md` + `2026-10-05-ohos-platform-limitations.md` into a per-path audit table (`TARGET_LINUX` vs `TARGET_OPENHARMONY`, tested/fallback/blocked) and add regression assertions where possible | Every audited path has owner, fallback/unsupported status, and test/evidence; no undocumented Linux/musl assumption | Phase A/B (start now) |
| L3 | On-device diagnostics / createdump / EventPipe | runtime diagnostics + workload | Device sandbox policy limits ptrace/createdump/debugger dump; current fallback is external glibc x64 runner + hilog/host logs; aspnetcore doc has a historical 2026-12-08 createdump success record that conflicts with latest limitation notes | Needs revalidation on current device images/policy; platform support for ptrace/dump if full support desired | Re-run/reconcile createdump evidence; draft support matrix (createdump/SOS/dotnet-dump/profiler/EventPipe) and prototype EventPipe or crash-report fallback if useful | Documented support/unsupported matrix + external-runner procedure; or platform-supported dump path with device acceptance | Phase A/B (revalidation first) |
| L4 | Native GSSAPI / Kerberos | runtime native + prereqs/community | `System.Net.Security.Native` skipped; managed NTLM fallback; local MIT krb5 1.22.2 + Heimdal 7.8.0 dev env available; no OHOS target cross-build/distribution | Product requirement decision; if yes, cross-compile krb5/Heimdal and package native lib | Ask product owners whether Negotiate/Kerberos is required; if no, close as documented unsupported; if yes, prototype cross-build in prereqs/community | Yes: target build + `System.Net.Security.Native` tests/device validation; No: formal unsupported entry in support matrix | Phase B (decision gate) |
| L5 | OH Crypto primitives provider (optional) | runtime fork / optional future upstream | Not started; OH_Crypto/HUKS covers primitives but not X.509/TLS/ASN.1; static OpenSSL remains required | Needs 4–6 week spike; platform API/NDK/HUKS availability; no 12.0 release dependency | Write spike charter (SHA-2/HMAC/AES-GCM/RSA/ECDSA/RNG, API availability HAP vs shell, fail-closed fallback) and estimate; schedule only if CVE/size goals demand | Go/no-go with coverage matrix, error mapping, perf within 10%, `UseOpenSsl` fallback and maintenance estimate | Phase C (optional, after 12.0) |
| L6 | Raw TLS NDK `OH_TlsClient_*` | OpenHarmony communication_netstack + upstream | Proposal only (`2026-12-11-ohos-raw-tls-ndk-proposal.md`); runtime `PalTls_*` seam exists but opaque-handle swap is only partial | Upstream API review/landing in platform; no fork-local `OH_*` ABI | Prepare issue/upstream proposal packet when user confirms; keep fork `PalTls_*` internal and OpenSSL default | NDK lands in OpenHarmony SDK; runtime Phase 4 backend + full TLS matrix; then Phases 5–6 cleanup after two green cycles | Phase D (platform-dependent) |
| L7 | In-tree R2R / Crossgen2 default | runtime + sdk | OpenHarmony in-tree R2R disabled by default; stock-crossgen2 overlay/switch remains; `#139424`/`sdk#57618` open | Upstream target-OS list PRs merge; then validate on API26/22/container bands | Prepare cleanup patch after upstream merges: remove mirror/overlay, enable in-tree path, verify R2R header + device startup/regression | In-tree Crossgen2/R2R default on supported API bands; no stock overlay dependency; perf/startup no regression >5% | Phase B (after upstream PRs) |
| L8 | x64 verification + arm64 native host toolchain | runtime/sdk/CI | arm64 is primary; amd64 API26 container available; x64 runtime pack build/CLI/ICU validation not done; arm64 native full build lacks arm64 NDK asset (SDK only `native-linux-x64`), host quirks recorded | CI/container access; no physics x64 device required for userland validation; product demand for x64 release | Run x64 runtime pack/CLI/ICU/TZDIR/trust container matrix; evaluate adding arm64 NDK asset or QEMU/x64 cross path for native host build | Documented x64 support level (build/container-only or release); arm64 host build recipe either works or is explicitly out-of-scope with qemu/x64 fallback | Phase B/C (x64 container first) |
| L9 | Upstream runtime CI/test expansion | runtime upstream + CI/infra | Upstream community leg only runs `clr.runtime+libs.native` cross-build; no PAL/lib/JIT/GC/Helix/diagnostic matrix; self-hosted OHOS runner queued/offline issues | Runner availability; upstream maintainer agreement; avoid touching fork CI only | List smallest PR-ready test legs (PAL/smoke + x64/arm64 cross-build + ICU/native-libs tests); fix/restore runner scheduling | Accepted upstream CI legs with recorded green runs; downstream gates stay only for fork-only packaging/device contracts | Phase B/C (infra-dependent) |
| L10 | MAUI API board decisions + upstream PR prep | maui-ohos + MAUI API board | Technical review done; board decisions pending; baselines current (Core 57 types / 3,689 lines, Controls 42 types / 8,678 lines as of 2026-12-22); XML docs for 7 handlers + accessibility node/enum added 2026-12-22; proposal count 4 resolved | API board review; baseline regeneration after decisions; `verify-slice.sh --tfm` after edits | Submit decision packet: (1) 48 Core feature APIs public/internal, (2) 29-handler set + view base all-or-nothing public/internal, (3) 322-member `OpenHarmonyView` surface trim, (4) media-surface lifecycle methods `Attach/Detach/AttachOverlay/DetachOverlay/Arrange/SetAspect/SetSource` internalize; verify baseline/analyzer gate after docs; then draft upstream PR (only with explicit confirmation) | Board-approved visibility/dispositions; regenerated `Core`/`Controls` `PublicAPI.Unshipped.txt`; `verify-slice.sh --tfm` pass; then upstream PR | Phase A/B (packet now; PR later) |
| L11 | MAUI documented UI limits follow-up | maui-ohos / workload | Recorded limits in `docs/openharmony-slice-notes.md`: selector tap-to-select, keyboard accelerator public surface/consumed key, animated images only first frame, RTL bidi/horizontal scroll/swipe geometry, media single player + missing volume/speed/loop, map NavigationMode/TryOpen semantics, flyout icons/FlyoutHeaderBehavior/animations, TableView `Cell.ForceUpdateSize` | Prioritize by product impact; some need upstream MAUI API additions | Triage limits into fixable-in-fork vs upstream-MAUI dependency vs accepted degradation; tackle small fork fixes first and update notes | Each limit has status (fixed with test / upstream issue / accepted degradation); no silent gaps | Phase C/D (prioritized) |
| L12 | Release/service and docs hygiene | all repos | r8/1.0.22 local awaiting GitHub credentials; 12.0 official assets/pin pending; physical API20/23 gate; 11.0.2 waits official packs 2027-01-12; stale docs reconciled 2026-12-22 | GitHub credentials, device access, official upstream packs | Finish r8 upload/pin/full-build rerun; then official 12.0 community release; update docs as evidence changes | Release checklist and ledger current; no stale unchecked boxes or contradictory statements | Phase A/P0 (continuing) |

## 3. Phased schedule

Dates are target windows, not commitments; stop/go gates above take precedence.

### Phase A — next 2 weeks (no external platform dependency)

- Complete **L12** immediate release work: upload r8/1.0.22 (needs GitHub credentials), switch
  SDK workflow pin, rerun `ohos-standard-full-build`, update release notes/ledger; then start
  official 12.0 asset/pin closure.
- Start **L2** PAL/syscall audit table and evidence inventory.
- Start **L3** createdump evidence reconciliation and diagnostics support matrix draft.
- Advance **L10**: XML docs for the 7 handlers + accessibility node/enum and proposal counts
  are done as of 2026-12-22; prepare/submit the API-board decision packet (no visibility change
  until approved), then regenerate baselines and run `verify-slice.sh --tfm`.
- Keep **L12** docs hygiene current after each release/validation change; keep frozen branches
  untouched.

### Phase B — next 4–8 weeks (decision + upstream-dependent)

- After `#139424`/`sdk#57618` merge: execute **L7** in-tree R2R/Crossgen2 cleanup and validation.
- Run **L8** x64 runtime pack/CLI/ICU container validation; assess arm64 host toolchain path.
- Hold **L4** GSSAPI/Kerberos go/no-go decision with product owners; if yes, start
  prereqs/community cross-build spike.
- Hold **L1** W^X/JIT decision packet review with platform owners; freeze AOT-only policy if
  no ACL/API is available.
- Submit **L10** decision packet to MAUI API board; after disposition, implement visibility
  changes, regenerate baselines, run `verify-slice.sh --tfm`, and prepare upstream PR draft
  (opening it requires explicit confirmation).
- Propose **L9** smallest upstream CI/test legs and restore self-hosted runner reliability.

### Phase C — 8–16 weeks / optional

- **L2** implement fixes/explicit fallbacks found by the audit and add regression tests.
- **L3** implement chosen diagnostics/EventPipe/crash-report approach if justified.
- **L5** OH Crypto provider spike only if product/CVE/size goals justify the 4–6 week effort.
- **L8** x64 release-level support decision if emulator/2in1 demand is confirmed.
- **L11** fix prioritized fork-local MAUI limits; file upstream MAUI requests for
  API-dependent ones.
- **L6** follow up raw TLS NDK proposal only after platform/upstream acceptance and explicit
  confirmation; keep forks free of public `OH_TlsClient_*`.

### Phase D — external/platform-dependent (no fixed date)

- **L1** JIT ACL/API if OpenHarmony releases a supported contract.
- **L3** on-device dump if sandbox policy/APIs change.
- **L6** `OH_TlsClient_*` NDK implementation/integration after platform API exists.
- API 21/24/25 images/devices, arm32 toolchain/device, full native MediaKit/DRM/a11y/services
  only if product investment is approved; otherwise keep documented as unsupported.

## 4. Review cadence and evidence

- Re-check upstream PR/CI status and device/container evidence before each release or weekly
  during active work; record results in the relevant plan doc with date-stamped addenda.
- Every long-term item moving from plan to code must have: existing evidence/decision record,
  minimal patch scope, gate/test command, rollback/fallback story, and owner.
- Keep release-blocking evidence (official assets, API20/23 device matrices, 11.0.2 official
  packs, upstream #17948/#139424/#57618/#1863) separate from opportunistic long-term work.
- Do not create new `-ohos` tags, rewrite frozen/history branches, or alter upstream PRs or
  branches without explicit user confirmation.
