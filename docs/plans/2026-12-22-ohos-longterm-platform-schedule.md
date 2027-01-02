# OpenHarmony .NET long-term platform work schedule

**Date:** 2026-12-22
**Updated (2027-01-02):** rebuilt candidate `1.0.25` / Sdk `1.0.12` completed stock
KaihongOS 6.1.2.00 x86_64/API 23 VMware VM **V0–V7 PASS** (report sha256 `a7565859...`,
result tar `14e5a361...`, full submission ZIP `07e64d0b...`, evidence directory
`/storage/Users/currentUser/ohos-evidence/openharmony-workload-1.0.25-1.0.12-20270101/evidence/x64-1.0.25-regression-20270102/`
with complete build-side/V7 screenshot verification; §5i). Evidence archive is frozen complete
(no further chasing of the first NU1102 log). Future handoff script fix landed in
`ohos-workload feature/openharmony-12` @ `b21d838` (embeds contract
`Directory.Build.targets`; delivered ZIP `9ff21909...` unchanged). 11.0.2 release-day
checklist and x64 merge/release order prepared in
`2027-01-02-ohos-11.0.2-release-checklist.md` (§5j); no pins/frozen branches changed. Bounded
x64 feasibility only; no release/GA claim; official 11.0.2 packs still awaited (expected
2027-01-12).
**Updated (2027-01-01):** x64/KaihongOS 6.1.2.00 VMware handoff regression for the synced
12.0 / `1.0.24` / Sdk `1.0.11` candidate passed **V0–V7** (V7 optional supplemental
WebView probe; V0–V6 offline, V7 accessed `https://example.com/` via VM NAT). Exact bundle/
host/abc/MAUI assets and release-profile signing verified; full evidence archived at
`/storage/Users/currentUser/ohos-evidence/openharmony-workload-1.0.24-1.0.11-20270101/evidence/x64-handoff-20270101.tar.gz`
(sha256 `fa917e92...`). Bounded x64 feasibility only, no x64 release/GA claim; official
11.0.2 packs still awaited (expected 2027-01-12); see §5g. 2027-01-01 support prep
(API23 fail-closed, asset set 2, bundle verifier, durable WebView probe, MAUI pack determinism,
focused runtime merge branch) recorded in §5h and
`2027-01-01-ohos-x64-focused-merge-set.md`; frozen branches untouched.
**Updated (2026-12-29):** stock VMware x64 public-network 9-check completed on stock KaihongOS
6.1.2.00 x86_64/API 23 with `PUBLICNET_RESULT ok passed=9 failed=0` (tarball sha256
`aef5480a0cd5fd6c5c6674ccc12c7ed7e0a0b5187445e21ef2e07842b849d97c`; first-run
`tls-expired-badssl` was transport rejection). Strict rerun on 2026-12-29 obtained
`tls-expired-badssl ok(rejected:Authentication failed, see inner exception.)` with full 9/9
(tarball sha256 `e7d44fe75cdd3afe6b1eb6e0e1f160ce9ae56e623e24ea1b682b17fd282f2fa5`); rerun
self-signed/untrusted-root were transport rejections, so across both runs each badssl endpoint
has at least one strict `AuthenticationException` (no single run all four strict; both contract
PASS). Positive OCSP fixture validated on API 26 arm64 (`revoc_ocsp_good ok=True status=[]`,
`ocsp_good_requests=1`).
**Updated:** 2026-12-28 (L8: stock KaihongOS 6.1.2.00 x86_64 VMware validation completed
with the signed kit: JIT/AOT, WebFull 23/23 including HTTP/3, MAUI/input/801 subwindow,
all three capture methods and ~10m56s stability passed; `createdump` procfs boundary remains;
T4 system-fixture exception clarified as expected on stock; HTTP/3 ILLink trim fixed in
`d838dbe27cd`, boot35/stock VMware both pass, fix promoted to `feature/openharmony`
`04b86bc62b3`, and arm64 allpacks CI run `52188447643` built/packaged the arm64 runtime feed
whose `System.Net.Http.dll` (sha256 `d2429330...`) retains `TrySendUsingHttp3Async`; arm64
12.0 HAD-W32 API 26 device WebFull run1/run2 passed 23/23 with HTTP/3 and QUIC; runtime-pack
HTTP/3 ILLink CI guards added (runs `52261863951`/`52261869584` green); revised manual-only
kit `x64-kaihongos-test-kit-20261228` published; separate public-network capability track
started and arm64 API 26 public TLS/HTTP2/HTTP3 checks passed; x64 local QEMU TCG follow-up
passed 5/5 (boot38, disposable test image; stock x64 public validation open), kept separate
from the stock offline baseline; physical bare-metal/KVM, x64 public stock-image validation,
official x64 MAUI pack and release decision remain open; L1/L4/L6
decision packets and `dotnet/maui#42384` still pending; no frozen/release constraint changed)
**Upstream update (2026-12-29):** `dotnet/arcade#17948` merged 2026-12-27
(`2b0d61eb66f7`); merged props SHA matches consumer repos and rollout check is 11/11 PASS.
`#139424`/`sdk#57618` overlap with `am11` replacement PRs (`arcade#17963`, `sdk#57753`,
`runtime#139965`) and await maintainer direction. 2026-12-29 status comment posted on
`dotnet/runtime#132866` with explicit user confirmation.
**Status:** planning / scheduling record. No upstream PR, frozen branch, or release artifact is
modified by this document.
**Timeline assumption:** upstream .NET 12 is expected to release after **2027-10** (RTM/GA).
The upstream feature/RC merge window is earlier than the release date; use **2027-06-30** as
the internal target for high-value upstream changes to be merged or in final review, with
2027-07/08 as buffer before upstream 12.0 branch cut/RC freeze.
**Release strategy:** 11.0.x remains the shipped product line; 11.0.2 waits official 11.0.2
packs (expected 2027-01-12). The fork's 12.0 dev/prerelease chain (`r8`/1.0.22 validated)
is an upstreamization + validation platform. **Do not freeze official 12.0 community assets
or flip product `versions.env` pins early**; align the formal 12.0 community release with
upstream 12.0 RTM/GA (2027-10+) after upstreamed changes land.
**Scope:** long-term platform items from
`2026-12-21-ohos-openbsd-model-reassessment-api20-23-26.md`: W^X/JIT, PAL/syscall contract,
diagnostics, GSSAPI/Kerberos, OH Crypto primitives, raw TLS NDK, in-tree R2R, x64/upstream CI,
MAUI API board/upstream PR preparation, and release/docs hygiene.
**Related:** `2026-12-17-ohos-fork-only-ledger.md`,
`2026-12-20-ohos-os-porting-gap-vs-macos-openbsd.md`,
`2026-12-21-ohos-openbsd-model-reassessment-api20-23-26.md`,
`sdk-ohos/docs/plans/2026-12-11-ohos-12.0-readiness.md`,
`aspnetcore-ohos/docs/plans/2026-12-07-ohos-12.0-readiness.md`,
`maui-ohos/docs/openharmony-api-review.md`.

## 1. Priority rules

1. **Close current line first, keep it small:** finish 11.0.2 servicing after official packs;
   keep the 12.0 dev validation lane green; do not start a formal 12.0 GA freeze now.
2. **Use the 2027 upstream window:** prioritize work that upstream runtime/sdk/Arcade/MAUI can
   accept as generic platform enablement before upstream 12.0 freeze (target 2027-06-30).
3. **Fork-first where upstream is not ready:** do not add fork-only public ABI or platform
   policy to upstream. Keep generic platform code small, single-topic, upstreamable; keep
   distribution/HAP/OpenSSL policy in workload/SDK.
4. **Decision before implementation:** platform-dependent items (W^X/JIT, diagnostics, raw TLS
   NDK, Kerberos) start with a written decision packet/proposal; implementation only after a
   confirmed platform/API/signing contract or product decision.
5. **Preserve constraints:** static OpenSSL 3.5.10 LTS + PIC remains default; `no-shared`
   forbidden; ICU bands 11–22 -> 72.1 and API >=23 -> 74.2; frozen 11.0.2/release branches are
   not touched before official packs and user confirmation; no new `-ohos` tags; upstream PRs/
   branches are not opened/modified without explicit user confirmation.

## 2. Workstreams and scheduling

Owner values are role owners for now; concrete personal assignments can be added without
changing the workstream IDs.

| ID | Workstream | Layer / role owner | Current state | Dependencies / gates | First concrete step | Exit / decision gate | Target window |
| --- | --- | --- | --- | --- | --- | --- | --- |
| L1 | W^X / JIT compliance path | OpenHarmony platform + runtime | Release/mobile default AOT-only; JIT relies on `DOTNET_EnableWriteXorExecute=0`, anonymous RWX, hidden JITFORT prctl / experimental ACL; 2026-12-24 one-page decision packet `2026-12-24-ohos-wx-jit-acl-decision-packet.md` ready (recommend freeze release/mobile AOT-only + keep platform ACL ask) | Needs OpenHarmony official JIT ACL/API + release signing profile; otherwise accept AOT-only policy | Write one-page decision packet and confirm with platform contact; no upstream code before platform contract | Approved ACL/JIT API and release-profile matrix, **or** formally freeze release/mobile AOT-only and document debug-only limits | Decision packet 2027-01–03; implementation platform-dependent (Phase D) |
| L2 | PAL/syscall contract audit | runtime-upstream + runtime-fork | Most behavior inherits Linux/musl; known gaps: `close_range` fallback, `get_mempolicy`/NUMA skip, `rseq` fallback, `clone3` musl fallback, `ptrace`/`process_vm_readv`/`perf_event_open` unavailable, `/etc/os-release` and parts of `/sys`/`/system` unreadable; audit completed 2026-12-22, `<pthread.h>` candidate withdrawn 2026-12-23 (redundant on main; fork includes removed `11ecd9874c2`) | None for audit; generic fixes need runtime tests/upstream review | Audit table recorded in `2026-12-22-ohos-pal-syscall-contract-audit.md`; split remaining generic tests/CI into small PRs | Every audited path has owner/status/evidence; generic fixes/tests merged upstream where accepted | Audit 2026-12–2027-01; generic fix PRs 2027-02–05 |
| L3 | On-device diagnostics / createdump / EventPipe | runtime diagnostics + device-lab | JIT app-internal `createdump -f` verified scoped on API 26 (CI run `51343797080`, 2,049,306,624-byte dump, `DUMP` header, `hello-web jit device round PASS`); follow-up host CLI probe run `51351989683` recorded crash-time minidump `Permission denied (/proc/<pid>/mem)` and external attach/EventPipe `ServerNotAvailableException` (no diagnostics IPC socket); AOT negative control passed in follow-up run `51355806403` (AOT HAP contains no `createdump`/`libcoreclr`/`libmscordaccore`; `DiagClient` reported `createdump missing` without crash); support matrix in `2026-12-23-ohos-diagnostics-revalidation.md`; external glibc runner + hilog/host logs are the attach fallback | External attach requires platform ptrace/dump policy; remaining diagnostics probes optional | Keep scoped createdump wording in aspnetcore/runtime docs; optionally probe crash-time minidump/EventPipe on API26 | Documented support/unsupported matrix + external-runner procedure (done for JIT app-internal createdump); optional generic work 2027-03–06 | Revalidation done 2026-12-23; optional generic work 2027-03–06 |
| L4 | Native GSSAPI / Kerberos | runtime native + prereqs/community + product | `System.Net.Security.Native` skipped (`#136194` upstream); managed NTLM fallback; local MIT/Heimdal dev env available; no OHOS target build; 2026-12-24 one-page decision packet `2026-12-24-ohos-gssapi-kerberos-decision-packet.md` ready (default: document unsupported unless product requires) | Product requirement decision; no upstream reopen of skip unless platform supplies krb5/gssapi | Ask product owners whether Negotiate/Kerberos is required; if no, close as documented unsupported; if yes, prereqs/community cross-build + fork libs | Yes: target build + tests/device validation; No: formal unsupported entry in support matrix | Product decision 2027-01–02; if yes cross-build 2027-02–04 |
| L5 | OH Crypto primitives provider (optional) | runtime-fork / optional future upstream | Not started; OH_Crypto/HUKS covers primitives but not X.509/TLS/ASN.1; static OpenSSL remains required | Needs 4–6 week spike; platform API/NDK/HUKS availability; no 12.0 blocker | Write spike charter and estimate only if CVE/size goals demand; otherwise keep deferred | Go/no-go with coverage matrix, error mapping, perf within 10%, `UseOpenSsl` fallback | Optional 2027-03–06; do not block 12.0 |
| L6 | Raw TLS NDK `OH_TlsClient_*` | OpenHarmony communication_netstack + upstream | Proposal only (`2026-12-11-ohos-raw-tls-ndk-proposal.md`); runtime `PalTls_*` seam exists, opaque-handle swap partial; 2026-12-24 one-page decision packet `2026-12-24-ohos-raw-tls-ndk-decision-packet.md` ready (recommend platform proposal, keep static OpenSSL 3.5.10 PIC default) | Upstream API review/landing in platform; no fork-local `OH_*` ABI | Prepare/submit platform proposal through OpenHarmony/communication_netstack (requires confirmation); keep fork `PalTls_*` internal and OpenSSL default | NDK lands in OpenHarmony SDK; runtime Phase 4 backend + full TLS matrix; then cleanup after green cycles | Proposal 2027-01–03; implementation platform-dependent (likely after 12) |
| L7 | In-tree R2R / Crossgen2 default | runtime-upstream + sdk-upstream | Upstream `#139424`/`#139965`/`sdk#57753`/`arcade#17963` merged and fork branches synced; fixes `88c5e3bb51`/`3cec361c99`; run `52863614749` success (`sdk-artifact PASS`, runtime pack 43.8 MB, aspnetcore R2R 132/132); 2026-12-31 validation passed runtime R2R headers 101/181 (80 tiny facades PureIL) + ASP.NET 132/132, API26/API22 device startup within ±1.3%, API20/23 cloud physical-device baseline vs in-tree R2R startup within 5% (+1.9%/+1.1%; 181/246→101/246 R2R), containers API20/23/26 within 5% regression bound (medians -6.1%/+3.8%/+1.5%) and full-ICU/TZ smoke green; stock overlay/RID mirrors retained | Formal 11.0.2 run after official 11.0.2 packs (expected 2027-01-12) | Re-run full build with official 11.0.2 packs; then remove RID graph mirrors/stock-crossgen2 overlay/switch and revalidate release | In-tree Crossgen2/R2R default on supported API bands; no stock overlay dependency; perf/startup no regression >5% | 2027-01–04 |
| L8 | x64 verification + arm64 native host toolchain | runtime/sdk + CI/infra | arm64 primary; amd64 API26 container available; 2026-12-25/26 x64 runtime packs built (CI `51731667021`), x64 native host/ICU 74.2/workload packs and signed x64 HAP packaging validated, pinned feasibility assets on `runtime-ohos@ci-x64-workload-assets`; signed JIT/NativeAOT HAPs clean-installed/launched on official KaihongOS 6.1.2.00 x86 image in QEMU TCG VM (test-image-only 4 GiB data, root test service copying hdcd permissions, abilityms timeout ratio 9, app-freeze watchdog patch, test root CA fixture) with `X64_HAP_RESULT ... cultures=860`, `X64_HAP_AOT_RESULT ... dynamicCode=False`, `TZPROBE ... zones=419 jan=01:00:00 jul=02:00:00`, local trust chain custom+system pass and self/expired reject; x64 minimal ASP.NET Core Kestrel loopback, local SslStream TLS 1.3 custom/system positive + self/expired/wrong-host reject, and MAUI/x64 window/GraphicsView draw/canvas present/lifecycle validated in QEMU TCG (boot17-boot19); createdump blocked by app-sandbox proc hidepid=invisible (`open(/proc/<pid>/mem)` ENOENT), x64 Sdk `Index.ets` resolvePayloadDir x86_64 fix shipped in Sdk 1.0.10/manifest 1.0.23 prerelease r9 + offline Internal.Assets package + selftests (53/53, 105/105, 220/0) + boot20 BaseDirectory verified + boot21-boot24 expanded loopback ASP.NET 18/18 (static assets + DataProtection restart persistence) and MAUI draw/tap + boot25-boot29 ASP.NET 19/19 (offline HTTP proxy), offline CRL revocation (chain/TLS revoked -> [Revoked]/reject, distinct CDP URLs), MAUI a11y shadow nodes/announce, app-side `OH_Drawing_BitmapGetPixels` pixel readback, calibrated Button/Tap/Swipe/Entry input, subwindow request `createSubWindowWithOptions` resolves `undefined` / no child (`findWindow` 1300002; 1.0.11 shell guard reports code 801, x64 multi-window unsupported on this image), boot30 ASP.NET 21/21 offline HTTPS CONNECT proxy, presented-surface `uitest dumpLayout` 23 nodes + `screenCap` 1280x800 RGBA PNG matching MAUI palette/geometry with test-image-only a11y/capture permissions (`snapshot_display` DMS/RS nullptr remains unusable), boot30-boot34 x86_64 libmsquic bundling + HTTP/3 attempts (`quic=true,allowHttp3=true,isLinux=true,isOpenHarmony=true`, direct `quic-loopback=ok(loopback)` and `quic-kestrel=ok(alpn=h3)`; boot34 root cause: runtime-pack `System.Net.Http.dll` build-trimmed without `TrySendUsingHttp3Async` because ILLink mapped OpenHarmony refs to the generic `net12.0` Quic flavor, same in arm64 12.0.0-dev feasibility pack), P0 fork-local ILLink fix `d838dbe27cd` (`eng/illink.targets` `_GetOpenHarmonyProjectWithBestTargetFrameworksForILLink`, `net12.0-linux` -> `net12.0-unix`, portable RID graph untouched) + rebuilt runtime pack (run `51952951541`; nupkg 18,186,814 B sha256 `b781c612...eb0057a`; `System.Net.Http.dll` sha256 `6bfdb4d6...e62a6a0` retains `TrySendUsingHttp3Async`) + workflow r9 workload pin `3c40df260f8` with rerun `51957945095` all-jobs success, boot35 signed `x64hap-webfull.hap` (129,175,998 B sha256 `4e9da987...756283`, fixed pack + 1.0.11 guard shell) passed=23 failed=0 with `https-h3=ok(ok(http/3))`, `quic-loopback=ok(ok(loopback))`, `quic-kestrel=ok(ok(alpn=h3))`, diagnostics ok, run_app exited 0 (loopback only), boot31/boot32 createdump localized (`dumpable=0`, ENOENT, `PROCBLOCK`, root `readproc` proc visibility but stock createdump is pid-less `getppid()`) + durable `test/x64-probes` sources/build script + CI `x64-probe-build` gate (runs `51901483510`/`51903861961`/`51913767488`); public-network TLS/HTTP/3, official x64 MAUI pack and createdump procfs/policy decision still pending; stock VMware V6.1.2.00 validation completed 2026-12-28 using `x64-kaihongos-test-kit-20261226` (JIT/AOT pass, WebFull 23/23 run1/run2 with HTTP/3 ok, MAUI/input/801 pass, stock capture all three succeed, 10m56s stability, no fatal hilog; T4 system-root fixture expected `PartialChain`/TLS reject on stock because private root not in system store; createdump still `open(/proc/<pid>/mem)` ENOENT under hidepid=invisible); manual revised in `ohos-workload` `d0e68c5` / `34c9c9e` and new manual-only prerelease `x64-kaihongos-test-kit-20261228` tarball sha256 `a580c5fe...4302528`; arm64 native host build lacks arm64 NDK asset, host quirks recorded; 2027-01-01 synced 1.0.11 handoff regression **V0–V7 PASS** on stock VMware (§5g); no release claim | CI/container access; KVM-capable x86_64 VM or physical bare-metal KaihongOS target; product demand for x64 release | Run bare-metal/KVM timing validation, createdump dump-policy/artifact check, public-network TLS/HTTP3 and official x64 MAUI pack checks; keep x64 multi-window recorded unsupported on KaihongOS 6.1 x86 and arm64 API 20/23/26 primary; assess arm64 NDK asset or document qemu/x64 cross path | Documented x64 support level (container/KaihongOS feasibility, not release GA) and arm64 host build recipe works or explicitly out-of-scope | Stage 0–1 done 2026-12-25; QEMU TCG JIT/NativeAOT/TZDIR/trust/ASP.NET/TLS/MAUI probes done 2026-12-26; physical/KVM + full x64 validation 2027-01–03; release decision later |
| L9 | Upstream runtime CI/test expansion | runtime-upstream + CI/infra | Upstream community leg only runs `clr.runtime+libs.native` cross-build for `openharmony_arm64`; no PAL/lib/JIT/GC/Helix/diagnostic matrix; self-hosted runner queued/offline; PR-ready draft prepared 2026-12-24 in `2026-12-24-ohos-l9-l2-pr-ready-drafts.md` (add opt-in `openharmony_x64` compile leg + x64 OpenSSL/ICU assets in prereqs image, depends on `#1863`; L2 standalone code PR not justified after upstream comparison) | Runner availability; upstream maintainer agreement; `#1863` container image rebuild for x64 assets | Draft smallest PR-ready test legs (PAL/smoke, x64/arm64 cross-build, ICU/native-libs tests); restore runner scheduling | Accepted upstream CI legs with recorded green runs; downstream gates stay only for fork-only packaging/device contracts | Draft done 2026-12-24; PRs 2027-01–05 pending confirmation |
| L10 | MAUI API board decisions + upstream PR prep | maui-upstream + MAUI API board | Technical review done; mainline baselines current (Core 57 types / 3,689 lines, Controls 42 types / 8,678 lines as of 2026-12-22); XML docs for 7 handlers + accessibility node/enum added; proposal count 4 resolved; decision packet corrected 2026-12-23 (43 handler types: 42 concrete + `OpenHarmonyViewHandler<TVirtualView>`; D2 exact lifecycle/ctor list + harness evidence; D3 entry/capability split; D4 pre-stable trim constraint); proposal reference branch `maui-ohos/proposal/openharmony-api-board-disposition` `bb0b341766` (+ docs `ccd399fdb2`) / paired `ohos-workload/proposal/openharmony-api-board-disposition` `64a441f1f7` implements the recommended D1–D4 assumption: only D2 is a visibility change (10 media lifecycle/ctor members internal; Controls 8,678 -> 8,668 lines, surface 29 -> 19 public members), D1/D3 stay public with alternative impact analysis, D4 gets member classification + pre-stable trim plan; local `verify-slice.sh --tfm` OK; CI interaction `51455612382`, pixel `51455618150`, selftest `51455623751` all success; branch-only, unshipped, not merged, no upstream implementation PR; API review request opened as `dotnet/maui#42384` (2026-12-24, awaiting response) | API board review; baseline regeneration after decisions | Submit corrected decision packet with proposal-branch evidence + D1/D3 alternative impact tables: (1) 48 Core feature APIs public/internal, (2) 43 handler types (42 concrete + `OpenHarmonyViewHandler<TVirtualView>`) + view base all-or-nothing, (3) 322-member `OpenHarmonyView` trim before first stable ship or under preview/breaking policy, (4) media-surface 10-member lifecycle/ctor internalize; align internal product/platform owner before board/maintainers | Board-approved dispositions; final baseline visibility edits + regeneration; `verify-slice.sh --tfm` pass; upstream PR draft (opening requires explicit confirmation) | Decision packet 2027-01–02; board/PR 2027-03–06 (before API freeze) |
| L11 | MAUI documented UI limits follow-up | maui-fork / workload + device-lab | Recorded limits in `docs/openharmony-slice-notes.md`: selector tap-to-select, keyboard accelerator public surface/consumed key, animated images first frame, RTL bidi/horizontal scroll/swipe geometry, media single player/volume/speed/loop, map NavigationMode/TryOpen semantics, flyout icons/FlyoutHeaderBehavior/animation, TableView `Cell.ForceUpdateSize` | Prioritize by product impact; some need upstream MAUI API additions | Triage limits into fixable-in-fork vs upstream-MAUI dependency vs accepted degradation; fix small fork items and update notes | Each limit has status (fixed/test / upstream issue / accepted degradation); no silent gaps | Triage 2027-01–02; fixes/upstream issues 2027-02–06 |
| L12 | Release/service and docs hygiene | workload/release + all repos | r8/1.0.22 published; standard full build `50960686167` success (SDK `ce5187...03e370b6`); 11.0.2 waits official packs 2027-01-12; API 20/23 core physical gate closed 2026-12-31 via accepted AGC cloud physical devices; 12.0 dev is rolling validation, formal 12.0 release deferred to upstream 12 RTM (2027-10+) | GitHub credentials, device access, official upstream packs/RTM | Finish 11.0.2 backport after official packs; revalidate API20/23 on accepted cloud devices and API22/26/containers; keep 12 dev evidence current; prepare final 12.0 release assets/pin flip only after upstream 12.0 RTM | Release checklist/ledger current; no stale unchecked boxes; formal 12.0 release follows upstream RTM | 11.0.2 2027-01/02; 12 dev ongoing; 12 release 2027-10+ |

## 3. Upstream PR / proposal tracker (role owners and target 2-month windows)

Latest read-only status snapshot: `2026-12-22-ohos-upstream-pr-monitor.md` (includes exact CI
counts, review/comment counts, and post-merge sequence). PAL/syscall audit details:
`2026-12-22-ohos-pal-syscall-contract-audit.md`.

| Upstream item | Owner (role) | Current state | Target window | Next action / exit |
| --- | --- | --- | --- | --- |
| `dotnet/arcade#17948` (`NativeAotSupported` removal) | arcade-upstream + fork maintainer | **MERGED** 2026-12-27 (`2b0d61eb66f7`); merged props SHA matches consumer repos; rollout check 11 PASS / 0 FAIL | done | Keep gate-guard checks; frozen branches untouched; records updated in monitor/ledger |
| `dotnet/runtime#139424` (Crossgen2Tasks target OS list) | runtime-upstream | **MERGED** 2026-12-29 (`473acbb20b52`); runtime fork branches synced (`ValidOS` + `#139965`); `arcade#17963`, `sdk#57753`, `runtime#139965` merged | done | Keep history; proceed to L7 cleanup only after in-tree validation |
| `dotnet/sdk#57618` (ReadyToRun target OS list) | sdk-upstream | **CLOSED** 2026-12-29 as superseded by `sdk#57753` (merged `233f82041312`); no port | done | Keep sdk fork branch ports; validate in-tree path before deleting mirrors/overlays |
| `dotnet/dotnet-buildtools-prereqs-docker#1863` (OpenSSL 3.5.10/PIC mirror) | prereqs/infra + fork maintainer | open; `openssl-3.5.10.tar.gz` mirror 404; graph legs red on Alpine `apk-tools-static`/codeflow | Wait 2026-12 – 2027-02; cleanup after image digest | Wait external mirror upload/rebuild/digest; then update runtime CI digest and clean fork 3.6.5 image/assertions |
| New: in-tree R2R/Crossgen2 default/overlay cleanup (runtime/sdk) | runtime-upstream + sdk-upstream | Upstream `#139424`/`#139965`/`sdk#57753`/`arcade#17963` merged and fork branches synced; fixes `88c5e3bb51`/`3cec361c99` resolved both L7 issues; reference run `52863614749` on temporary 11.0.1 branches **success** with `sdk-artifact PASS`, runtime pack 43,823,508 B (vs 31.1 MB PureIL / 39.9 MB overlay baseline), aspnetcore R2R `132/132`; 11.0.2 run `52768555845` still blocked on official 11.0.2 packs; API26/API22/API20-23 cloud/container validation completed 2026-12-31 (cloud API20/23: 181/246→101/246 R2R, startup +1.9%/+1.1% within 5%) | 2027-01 – 2027-04 | Re-dispatch full build after official 11.0.2 packs, revalidate on API20/23 cloud + API22/26/containers, then remove RID graph mirrors/stock-crossgen2 overlay/switch |
| New: `dotnet-aot` SDK layout support for OpenHarmony | sdk-upstream | Not started; `_DotnetAotTargetOSSupported` excludes openharmony | 2027-02 – 2027-04 | Small SDK layout PR (`src/Layout/Directory.Build.props`) + publish validation; optional/non-blocking |
| New: PAL/syscall generic fixes + tests | runtime-upstream | Audit complete 2026-12-22; no new generic bug; `<pthread.h>` header-include candidate withdrawn 2026-12-23 (current main already includes via headers/#134058); remaining candidates are tests/CI | PRs 2027-02 – 2027-05 | Open smallest single-topic test/CI PRs with evidence; keep platform-only fallback in fork; do not submit redundant header changes |
| New: upstream CI/test legs (PAL/smoke/x64/arm64/native-libs) | runtime-upstream + ci/infra | Only `clr.runtime+libs.native` community leg today | Proposal 2027-01 – 2027-02; PRs 2027-02 – 2027-05 | Draft PR-ready checks using available arm64/x64 runners; record green runs |
| New: generic X.509 hook / `PalTls_*` internal seam (optional) | runtime-upstream | `PalTls_*` partial; X.509 opt-in policy fork-only | Discuss 2027-03 – 2027-05 only if maintainers want | Generic hook only; do not upstream OpenHarmony X.509 trust policy or static OpenSSL packaging; otherwise keep fork-only |
| New: generic EventPipe/crash-report fallback (optional, if diagnostics decision asks) | runtime-upstream + diagnostics | On-device ptrace/dump unsupported by sandbox; external glibc runner exists | 2027-03 – 2027-06, only if L3 shows a generic need | Prototype on API26 device; upstream only generic capability; platform dump remains external |
| MAUI API review + platform slice upstream PR | maui-upstream + MAUI API board | Decision packet pending; XML docs done; baseline current | Packet 2027-01 – 2027-02; PR draft 2027-03 – 2027-06 | Submit packet; after board disposition apply visibility changes, regenerate baselines, `verify-slice.sh --tfm`; upstream PR only with explicit confirmation |
| OpenHarmony community RFC `community#1831` (.NET on OpenHarmony support/maintenance) | platform/community + all four repos | **OPEN** 2026-12-29; `rfcs/20261229-dotnet-openharmony-support.md` submitted; DCO/静态检查/格式化检查 passed (gate `6b34e63c64650f998bf0de9e`, codeCheck 0 issues, format_check success, 2026-12-30 19:23 +08:00); companion Issue `#369` linked; `waiting_on_author` removed; commits `4d3da9f`/`9361e70` cleared 29+1 WordsTool findings and Markdown formatting; assignees `dong_jinguang`/`im-off-this-week`; review packet `2026-12-29-ohos-rfc-1831-review-packet.md` prepared; sponsor/SIG review pending | 2027-01 – 2027-02 | Send `[RFC]` mail to `dev@openharmony.io` / CPF PMC, recruit sponsor and request SIG technical review meeting; address review comments; no code PR at this stage |
| `dotnet/runtime#132866` status/triage + multi-cert SIGSEGV report | runtime-upstream + platform/community | Status updated 2026-12-30 (`#issuecomment-8222198175`) with four merged PRs and downstream sync; issue still open/untriaged; crash report not filed | 2027-01 – 2027-02 (requires user confirmation) | Watch triage; file communication_netstack crash report; no code change |
| Raw TLS NDK `OH_TlsClient_*` proposal | platform/community | Proposal doc only; no upstream PR/NDK | 2027-01 – 2027-03 (proposal; implementation external) | Submit platform proposal through OpenHarmony/communication_netstack after confirmation; runtime integration only after NDK lands |
| W^X/JIT ACL decision packet | platform + runtime-fork | No official ACL/API; AOT-only release policy | Packet 2027-01 – 2027-03 | Confirm with OpenHarmony/Huawei; if no ACL, freeze AOT-only and document; no upstream PR before platform contract |

**Not upstream PR candidates before 12.0:** static OpenSSL 3.5.10/PIC packaging and direct-archive
reuse hook (`#139497` closed downstream-only), HAP/ArkTS shell/signing/workload/ICU/CA/tzdata
assets, native X.509 trust policy/API26 sorted-chain policy, Microsoft official packs
(`dotnet/runtime#137243` not planned), arm32/API21-25 device support. Keep these in the
fork/platform layer unless upstream policy changes explicitly.

## 4. Current parallelizable work (can start now / independently)

| Parallel stream | Can do now without waiting | Inputs / dependency | Deliverable |
| --- | --- | --- | --- |
| A. Upstream PR follow-up | Weekly read-only status check; prepare post-merge cleanup patches/scripts for `#17948`, `#139424`, `#57618`; draft review/triage notes | User confirmation before any upstream comment/PR action | Status log; post-merge sync/cleanup checklist ready to run on merge |
| B. 11.0.2 servicing | Run watcher/preflight checks; prepare candidate branch plan and validation script dry-runs; keep frozen branches untouched | Official 11.0.2 packs expected 2027-01-12 | Ready-to-run 11.0.2 backport/validation plan; actual backport after packs |
| C. OpenSSL CVE rehearsal | Dry-run/rN rehearsal on a disposable test branch with `upload_release=false`, record timings and runbook checkoff | No frozen branch change; follow static 3.5.10/PIC policy | CVE dry-run evidence and runbook gaps; update sdk ledger |
| D. PAL/syscall audit (L2) | Build audit matrix and split candidate generic fixes/tests now | Runtime source + existing audit docs | Audit table; list of upstream-ready single-topic fix PRs |
| E. Diagnostics revalidation (L3) | Reconcile aspnetcore createdump claim with current sandbox limitation docs; draft support matrix and EventPipe/crash fallback options | API26 device when needed; docs now | Diagnostics support matrix/decision note; clear supported/unsupported boundary |
| F. x64/CI (L8/L9) | Run x64 container CLI/ICU/TZDIR validation and draft upstream CI leg proposal; check self-hosted runner/queued runs | Existing amd64 API26 container; runner recovery | x64 container evidence; upstream CI proposal; runner status/queue cleanup |
| G. MAUI API board (L10/L11) | Finalize API decision packet; triage documented UI limits; add `PlatformImage host tests` required branch protection if desired | API board reviewer; product priority decisions | Packet ready to submit; limit triage table; PR draft after board disposition |
| H. Device gate prep (API20/23) | Core physical API20/23 gate completed via accepted AGC Cloud Debugging on 2026-12-31 (HostApp AOT smoke+bench, ICU/TZDIR/trust/TLS, L7 R2R); extended local hdc UI/a11y/clipboard/permission/soak matrix optional | Cloud evidence/runbook ready; official 11.0.2 packs for revalidation; local API20/23 devices optional for extended lab only | Core gate closed 2026-12-31; revalidate via cloud after official 11.0.2 packs |
| I. Rolling 12.0 dev validation | Run clean-machine/device/container regression on current r8/1.0.22 + new SDK (`ce5187...03e370b6`) and record evidence; no product pin flip | Existing workflow/tooling and API26/API22 devices/containers | Current dev baseline evidence; keep 12.0 branch green while upstream work proceeds |
| J. Long-term decisions (L1/L4/L5/L6) | Send decision packets/asks for W^X/JIT, GSSAPI/Kerberos need, raw TLS NDK proposal, OH Crypto spike charter | Platform/product stakeholders; explicit confirmation for external communication | Decision outcomes documented; no implementation before go/no-go |

## 5. Phased timeline

### Phase 0 — 2026-12 to 2027-01: close current line and prepare the upstream window

- Complete/record 11.0.2 backport after official packs (expected 2027-01-12); finish CVE
  rehearsal and docs/ledger updates; keep 12.0 dev validation green (r8/full build evidence
  recorded; do **not** cut official 12.0 or flip product pins).
- `#139424`/`#139965`/`sdk#57753`/`arcade#17963` merged 2026-12-29/30 and runtime/sdk
  fork branches are synced; `#139424`/`sdk#57618` tracking is closed; `#17948` merged and
  `#1863` remains blocked on the mirror/digest.
- Start L2 audit, L3 revalidation, MAUI API packet, decision packets. The core API 20/23 physical-device gate was closed 2026-12-31 via accepted AGC Cloud Debugging; local API 20/23 devices are optional for extended lab suites only.

### Phase 1 — 2027-02 to 2027-04: main upstreamization window

- Validate **L7** in-tree R2R/Crossgen2 defaulting on API 26 / API 22 / API 20/23 cloud devices /
  containers (2026-12-31 API20/23 cloud baseline vs in-tree startup +1.9%/+1.1%); revalidate on
  the formal official-11.0.2 build, then remove the fork RID graph mirrors and `stock-crossgen2`
  overlay/switch.
- Submit `dotnet-aot` layout PR, PAL/syscall generic fixes/tests, upstream CI/test leg proposals.
- Submit MAUI API packet/board decisions; start PR prep after dispositions.
- Keep 12.0 dev rolling sync with upstream main; run API26/22/container regression; evaluate
  x64 container validation and arm64 host toolchain path.
- Begin 11.0.2 servicing if packs are out; complete backport validation before end of quarter.

### Phase 2 — 2027-05 to 2027-07: upstream freeze runway

- Finish remaining accepted upstream items (L2 fixes, L9 CI, L10 MAUI PR draft/logic, optional
  generic X.509/EventPipe work only if accepted); stop adding high-risk platform features.
- Sync upstream 12.0 main into fork; converge fork-only patch list; update ledgers.
- Prepare final 12.0 validation matrix and 12.0 RC community validation; revalidate API20/23 via
  the accepted cloud physical-device path (core gate already closed 2026-12-31); finalize
  decision records for non-upstreamed items.

### Phase 3 — 2027-08 to 2027-09: upstream 12 RC/freeze

- Only approved small fixes; no new feature start. Follow upstream release branch/RC.
- Run final clean-machine NativeAOT, X.509/TLS, ICU/tzdata, trust, MAUI/HostApp, x64/containers
  and physical device matrices; record SHAs/signatures and remaining risks.

### Phase 4 — 2027-10 onward: upstream 12 RTM/GA and fork 12.0 community release

- After upstream 12.0 RTM/GA: sync fork release base, publish official fork community 12.0
  assets (`v<version>-openharmony` naming; no `-ohos` tags), flip `versions.env` product pins,
  run `audit-release-assets.sh`, release notes, and final device/artifact validation.
- Then move to 12.0 servicing/13 dev planning; carry forward only unblocked upstream items.

## 5b. 2026-12-23 local preparation artifacts

- `2026-12-23-ohos-pal-header-include-pr-draft.md` — candidate **withdrawn** (no upstream PR
  opened; local branch deleted). Current upstream `main` already gets `<pthread.h>` via
  `minipal/thread.h` (pal_signal), `pal_err.h` (pal_err), and merged `#134058` (pal_hmac);
  fork redundant includes removed in `11ecd9874c2`.
- `2026-12-23-ohos-diagnostics-revalidation.md` — createdump/EventPipe attach support
  matrix, reconciliation of the 2026-12-08 createdump record vs current sandbox notes,
  and API 26 revalidation procedure; local HAD-W32 API26 probe reachable, but archived
  hello-web HAP was blocked by the existing `demo.example.com` install (version downgrade),
  so app-level revalidation remains pending.
- `2026-12-23-ohos-x64-and-upstream-ci-proposal.md` — x64 DockerHarmony userland
  validation plan and smallest upstream native-libs/PAL compile + optional smoke CI legs.
- `2026-12-31-ohos-api20-api23-device-results.md` — AGC cloud physical API20/23 core gate results, signed HAP SHA-256 and evidence archive
- `2026-12-23-ohos-api20-api23-device-validation-plan.md` — API20/API23 procurement and
  acceptance runbook (hardware still required; API21/24/25 remain configuration-only).
- Fork-side local progress: sdk candidate `prep/11.0.102` carries the CVE-rehearsal fixes,
  dispatch-default fix, and RID-graph injection test coverage; workload candidate
  `prep/11.0.102` (`712c28f`, from frozen `prep/11.0.2`) updates the 11.0.2 checklist and
  records offline selftests 7/7 + 25/25; MAUI decision packet corrected; runners restored;
  upstream monitor recheck appended to `2026-12-22-ohos-upstream-pr-monitor.md`.

## 5c. 2026-12-23 CI validation evidence

- `springmin/aspnetcore-ohos` device workflow run `51343797080` **success** on API 26 HAD-W32
  (`mode=jit`, `dump=true`, bundle `demo.example.com`): Kestrel/HTTP3/MVC/Razor/Blazor/SignalR
  and `createdump` passed (`2049306624`-byte dump, `DUMP` header, exit=0); this is the scoped
  JIT app-internal createdump evidence recorded in the diagnostics/reassessment docs and
  aspnetcore docs.
- `springmin/ohos-workload` `ohos-dockerharmony-matrix.yml` run `51344032217` **success** with
  the new x64 DockerHarmony environment job plus the arm64 API 20/23/26 matrix (see
  `2026-12-23-ohos-x64-and-upstream-ci-proposal.md`); `host-export-contract` run
  `51343825625` **success**.
- `springmin/ohos-workload` `interaction-regression.yml` run `51347283098` and
  `pixel-regression.yml` run `51347294961` both **success** on `maui-ohos`
  `feature/openharmony` @ `421cb81763` after the memory-safety slice-vehicle fix (`1840c899fb`),
  headless pixel settings (`155feb7`), and the explicit image desired-size fix
  (`421cb81763`, which made `WidthRequest`/`HeightRequest` override the image constraints).
- `springmin/runtime-ohos` `maui-core-build.yml` run `51347537039` **success** on the same
  MAUI commit: whole-repo `Microsoft.Maui.Core` + `Microsoft.Maui.Controls` build for
  `net11.0-openharmony20.0` using the net11 workload bundle 1.0.15 and the
  `_MauiDotNetVersionMajor=11` override (public .NET 11 SDK; `.NET 12` SDK is not public yet).
- `springmin/ohos-workload` `ohos-workload-selftest.yml` run `51348207536` **success** on
  `feature/openharmony-12` @ `8fe098f` after fixing the host-environment tzdata fixture to use
  the harness temp dir instead of the sandbox temp path that the policy test sets; push run
  `51351927320` **success** on `eb39544` after extending the selftest path filter to
  `src/OpenHarmonyHost/**`, `src/selfsign/**`, `src/Microsoft.OpenHarmony.Hosting/**`,
  `packs/**`, `manifests/**` and `docs/openharmony-hap-packaging.md`.
- `springmin/ohos-workload` `ohos-dockerharmony-matrix.yml` push run `51351927334` **success** on
  `eb39544` with r8 defaults: both the arm64 API 20/23/26 matrix and x64 environment job passed,
  and the new managed x64 leg reported `X64_MANAGED_PENDING runtime_pack=absent` until an
  `openharmony-x64` runtime pack/CLI exists (see `2026-12-23-ohos-x64-and-upstream-ci-proposal.md`).
- `springmin/maui-ohos` `8672b74600` added image-handler desired-size unit tests (explicit
  `WidthRequest`/`HeightRequest` growth, intrinsic aspect scaling, unknown-header fallback and
  min/max clamps); the OpenHarmony unit test host built and the added facts passed locally.
- `springmin/aspnetcore-ohos` `ohos-aspnetcore-device.yml` run `51351989683` ran host CLI
  diagnostics probes (`probe_diagnostics=true`) and recorded crash-time minidump `Permission
  denied (/proc/<pid>/mem)` and external attach/EventPipe `ServerNotAvailableException` with
  both custom and default TMPDIR. Follow-up run `51355806403` (`mode=aot`, `diag_status=true`)
  was **success**: the fresh AOT HAP payload contains `libs/arm64-v8a/libhello-web.so` (plus
  host/`libmsquic`/`libc++_shared` and payload metadata) and no
  `createdump`/`libcoreclr`/`libmscordaccore`; the `--diag-status` HAP was built invariant
  (`-p:InvariantGlobalization=true`, `1826c55`) to isolate from the 11.0.1 runner workload's
  ICU setup, health/HTTP3/WebSocket checks passed, `DiagClient` reported `createdump missing`,
  and the job ended `AOT negative control: createdump unavailable without crash` /
  `hello-web aot device round PASS` (workflow inputs added in `fe03616427`).
- `springmin/ohos-workload` interaction/pixel re-runs with the updated `maui-ohos` test commit
  `8672b74600`: runs `51353117825` / `51353125196` **success**; selftest push run `51355792209`
  **success** on `ohos-workload` `1826c55`.

## 5d. 2026-12-25 x64 Stage 1 container validation

- `springmin/runtime-ohos` `.github/workflows/ohos-x64-feasibility.yml` run `51731667021` **success**
  on `feasibility/openharmony-x64-20261224` @ `483ef628a64`:
  - `build-x64`: OpenHarmony 6.1 Public SDK, x64 OpenSSL 3.5.10 LTS static PIC, x64 ICU 75.1
    static assets, sysroot staging, `clr+libs+packs` x64 runtime build, minimal SDK
    (`dotnet` muxer + `libhostfxr.so`) packaging and pack upload all passed.
  - `build-x64-icu74-shared`: built x64 OpenHarmony-style ICU 74.2 shared libraries with patched
    SONAME/NEEDED (`libhmicuuc.z.so`, `libhmicui18n.z.so`, `libicudata.so.74`,
    `libc++_shared.so`); hashes recorded in
    `2026-12-24-ohos-x64-stage1-local-progress.md`.
  - `x64 DockerHarmony managed probe`: loader direct/preload `LoadICU=1 ICUVersion=74.2.0.0
    u_strlen=2 ucol_clone=1`, `GLOBPROBE ... invariant=False cultures=860 svCmp=1 ...`,
    `TZPROBE ... tzid=Europe/Berlin tzoffset=02:00:00 tzdst=True`, `TRUST-CASE app passed` /
    `both passed`, `X64_MANAGED_PROBE PASS` on `ghcr.io/hqzing/dockerharmony:main` amd64
    digest `sha256:2099678263889c38c7d99f000017f2ababe641857ee5d7552a960a71ad97837e`.
- Scope: DockerHarmony amd64 container userland only, using the feasibility-only synthesized
  `Microsoft.OpenHarmony.Runtime.26.0.openharmony-x64` managed pack and locally built
  OpenHarmony-style ICU 74.2 shared libraries. No HAP/ArkUI/Ability/kernel/seccomp validation,
  no real x64 SDK/workload pack yet, no release GA claim.
- Synced x64 build fixes to `feature/openharmony` (`3e6aa8b959c`: generalized OpenSSL/ICU static
  helpers, `LibrariesOpenHarmonySfxTfm` meta-project overrides, x64 createdump `PAGE_SIZE`
  fallback) and fast-forwarded `ohos-workload` `feature/openharmony-12` to `bc4fa6d` (probe
  `--icu-dir` + diagnostics); feasibility workflow checks out `feature/openharmony-12`.
- Remaining: real `Microsoft.OpenHarmony.Runtime.*.openharmony-x64` / x64 SDK pack; KaihongOS
  6.1 x86 API 23 VM/physical validation (Stage 0/2); arm64 API 20/23/26 remains primary gate.

## 5e. 2026-12-26 x64 HTTP/3 ILLink fix, rebuilt pack and boot35 validation

- P0 root cause/fix: `d838dbe27cd` (`eng/illink.targets`) adds
  `_GetOpenHarmonyProjectWithBestTargetFrameworksForILLink` for `TargetsOpenHarmony=true`,
  resolving OpenHarmony ILLink implementation references with the `-linux` candidate
  (`net12.0-linux` -> `net12.0-unix`) instead of the generic `net12.0` `System.Net.Quic`
  flavor; `PortableRuntimeIdentifierGraph.json` (`openharmony` `#import: ["any"]`) was not
  changed. `ohos-x64-feasibility.yml` run `51952951541` built the fixed x64 runtime pack
  (`Microsoft.NETCore.App.Runtime.openharmony-x64.12.0.0-dev.nupkg`, 18,186,814 B, sha256
  `b781c612a2449f35ce0d478c0ae3ef44e38ed0fa2c6b86e880030ff47eb0057a`) with
  `System.Net.Http.dll` sha256
  `6bfdb4d6139a08c732481c4f7cc9e7db014a3aaba8796b2935c775200e62a6a0` retaining
  `TrySendUsingHttp3Async` (IL dump verified). The run's managed probe failed only because
  the workflow pin still downloaded r8 workload 1.0.22 without x86_64 ICU assets; pinned to
  r9/1.0.23 in `3c40df260f8`, and rerun `51957945095` succeeded all three jobs including
  `x64 DockerHarmony managed probe`.
- Boot35 (QEMU TCG, same test-image accommodations): clean-installed signed
  `x64hap-webfull.hap` (129,175,998 B, sha256
  `4e9da98757a923fd214fc38926570dd6e73af0fe935436c1c26fbf69de756283`, fixed pack + 1.0.11
  guard shell) with `bm install rc=0`, `aa start rc=0`; result
  `X64_HAP_WEB_FULL_RESULT ok passed=23 failed=0` with
  `https-h3=ok(ok(http/3))`, `quic-loopback=ok(ok(loopback))`,
  `quic-kestrel=ok(ok(alpn=h3))`,
  `diagnostics=ok(ok(quic=true,allowHttp3=true,isLinux=true,isOpenHarmony=true))` and
  `run_app exited: 0`. Console log (189,771 B, sha256
  `07969f46311eb039f7299ad25e3381a5649045bef6620ed8b1a3563682766007`) shows
  `InjectNewHttp3ConnectionAsync` and `HTTP/3 GET https://127.0.0.1:5443/health - 200`
  (loopback only).
- Final signed JIT probe HAPs with the fixed runtime pack: `x64hap-console-jit.hap`
  99,365,658 B sha256 `83cb6359...1141de527`; `x64hap-tlsdiag.hap` 99,779,701 B sha256
  `7ee15032...902d9cd5`; `x64hap-webfull.hap` 129,175,998 B sha256
  `4e9da987...756283`; `x64hap-maui.hap` 107,773,197 B sha256
  `e9a6acb3...2d93b60`; all embed `System.Net.Http.dll` sha256
  `6bfdb4d6...e62a6a0` and shell abc sha256 `32e40841...80979`; `hap-sign-tool verify-app`
  success. Existing validated `x64hap-console-aot.hap` (51,125,655 B, sha256
  `15ffcf4f...25ee7e5`) is reused for NativeAOT.
- Physical/VMware test handoff (P2): `ohos-workload` commit `6b4cfbba122`
  (`feature/openharmony-12`, mirrored `970d5a5` on `feat/x64-icu-bundle`) adds
  `docs/openharmony-x64-kaihongos-vmware-physical-test-plan.md` and
  `test/x64-probes/kit/`; prerelease `x64-kaihongos-test-kit-20261226` publishes
  `x64-kaihongos-test-kit.tar.gz` (216,242,983 B, sha256
  `340282f5ad67a2998d9e1c1b939acfba013dea5742ad237af2da68833185966f`) and `.sha256`.
  Physical x86_64/VMware stock-image validation remains the release gate; no x64
  release/GA claim and arm64 API 20/23/26 remains primary.

## 5f. 2026-12-28 stock KaihongOS 6.1.2.00 VMware validation and revised kit

- Official stock `KaihongOS 6.1.2.00` / `OpenHarmony-6.1.0.35` / API 23 / `x86_64_system` VM
  (VMware Workstation Pro 17.6.4 on Windows 11, UEFI, 8 vCPU, 16 GB RAM, 3D acceleration,
  1280x800@1.00) was tested with `x64-kaihongos-test-kit-20261226` (no test-image timing
  patches, test root CA or test-service permissions):
  - T0/T1: kit SHA256 OK; all HAP install/uninstall/start `rc=0`.
  - T2 JIT `X64_HAP_RESULT ok cultures=860`, `BaseDirectory=.../libs/x86_64`, ICU 74.2,
    exit 0; T3 AOT `X64_HAP_AOT_RESULT ok dynamicCode=False`, `aot=1`, `aot entry rc=0`,
    exit 0.
  - T4: custom chain/TLS 1.3 pass; self/expired/wrong_host reject; **system fixture
    `chain system ok=False status=[PartialChain]`, `tls system ok=False AuthenticationException`
    is the expected stock-image negative** because `system-root.pem` is a probe-local
    private root absent from the HAP `trust-ca.pem` and stock
    `/system/etc/security/certificates` (QEMU test image had injected it); CRL
    `REVOCATION ok=True`, TZDIR `zones=419`, Berlin offsets, procfs diagnostics recorded.
  - T4.5: `createdump` still `exit=255 exists=False ... open(/proc/25335/mem) FAILED
    No such file or directory (2)` with `hidepid=invisible`/`dumpable=0`; stock confirms
    the same platform boundary as QEMU.
  - T5: WebFull run1/run2 `passed=23 failed=0`, `dp-persist=ok(new)` then `ok(reused)`,
    `https-h3=ok(http/3)`, `quic-loopback=ok(loopback)`, `quic-kestrel=ok(alpn=h3)`,
    diagnostics four true, `run_app exited: 0`; console shutdown ObjectDisposedException
    noise is non-fatal.
  - T6/T7/T8: MAUI `state=drawn draws=2`, `nodes=9`, `display=1280x800@1.00`,
    `pixels:ok`; tap/swipe/button/entry final `x64probe` (IME `向4` retry recorded);
    subwindow `code=801` then Suspended/Resumed, no crash.
  - T9: stock image succeeds for all three tools: `uitest dumpLayout` (23 nodes, 14,453 B),
    `uitest screenCap` (1280x800 RGBA PNG, 103,342 B) and `snapshot_display` (1280x800
    JPEG, 45,571 B), with palette including `#FF6B35`/`#FF4500`/`#483D8B`; QEMU
    `snapshot_display`/accessibility permission limits were test-image-specific.
  - T10: MAUI PID 25709 alive 06:14:09–06:25:05 (~10m56s), `draws=32919`; hilog 6352
    lines with zero THREAD_BLOCK/AppFreeze/LIFECYCLE_TIMEOUT/fatal markers.
- Artifacts: full archive `x64-kit-results-20261228-062505.tar.gz` sha256
  `6e966df9a26c0d41ebb044c4440706aacc99f8a68a9a3eb1ce9e7424a5b3b243`; clean archive
  `x64-kit-results-612-clean-20261228.tar.gz` sha256
  `1cfa3437b97f76625e384e987efe4cb8b6d9ccf4e5d78f9e3a3e345cf0794865`.
- Manual/kit correction: `ohos-workload` `d0e68c5` (`feature/openharmony-12`, mirrored
  `34c9c9e` on `feat/x64-icu-bundle`) corrects T4 stock/injected expectations and
  publishes manual-only prerelease `x64-kaihongos-test-kit-20261228`
  (`x64-kaihongos-test-kit.tar.gz` 216,243,898 B, sha256
  `a580c5fe02aa97c8de0fe5670879646cb4dda62d8ebcb229464b1cd443025f28`; HAP binaries
  identical to 20261226). Revised manual still requires a separately declared injected test
  image for any positive system-trust chain test; do not modify stock system cert store.
- ILLink promotion/arm64 regression (2026-12-28): cherry-picked `d838dbe27cd` to
  `feature/openharmony` as `04b86bc62b3`; `ohos-nativeaot-gate-probe.yml` run
  `52188447643` (variant `allpacks`, subset `clr+libs+packs`, `run_consumer_e2e=false`)
  succeeded and uploaded `ohos-nativeaot-runtime-feed-allpacks`. The arm64 runtime pack
  `Microsoft.NETCore.App.Runtime.openharmony-arm64.12.0.0-dev.nupkg` (18,118,176 B, sha256
  `964e91c82a1b17247fac6a6c13818d9015711f3ab1801101c353c3e111ba333d`) contains
  `System.Net.Http.dll` (579,584 B, sha256
  `d2429330fb2ad683e05eda0a726bd1342b2a17c257a79163e9416d8c8c70cdf2`) with
  `TrySendUsingHttp3Async` present (IL verified; prior arm64 feasibility DLL
  `a64a9c72...85623b6` had it trimmed). An initial run `52185340029` built/validated
  packages but its optional consumer E2E failed on missing
  `Microsoft.AspNetCore.App.Runtime.openharmony-arm64` in the local feed (NU1101),
  unrelated to the fix. Arm64 device execution remains under existing arm64 release gates.
- Revised-kit rerun (2026-12-28): `x64-kaihongos-test-kit-20261228` (manual-only
  update; `TEST-PLAN.md` sha256 `8f805ebe...9aea2`; HAP/scripts identical, guest
  `verify-x64-kit.sh` all OK) rerun on the same stock V6.1.2.00 VMware VM passed
  T0–T11 under the revised stock baseline; report conclusion **通过**. T4 system remains
  `PartialChain`/`AuthenticationException` expected negative; WebFull run1/run2 both
  `passed=23 failed=0` with HTTP/3 and `new`→`reused`; MAUI input clean
  `entry-text:x64probe` (report's `last_extra=x64probe` wording should read subwindow
  `code=801` as the final event), capture all three succeed, PID 2678 alive ~10m44s
  (`draws=11606`, hilog 5950 lines, zero fatal markers). Artifact sha256: clean
  `c30c98a9...18e71`; full `eac13bef...298841`.
- Arm64 12.0 device regression (2026-12-28): temporary arm64 WebFull probe HAP (signed
  `demo.example.com` 122,604,739 B sha256
  `5af31bf0a66aa6b6068839f0691c19bca2aaaad8cd8f8acd68908d1b1e2e298c`, fixed runtime-pack
  `System.Net.Http.dll` sha256 `d2429330...`, arm64 libmsquic `d0eca6f0...`, Sdk 1.0.10 demo
  shell 650,348 B sha256 `d5d4dc98...`) was clean-installed on HAD-W32/HAD-W24
  (`HarmonyOS 7.0.0.136`, `OpenHarmony-7.0.0.130`, API 26, aarch64, 2in1) and returned
  `X64_HAP_WEB_FULL_RESULT ok passed=23 failed=0` for run1
  (`dp-persist=ok(ok(new))`, result sha256 `34d415dd...`) and after force-stop run2
  (`dp-persist=ok(ok(reused))`, result sha256 `e2cf52b5...`), including
  `https-h3=ok(ok(http/3))`, `quic-loopback=ok(loopback)`, `quic-kestrel=ok(alpn=h3)` and
  diagnostics four true; test app uninstalled afterwards.
- Runtime-pack CI guards (2026-12-28): commit `eedbd978aca` on feasibility / `6de59b5d3b8` on
  `feature/openharmony` adds `scripts/check-openharmony-http3-il.cs` +
  `scripts/check-openharmony-http3-pack.sh`; wired after x64 build in
  `ohos-x64-feasibility.yml` and after package validation in `ohos-nativeaot-gate-probe.yml`.
  Local positive/negative checks verified fixed packs (`6bfdb4d6...` x64, `d2429330...`
  arm64) pass and trimmed old packs (`ccaabffb...` x64, `a64a9c72...` arm64) fail. CI runs
  `52261863951` (x64 feasibility; guard step success) and `52261869584` (arm64 allpacks;
  guard step success) are both green.
- Separate public-network capability track (2026-12-28): `ohos-workload/test/public-net-probe`
  (read-only allowlist: `api.github.com` DNS/system-trust TLS/HTTP2 + diagnostic online
  revocation, `cloudflare-quic.com` DNS/TLS/HTTP3 via bundled `libmsquic.so`; `UseProxy=false`,
  no credentials, no system trust store changes, separate from the stock offline baseline).
  On the HAD-W32/HAD-W24 API 26 arm64 device with the fixed runtime pack (`System.Net.Http.dll`
  sha256 `d2429330...`) and arm64 `libmsquic.so` (`d0eca6f0...`), the signed HAP ran
  `PUBLICNET_RESULT ok passed=5 failed=0`: both hosts `Tls13`, `http2-api-github=ok(http/2
  status=200)`, `http3-cloudflare-quic=ok(http/3 status=200)`; diagnostic
  `revocation-api-github ok=True status=[]` (not a controlled CRL/OCSP test). HAP/result hashes
  and scope are in `2026-12-28-ohos-public-network-capability.md`; x64 public-net HAP was built
  locally (fixed x64 runtime pack `6bfdb4d6...`, x86_64 `libmsquic.so` `ff9d6417...`) and
  local QEMU TCG boot38 (disposable stage-2 test image) returned positive-only 5/5;
  after explicit user approval of badssl.com negative endpoints, the first arm64 9-check
  run got 8/9 (transient wrong.host reset; retry added), then after device unlock the
  clean arm64 9-check run passed `PUBLICNET_RESULT ok passed=9 failed=0` (HAP hashes
  unsigned `85777ddc...12b36d` / signed `717ea35e...15c2ee2`; hilog sha256
  `e37041e5...f7f52`) and local QEMU TCG boot40 with the rebuilt x64 HAP also returned
  `PUBLICNET_RESULT ok passed=9 failed=0` (TLS 1.3 both hosts, HTTP/2 200, HTTP/3 200,
  all four badssl endpoints rejected via AuthenticationException, diagnostic revocation
  `ok=True status=[]`; result file sha256 `5465875d...6ca159b`). Stock VMware x64
  public-network validation completed on 2026-12-29: stock KaihongOS 6.1.2.00 x86_64/API 23,
  `PUBLICNET_RESULT ok passed=9 failed=0` with the signed x64 HAP
  `de90ae9b307410c28cc8e813d2c82d95acf5237184ecebc3ac2362dc5f119ffc` (tarball sha256
  `aef5480a0cd5fd6c5c6674ccc12c7ed7e0a0b5187445e21ef2e07842b849d97c`); first-run
  `tls-expired-badssl` was a transport rejection. Strict rerun on 2026-12-29 obtained
  `tls-expired-badssl ok(rejected:Authentication failed, see inner exception.)` with
  `PUBLICNET_RESULT ok passed=9 failed=0` (tarball sha256
  `e7d44fe75cdd3afe6b1eb6e0e1f160ce9ae56e623e24ea1b682b17fd282f2fa5`); rerun
  self-signed/untrusted-root were transport rejections, so across two runs each badssl endpoint
  has at least one strict `AuthenticationException`, no single run all four strict, both runs
  contract PASS. Runbook:
  `ohos-workload/docs/openharmony-x64-vmware-public-network-9check.md` §8 and
  `ohos-workload/docs/openharmony-x64-vmware-public-network-expired-badssl-rerun.md` §6;
  evidence: `ohos-workload/dist/public-net-evidence-20261229-stock-vmware/` and
  `ohos-workload/dist/expired-badssl-rerun-evidence-20261229/`.
- Public-network track follow-through (2026-12-28): CI for `cd31992`/`2973cdd` is green
  (`ohos-workload-selftest` runs `52299428195`/`52299436152`; prior pushes also green); public
  evidence archived under `ohos-workload/dist/public-net-evidence-20261228/` and disposable
  QEMU disk copies removed. Trust-probe CRL commit `b2c7f75` / mirror `90fc9d0` CI also green:
  `ohos-workload-selftest` runs `52301055207`/`52301064983` and `ohos-dockerharmony-matrix`
  run `52301055214` (API 20/23/26 container trust chain `app`/`both` still pass). Controlled online-CRL fixture extended to API 26 arm64
  `test/trust-probe` (`app`/`both`): `revoc_good` chain/TLS pass, `revoc_revoked`
  chain/TLS fail with `[Revoked]`, `crl_requests good=1 revoked=1`; extended controlled
  fixtures now cover missing CRL 404 (reject `[RevocationStatusUnknown,OfflineRevocation]`),
  stalled CRL endpoint (5 s timeout, `timeout_accepts=1`), OCSP AIA request attempt
  (`ocsp_requests=1`; unavailable responder rejects), and positive OCSP fixture (2026-12-29,
  both `app`/`both`: `chain revoc_ocsp_good ok=True status=[]`, `case revoc_ocsp_good
  ok=True`, `ocsp_good_requests=1`). After explicit user approval of specific third-party
  test sites, allowlisted
  `expired/self-signed/wrong.host/untrusted-root.badssl.com` negative checks were added
  (33/33 selftest; x64 boot40 passed 9/9; arm64 clean 9/9 passed).
- 11.0.2 pre-pack recheck (2026-12-28): `dotnet/runtime` `v11.0.2`, `dotnet/sdk`
  `v11.0.102` and `dotnet/aspnetcore` `v11.0.2` tags remain absent; expected window still
  2027-01-12. Candidates `sdk-ohos:prep/11.0.102` (`05ac6f76fc`) and
  `ohos-workload:prep/11.0.102` (`712c28f`) remain prepared; frozen release branches/workload
  `prep/11.0.2` untouched; environment validation remains on host/device only for existing
  evidence; core physical API 20/23 gate passed via accepted AGC Cloud Debugging on 2026-12-31,
  while official 11.0.2 revalidation and optional stock x64 VMware public-network checks remain
  follow-ups.
- Local x64 MAUI workload pack (2026-12-28, user-approved local investment): added
  `ohos-workload/scripts/make-maui-x64-workload-pack.py` and
  `build-maui-x64-workload-smoke.sh`; assembled local, unpublished `maui-openharmony`
  12.0.0-dev workload bundle from `maui-ohos` net12.0-openharmony23.0 artifacts +
  `.buildtasks` + workload SDK/manifest sources (10 nupkgs under
  `dist/maui-openharmony-x64-workload/feed/`). Installed into `sdk12-x64-test2`; `dotnet
  workload list` shows `maui-openharmony 12.0.0-dev/12.0.100`; `UseMaui=true` probe publish
  succeeded without `X64_MAUI_LIBS`/direct `<Reference>` (unsigned HAP 106,515,318 B sha256
  `65ec8cee...733a27`, fixed runtime DLL `6bfdb4d6...`, 1.0.11 shell `32e40841...`,
  signed HAP 108,626,097 B sha256 `943189bb...2fafff`). Local QEMU TCG boot41
  (disposable test image) ran the workload-built signed HAP to
  `X64_HAP_MAUI_RESULT state=drawn draws=1 events=surface:state=Created,frame:first,run:starting-host,window-built,window-created,app-started,window-activated,drawn:rect=420x140`
  with status `application handler attached`, `window created (Window)`,
  `canvas 857x499 ready/presented`, `accessibility provider status=1`; result file sha256
  `aa26f0f9721aa5b2bc8d4c843ebf277cb120dc57ff364186fee74c84a0de3bff`. This is local
  feasibility only; no official x64 MAUI workload pack, templates, publish, tag or CI pin;
  D1–D4 board decision remains pending.
- Local x64 MAUI workload pack maintenance refresh (2026-12-29): added
  `ohos-workload/scripts/build-maui-x64-slice.sh` to build the six
  `net12.0-openharmony23.0` slice projects and six netstandard2.0 build-task projects
  (`BuildTaskOnlyBuild=true`) into a fresh `_MauiBuildTasksLocation` staging directory and
  atomically replace `.buildtasks` (85 files; no manual cache dependency). The generator now
  filters non-x64 platform dirs and writes `SOURCE.txt` provenance (current
  `maui-ohos` commit `f61ccb1d5ef940cb177fd5bf138cea4645f08a09`, `maui_dirty=false`, slice
  artifact/`.buildtasks`/feed SHA256s); refreshed unpublished bundle cleanly uninstalled and
  reinstalled into `sdk12-x64-test2` (`maui-openharmony 12.0.0-dev/12.0.100`), with
  `selftest-maui-x64-workload.sh` 25/25. New workload-built unsigned probe HAP 106,520,438 B
  sha256 `aa0f56a29d0e66b5aaeefe0d37e972879387b479564c39462f9cd5fa84d936c6` embedded the fresh
  `Microsoft.Maui.dll` (`44e552df...fa72b8`) / `Microsoft.Maui.Controls.dll`
  (`895e443f...6b17`), fixed `System.Net.Http.dll` `6bfdb4d6...` and 1.0.11 guard shell
  `32e40841...`; signed with the SDK OpenHarmony test release profile as 108,630,704 B sha256
  `c3c287eed496c59975f7596c3dd280638512a773b9cd20ffdd4c6a6354bcd1ff`. Full x64 MAUI probe
  boot44 (disposable QEMU TCG test image) returned `state=drawn draws=611`, primary window
  lifecycle, `settled`, 9-node accessibility roles, `pixels:ok`, tap/swipe/button/`entry-text:
  x64probe`, and `subwindow-open:requested/returned` then `subwindow:Failed:...code=801` without
  a crash; result sha256 `f63ef7b4...578b52e`, status sha256 `6a7d9f4d...ff00527c`, log sha256
  `3ffa49cf...aac192`; evidence under `ohos-workload/dist/maui-x64-workload-evidence-20261229/`.
  Detail is recorded in the x64 assessment below.
- Local 12.0 dev repack refresh (2026-12-28): `ohos-workload` tracked runtime pack metadata
  refreshed to the HTTP/3-fixed builds (x64 repository commit
  `d838dbe27cd...`/`System.Net.Http.dll` `6bfdb4d6...`; arm64 repository commit
  `ba222af5...`/`System.Net.Http.dll` `d2429330...`); local unpublished bundle
  `dist/openharmony-workload-1.0.24.tar.gz` (93,646,325 B, sha256
  `c8c75f8e9e51a2efe7fdb143bde79897e734cc6b41be9be131fc634b689668c6`) built and installed
  offline into a minimal-SDK copy (`openharmony 1.0.24/12.0.100`, Sdk pack 1.0.11 active);
  `selftest-12-workload.sh` 53/53, `selftest-x64-probes.sh` 105/105,
  `selftest-public-net-probe.sh` 33/33, `sync-icu-assets.sh --check` and `lint-packs.sh`
  pass; no publish/tag/CI-pin change.
- Stock VMware x64 public-network 9-check validation (2026-12-29): completed on stock
  KaihongOS 6.1.2.00 x86_64/API 23 (VMware NAT) with tarball sha256
  `aef5480a0cd5fd6c5c6674ccc12c7ed7e0a0b5187445e21ef2e07842b849d97c`:
  `PUBLICNET_RESULT ok passed=9 failed=0`; HAP sha256 `de90ae9b...` matched; DNS/TLS/HTTP2/
  HTTP3 positive checks and self-signed/wrong-host/untrusted-root badssl rejection passed,
  diagnostic revocation `ok=True status=[]`; `tls-expired-badssl` was
  `ok(rejected:transport:...)` after retries (contract PASS, but not certificate-expiry
  `AuthenticationException`). Report's "36 秒内" note is inaccurate; actual first-check to
  final span was 83.46 s. Evidence archived at
  `ohos-workload/dist/public-net-evidence-20261229-stock-vmware/`; detailed runbook
  `ohos-workload/docs/openharmony-x64-vmware-public-network-9check.md` §8.
- Scope: stock VMware VM and arm64 API 26 device loopback validated; separate arm64 public-network
  checks passed (clean 9/9), x64 local QEMU TCG public checks passed (boot38 5/5 and boot40
  9/9, disposable test image), and stock VMware x64 public-network 9-check passed 9/9 per
  contract on 2026-12-29 (with `tls-expired-badssl` transport-rejection caveat); local
  experimental x64 MAUI workload pack full probe passed on QEMU TCG boot44 (not official, no
  templates, not published/tagged/CI-pinned); bare-metal/KVM timing, official x64 MAUI
  workload pack, createdump policy decision, and x64 release/GA decision remain open; arm64
  API 20/23/26 remains primary.

## 5g. 2027-01-01 x64 / Sdk 1.0.11 handoff regression (V0–V7 PASS)

- Handoff `x64-regression-handoff-20270101.zip` (sha256 `ca8ae44d...`) with exact candidate
  bundle `f8c5b334...` (Sdk 1.0.11 nupkg `23eef502...`), 27 MAUI x64 slice DLLs,
  `libmsquic.so` (`ff9d6417...`), probe source (documented `maui-soak-wait-15m.patch`) and
  release-profile signing ran on stock KaihongOS 6.1.2.00 x86_64/API 23 VMware VM.
- V0–V6 PASS: x64 host `466297ea...`, arm64 host `44020cab...`, UI abc `0a72c956...`,
  headless abc `51ebc414...`, `INTERNET`+`GET_NETWORK_INFO`, release-signed
  webfull/tlsdiag/maui HAPs (`verify-x64-haps.py`/`verify-x64-kit.sh` pass); TLS/TZ/CRL/
  createdump boundary; webfull twice `passed=23 failed=0` with HTTP/3 and DataProtection
  persistence; MAUI draw/a11y/pixels/input `entry-text:x64probe`; a11y provider status=1;
  subwindow guard `code=801`; 600 s soak (601 s, PID 19092 alive, `draws` 2→16942), 0 fatal
  hilog markers, capture JPEG/PNG 1280x800 + layout + result tar complete.
- V7 PASS (optional supplemental self-built probe `x64hap-webview.hap`, sha256 `95a52c6a...`,
  same exact candidate stack): offline `HtmlWebViewSource` (`V7-HTML-OK`/
  `V7_offline_HtmlWebViewSource`) and HTTPS `https://example.com/` (`Example_Domain`,
  `result=Success`, `final offline=ok;https=ok`) with offline/online screenshots, Web layout
  content, a11y status=1, 6709-line hilog with 0 fatal markers. V7 used VM NAT public access,
  outside the offline V0–V6 scope.
- Evidence: updated report sha256
  `fb95f363b512f320c16c3e13b35b37ab4c4f73b07db50723922501fc03aeb7e8`; V0–V6 result tar
  `81b9b9ef...`; V7 result tar `f5d5b049...`; persistent archive
  `/storage/Users/currentUser/ohos-evidence/openharmony-workload-1.0.24-1.0.11-20270101/evidence/x64-handoff-20270101.tar.gz`
  sha256 `fa917e927bfee0ffd0f33244900b3614708e7aa36db76eb6d571ddeb9c8d0a1a`.
- Notes: HAP binaries/build-provenance were not in the external result tar (HAP hashes from
  report/build validation; V7 result tar has DOM/screenshots/layout/status/hilog/bm-dump);
  target `tr` missing produced non-fatal origin fallback `(211,146)` confirmed by saved layout;
  platform `Ace SegmentButton getAccessibilityDescription` TypeError startup noise is
  pre-existing across probes. No x64 release/GA claim; frozen branches and release assets
  unchanged; official 11.0.2 packs expected 2027-01-12.

## 5h. 2027-01-01 x64 支持准备（API23 契约 / 资产 / 合并集）

- `ohos-workload` `feature/openharmony-12` @ `8957b0c`: active Sdk 1.0.12 / manifest 1.0.25
  (historical 1.0.11 restored unchanged)
  `OpenHarmony.MinApi.targets` fails closed for x64 (`openharmony-x64`/`x86_64`) on API<23
  (restore/build/design-time); support matrix and createdump/multi-window decisions recorded in
  `ohos-workload/docs/openharmony-x64-support-matrix.md`. Rebuilt local candidate bundle
  `openharmony-workload-1.0.25.tar.gz` sha256 `cc04d93d...` (93,648,308 B) / Sdk 1.0.12
  nupkg sha256 `eb250114...` (47,877,616 B), archived under
  `/storage/Users/currentUser/ohos-workload-candidates/1.0.25-20270101-minapi/`;
  `verify-x64-workload-bundle.sh --require-x64` PASS; upgrading a test SDK from 1.0.24/1.0.11
  replaced Sdk 1.0.11 with 1.0.12 and reported `openharmony 1.0.25/12.0.100`; x64 API22
  build failed with the API23 error and x64 API23 build succeeded.
- x64 asset set 2 prepared deterministically by `scripts/pack-x64-workload-assets.sh`: synced
  1.0.11 host `466297ea...` + HTTP/3-fixed BCL nupkg `2d187142...`; tarball
  `ohos-x64-workload-assets-2.tar.gz` sha256
  `60fbd610a33281efcfed47fee6069bb94f5688befcfa12019021a9b5d5578990` (18,153,454 B),
  published as prerelease `springmin/runtime-ohos@ci-x64-workload-assets-2`
  (`ohos-x64-workload-assets-2.tar.gz` digest `sha256:60fbd610...` + `SHA256SUMS`); local
  copy remains under `/storage/Users/currentUser/ohos-x64-assets/x64-workload-assets-2/`.
  `fetch-x64-workload-assets.sh` pins set 2 with local override support;
  `prepare-packs.sh` stages/verifies `X64_HOST_SO`; `verify-x64-workload-bundle.sh` validates
  complete x64 bundles; `ohos-workload-bundle.yml` accepts clean-checkout x64 inputs and runs
  the verifier before upload.
- durable V7 WebView probe source added (`test/x64-probes/webview/`, `--with-webview`, kit
  `webview` mode outside offline `all`); local MAUI x64 pack generator now writes deterministic
  nupkgs, `SHA256SUMS`, and base-template provenance; selftests 63/63, 137/137, 40/40, 34/34
  pass (x64 webview C# compiled against sdk12-x64-test2 workload, 0 warnings/errors).
- focused merge set documented in `2027-01-01-ohos-x64-focused-merge-set.md`; runtime-ohos
  local branch `prep/x64-focus-merge-20270101` (`34287c3d404`) = `feature/openharmony` +
  r9 workflow pin cherry-pick; sdk-ohos no x64 source delta; frozen/prep/cleanup branches
  untouched; no release/tag/push.

## 5i. 2027-01-02 x64 1.0.25 / Sdk 1.0.12 stock VM regression (V0–V7 PASS)

- Handoff `x64-regression-handoff-1.0.25.zip` (sha256 `9ff21909...`) ran on stock
  KaihongOS 6.1.2.00 x86_64/API 23 VM with candidate bundle
  `openharmony-workload-1.0.25.tar.gz` (`cc04d93d...`) / Sdk 1.0.12 nupkg
  (`eb250114...`); report `x64-1.0.25-regression-report.md` sha256 `a7565859...`; result
  tar `x64-kit-results-20270102-064427.tar.gz` sha256 `14e5a361...` (2,739,638 B, 69 tar
  entries / 61 regular files); full submission ZIP sha256 `07e64d0b...` (399,349,062 B,
  96 entries) adds V7 screenshot `23ef4ab6...` (1280x800, viewed actual example.com page),
  `regression-1.0.25-run.log` and complete `build/` (provenance, build log, API22/23 logs,
  alignment targets, 4 signed HAPs + kit tar).
- V0 build-side+target-side + V1–V7 PASS in independent review: Sdk nupkg host/abc hashes
  recomputed; API22 exact guard failure / API23 0 warning 0 error; signed HAP hashes match
  report/provenance/kit sums, kit tar matches dir, signed-HAP verify-x64-haps.py PASS,
  build log 4 `verify-app success`, target installs + bm-dump release/os_integration;
  TLS/TZ/CRL/zones=419/createdump
  boundary; webfull twice 23/23 with dp-persist and HTTP/3/QUIC; MAUI drawn/a11y
  nodes=9/pixels/input `entry-text:x64probe`; a11y provider status=1; subwindow guard
  code=801; 600 s soak (601 s, PID 28622 alive, draws 14235), hilog 6906 lines 0 fatal,
  capture three-piece 1280x800 + layout; durable V7 WebView offline `V7-HTML-OK` +
  HTTPS `https://example.com/` `offline=ok;https=ok`.
- Evidence archive
  `.../openharmony-workload-1.0.25-1.0.12-20270101/evidence/x64-1.0.25-regression-20270102/`
  (VERIFICATION, full ZIP under `full/`, complete extracted tree, report, result tar);
  first partial submission tar sha256 `d0072554...` retained; details in
  `ohos-workload/docs/openharmony-x64-1.0.25-regression-validation.md` and archive
  `VERIFICATION.md`. Deviations: build-script API contract fixture first NU1102 on stock SDK,
  successful rerun log supplied (first failed log not supplied) with
  `DirectoryBuildTargetsPath` alignment; root-tap retried once; webfull QUIC teardown debug
  stacks; local ARM64 `hap-sign-tool` `verify-app` -106 extension compatibility limitation
  (build-log success/target install/release bm-dump/signed-HAP verifier cross-evidence); V7
  screenshot and build provenance/HAP/API logs now present and independently verified.
  Future handoff script fixed in `ohos-workload` `scripts/build-x64-probes-1.0.12.sh` @
  `b21d838` (embedded contract alignment + unset inherited `DirectoryBuildTargetsPath`);
  delivered 1.0.25 ZIP `9ff21909...` unchanged. Evidence frozen complete. Candidate remains
  bounded feasibility, not release/GA.

## 5j. 2027-01-02 11.0.2 release checklist and x64 merge/release order

- Added `2027-01-02-ohos-11.0.2-release-checklist.md` (preparation only; no pins changed):
  read-only branch hash snapshot, official tag/pack preflight, `versions.env` and
  `selftest-packs.sh` T9/cut-kit mirror pin locations, candidate backport rules, formal 11.0.2
  build + API20/23 cloud + API22/26/container validation gate, release branch/tag steps, and
  L7 cleanup merge gate.
- Recorded x64 order: (1) official 11.0.2 formal build/validation; (2) L7 cleanup merge and
  revalidation; (3) runtime x64 focused merge `prep/x64-focus-merge-20270101` @ `34287c3d404`
  into `feature/openharmony` after user confirmation; (4) x64 workload release/tag decision
  separately (1.0.25/Sdk 1.0.12 remains unpublished candidate; asset set 2 remains prerelease);
  never merge x64 into 11.0.2 release/prep/cleanup branches.
- Frozen/cleanup branch hashes rechecked unchanged (runtime `prep/l7-cleanup-11.0.2`
  `153fea5e7b8`, `prep/11.0.2` `cf0b423a0d76`, `release/ohos-11.0.2` `41a715672afc`; sdk
  `prep/l7-cleanup-11.0.102` `a17e77bdbd`, `prep/11.0.102` `a11bacdc9075`; workload
  `prep/l7-cleanup-11.0.102` `70f1ae5`, `prep/11.0.102` `e31ebbe`, `prep/11.0.2` `b670ce2`).
  `ohos-workload feature/openharmony-12` @ `b21d838`; no release/tag/pin change.

## 5k. 2027-01-02 x64 medium-term release gates

- Added `2027-01-02-ohos-x64-release-gates.md` (status/exit criteria for the four gates
  before any x64 release/GA claim): bare-metal/KVM timing/performance/soak; API 26 generic
  OpenHarmony 7.0 x86_64 image revalidation; official/community x64 MAUI workload pack;
  product acceptance of createdump/multi-window platform limitations.
- Read-only checks on 2027-01-02: local host is HarmonyOS aarch64 with no `/dev/kvm`
  (QEMU TCG only); no API 26 generic x86_64 image in local resources; `dotnet/maui#42384`
  still open with 0 comments/no disposition; createdump unsupported and multi-window
  fail-closed `code=801` remain current stock API 23 boundaries. No new device tests,
  downloads, or external actions; x64 remains bounded feasibility.
- Fixed handoff script (`ohos-workload` @ `b21d838`) completed end-to-end local rehearsal
  on 2027-01-02 (108 s): embedded contract `Directory.Build.targets` sha `f3eb17b9...`
  matches x86 workaround byte-for-byte; API22 fail / API23 pass; 4 HAP build/sign/verify
  and kit self-check PASS (evidence
  `.../evidence/handoff-script-fix-validation-20270102/`; docs update `79c7ce5`).

## 5l. 2027-01-02 KVM (WSL2 nested + Docker QEMU) x64 round

- Received `x64-kvm-baremetal-kvm-20270102.zip` (sha256 `fdcb5455b6ad...`, 29,320,736 B,
  236 entries / 214 files; internal `SHA256SUMS` 213 entries verified). Main round on stock
  KaihongOS 6.1.2.00 (fresh official 6.1.2.00 ISO hash `cffc8420...`, 4 vCPU/8 GiB/80 GiB
  qcow2, OVMF, virtio, `-enable-kvm -cpu host`, QEMU 10.0.13 in Debian 13 Docker on WSL2):
  QEMU cmdline and `/dev/kvm`/nested KVM recorded; result tar sha `8bbf2845...`, log
  `6c9b0328...`; V0/V1/V2/V4/V5/V6/V7 PASS; **V3 strict FAIL**: `entry-text:3x64probe`
  (layout text same; both KVM rounds; `uitest.log` No Error; root cause TBD). V6 600 s soak
  (601 s epoch, PID 4723 alive, draws 15337), hilog 6178 lines 0 fatal, capture 1280x800
  and V7 HTTPS PASS (screenshot viewed). Pre-trial 6.1.1.17 used old ISO `033d9fc7...`;
  OTA failed, not primary; first locked-screen attempt log timeout/RC=1.
- Timing: VMware baseline 766 s; KVM 6.1.2.00 809 s (+5.6%), 6.1.1.17 820 s (+7.0%);
  ~49 s entry exact-match wait; host background `arm64-run`/Lean 100% CPU load; WSL2
  nested + Docker and single run -> no valid performance conclusion. Gate 1 remains OPEN;
  bare-metal still not done. Evidence archived under
  `.../evidence/x64-kvm-6.1.2.00-20270102/` (`VERIFICATION.md`, zip, extracted, SHA256SUMS);
  docs `ohos-workload/docs/openharmony-x64-kvm-6.1.2.00-validation.md`; support matrix and
  release-gates doc updated; x64 remains bounded feasibility.

## 5m. 2027-01-02 KVM V3 entry diagnostic result

- Received `x64-v3-entry-diag-kvm-20270102.zip` (sha256 `28e92458...`, 6,849,412 B,
  66 entries, internal SHA256SUMS 61 entries pass); archived under
  `.../evidence/x64-v3-entry-diagnostic-20270102/` (`VERIFICATION.md`, zip, extracted,
  SHA256SUMS).
- Same KVM 6.1.2.00/WSL2+Docker QEMU, official ISO `cffc8420...`, `uitest 6.0.2.3`
  (`/system/bin/uitest` sha `a3b47a94...`), input devices unchanged; default window origin
  211,146 -> Entry (277,486). Variant A `inputtext` and B `text` both produced exact
  `entry-text:x64probe`; layout TextInput `x64probe`; hilog first key keyCode=2040 (x), no
  leading `textChange: text=3`.
- Mechanism confirmed: regression window origin 211,169 -> Entry (277,509) lies inside soft
  keyboard key `3` bbox (~x=263..383, y=488..519; viewed raw `focus-keyboard.png` and
  annotated image); `uitest inputText <x> <y>` clicks target coordinate first, hitting key 3;
  `text` does not click. Thus `3x64probe` is test-input coordinate pollution, not product
  V3 logic/ISO/IME/QEMU input-device regression. Residual: exact trigger for 23 px window
  shift was not independently reproduced (default returned 211,146); original strict V3
  FAIL record retained. Gate 1 still OPEN; need full V0–V7 rerun with safe input path
  (focus then `uiInput text x64probe` or verified coordinates) on quiet native KVM/bare-metal.
- Docs/scripts updated: `ohos-workload/docs/openharmony-x64-v3-entry-diagnostic.md`,
  KVM validation doc, support matrix, guide KVM soft-keyboard caution; selftest 150/150;
  ohos-workload `feature/openharmony-12` @ `8f190e6`; no kit/system/frozen changes.

## 5n. 2027-01-02 safe-input KVM full V0–V7 rerun

- Received `x64-kvm-safe-input-1.0.25-20270102.zip` (sha256 `d2b01539...`, 2,644,239 B,
  81 entries / 72 files; internal SHA256SUMS 70 entries pass); result tar sha
  `26c86295...`, log sha `4190cccc...`; archived under
  `.../evidence/x64-kvm-safe-input-20270102/` (`VERIFICATION.md`, zip, extracted, SHA256SUMS).
- Overlay `run-x64-regression.sh` sha `54d36cf5...` matches handoff overlay; base HAP sums
  unchanged; verify-x64-kit output OK twice; same WSL2 nested + Docker QEMU KVM, official
  6.1.2.00 ISO `cffc8420...`, origin 211,146/Entry 277,486. **V0–V7 all PASS**; V3 uses
  `uiInput text x64probe`, exact `entry-text:x64probe`, layout TextInput `x64probe`,
  `uitest.log` No Error, no 45 s wait; V6 602 s soak/PID 4189 alive/draws 16671/hilog 6159
  fatal 0/capture 1280x800+layout; V7 offline+HTTPS PASS. Timing 749 s vs VMware 766 s
  (-17 s/-2.2%, within <=5%) but host background Lean arm64-run ~83% single core before run,
  after-run load 26.77, single run, no during-run sample, no bare-metal.
- Gate 1: KVM functional/long-soak PASS; final performance/timing and bare-metal still
  OPEN (need quiet native Linux KVM or bare-metal rerun). Original KVM V3 strict-FAIL record
  retained; old kit/HAP/handoff ZIP/frozen branches unchanged. Docs:
  `ohos-workload/docs/openharmony-x64-kvm-safe-input-1.0.25-validation.md`, support matrix,
  KVM validation/diagnostic docs, guide; `ohos-workload` @ `cf1775c`.

## 6. Review cadence and evidence

- Re-check upstream PR/CI status and device/container evidence before each release or weekly
  during active work; record results in the relevant plan doc with date-stamped addenda.
- Every long-term item moving from plan to code must have: existing evidence/decision record,
  minimal patch scope, gate/test command, rollback/fallback story, and owner.
- Keep release-blocking evidence (11.0.2 official packs, official-11.0.2 revalidation on the
  accepted cloud API20/23 physical devices, upstream PRs #139424/#57618/#139965/#17963/#57753/#1863,
  upstream 12 RTM) separate from opportunistic long-term work.
- Do not create new `-ohos` tags, rewrite frozen/history branches, or alter upstream PRs or
  branches without explicit user confirmation.
