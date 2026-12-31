# Upstream PR / CI monitor — 2026-12-22

**Status:** read-only status snapshot. No upstream PR, branch, tag, comment, review or check
was modified by this pass. Upstream interaction requires explicit user confirmation.
**Related:** `2026-12-20-ohos-post-arcade-sync-and-upstream-prep.md`,
`2026-12-22-ohos-longterm-platform-schedule.md` (section 3 tracker).

## Current status (GitHub API, 2026-12-22)

| PR | Head | State / merge | CI summary | Reviews / comments | Next action |
| --- | --- | --- | --- | --- | --- |
| `dotnet/arcade#17948` — NativeAotSupported removal | `42f4020043f5` | open, mergeable=true, `merge_state=blocked` (awaiting review), updated 2026-12-20 | 10/10 success, 0 failed, 0 pending | 0 reviews, 0 review comments, 0 issue comments | Await maintainer review/merge. After merge: confirm `eng/common` sync SHA, run `scripts/check-arcade-removal-rollout.sh`, update ledger/PR record. No action until review. |
| `dotnet/runtime#139424` — Crossgen2Tasks target OS list | `04b1b8a19a23` | open, mergeable=true, `merge_state=blocked`, updated 2026-12-17 | 91/100 success; failed: `Build Insights`, `runtime`, `runtime (Build Monitor Helix Jobs)` (CI/monitor baseline; unrelated Wasm/Helix per prior triage) | 7 reviews, 6 review comments, 5 issue comments (prior review requested full OS list; head includes desired list) | Wait for maintainer rerun/triage; after merge remove RID/Crossgen2 mirror/overlay and start in-tree R2R defaulting validation. |
| `dotnet/sdk#57618` — ReadyToRun target OS list | `3a1458a41e98` | open, mergeable=true, `merge_state=blocked`, updated 2026-12-16 | 15/18 success; failed: `dotnet-sdk-public-ci`, `dotnet-sdk-public-ci (Build Monitor Helix Jobs)` (locale/timing/signal CLI tests + monitor per prior triage) | 0 reviews, 0 review comments, 1 issue comment | Wait for maintainer rerun/review; after merge align with runtime #139424 and remove SDK/workload target-OS mirror/overlay. |
| `dotnet/dotnet-buildtools-prereqs-docker#1863` — OpenSSL 3.5.10/PIC mirror | `967934320b22` | open, mergeable=true, `merge_state=blocked`, updated 2026-12-19 | 88/100 success; failed graph legs (12): crossdeps/android graph jobs (pre-existing Alpine `apk-tools-static` 404/codeflow, not OpenHarmony change) | 0 reviews, 0 review comments, 3 issue comments | Wait for external `netcorenativeassets` mirror upload and image rebuild/digest; then update runtime CI image digest and clean historical fork 3.6.5 image/assertion references. |

## Verified local readiness for post-merge work

- Ran `sh scripts/check-arcade-removal-rollout.sh` on the current fork workspace:
  **11 PASS / 0 FAIL** (`Arcade NativeAotSupported OpenHarmony removal rollout check OK`).
  This checks the four consumer repos' vendored props + gate-guard scripts, Arcade props if
  present, and the fork-only OpenHarmony direct-archive reuse hook/build configuration.
- Post-merge sequence for `#17948`:
  1. Confirm the merged `eng/common/native/NativeAotSupported.props` SHA and let codeflow sync
     (or perform a history-preserving sync commit if needed).
  2. Run `sh scripts/check-arcade-removal-rollout.sh` with `ARCADE_PROPS` if the Arcade checkout
     is outside the default `SOURCES_ROOT`.
  3. Update `2026-12-17-ohos-fork-only-ledger.md`, the Arcade PR draft record, and the long-term
     schedule tracker; keep frozen 11.0.2/service branches untouched.
- Post-merge sequence for `#139424`/`sdk#57618`:
  1. Confirm the merged target-OS list matches both runtime and SDK (including any maintained
     OS names from review).
  2. Remove/reduce `PortableRuntimeIdentifierGraph.openharmony.json` and workload RID graph
     mirrors once the upstream graph ships the same RIDs; keep `sync-ridgraph.sh` byte checks
     until then.
  3. Validate in-tree R2R/Crossgen2 defaulting on API26/API22/containers; remove stock-crossgen2
     overlay/switch only after startup/R2R/regression evidence.
- No upstream comment/review/ping was posted in this pass; ask the user before any upstream
  interaction or branch update. Preserve history: no force-push/rebase/rewrite of PR branches.

## 2026-12-23 read-only recheck (no upstream changes)

- `dotnet/arcade#17948`: still open/mergeable/`merge_state=blocked`, 10/10 check-runs green,
  0 reviews/comments, updated 2026-12-20; unchanged awaiting maintainer review.
- `dotnet/runtime#139424`: still open/mergeable/blocked, 91/100 success with the same 3
  unrelated failures (`Build Insights`, `runtime`, Helix monitor), head `04b1b8a19a23` unchanged;
  7 reviews/6 review comments/5 issue comments, updated 2026-12-17.
- `dotnet/sdk#57618`: still open/mergeable/blocked, 15/18 success with 2 CLI/Helix failures,
  head unchanged; 0 reviews/1 issue comment, updated 2026-12-16.
- `dotnet/dotnet-buildtools-prereqs-docker#1863`: still open/mergeable/blocked, 88/100 success
  with 12 graph failures; `openssl-3.5.10.tar.gz` mirror still HTTP 404; updated 2026-12-19.
- `dotnet/runtime#132866`: open, 15 comments, `area-Infrastructure`/`untriaged`, updated
  2026-12-16 (unchanged).
- Official .NET 11.0.2 watcher: still `latest-release=11.0.1`, tag/ref-pack absent,
  `sdk-source=11.0.1xx(patch=1)`; expected 2027-01-12. OpenSSL 3.5 series latest remains
  `3.5.10` (current pin).
- Fork CI/runner recovery: self-hosted runners `ohos-arm64-02` (sdk-ohos) and
  `ohos-arm64-aspnet-01` (aspnetcore-ohos) are online/idle; the three stale queued scheduled
  runs (`51197353432`, `51189707052`, `50931201639`) were cancelled and the queue is empty.
  `ohos-clean-machine-nativeaot.yml` no longer has an invalid `schedule` trigger.
- No upstream PR/comment/branch/tag was modified.


## 2026-12-24 read-only recheck (no upstream changes)

- `dotnet/arcade#17948`: still open, mergeable, `merge_state=blocked`/`REVIEW_REQUIRED`,
  10/10 check-runs green, 0 reviews / 0 comments, head `42f4020043f5`, updated 2026-12-20
  (unchanged; awaiting maintainer review).
- `dotnet/runtime#139424`: still open/mergeable/blocked, head `04b1b8a19a23` unchanged
  (updated 2026-12-17); current check rollup 106/109 success with the same 3 unrelated failures
  (`Build Insights`, `runtime`, `runtime (Build Monitor Helix Jobs)`); 7 reviews / 5 issue
  comments, latest maintainer exchange is am11's 2026-12-16 agreement to keep the full OS list
  and the 2026-12-17 link to that comment. No new maintainer action since the prior snapshot.
- `dotnet/sdk#57618`: still open/mergeable/blocked, head `3a1458a41e98` unchanged
  (updated 2026-12-16); 16/18 checks success with the same 2 CLI/Helix failures; 0 reviews,
  1 bot comment (unchanged).
- `dotnet/dotnet-buildtools-prereqs-docker#1863`: still open/mergeable/blocked, head
  `967934320b22` unchanged (updated 2026-12-19); current check rollup 155/167 success with the
  same 12 crossdeps/android graph failures; 0 reviews, 3 comments (last author check-in
  2026-12-16). `openssl-3.5.10.tar.gz` under the `netcorenativeassets` external path still
  returns HTTP 404 from this host.
- `dotnet/runtime#132866`: open, 15 comments, `area-Infrastructure`/`untriaged`, last updated
  2026-12-16 (unchanged). `dotnet/runtime#137243` remains closed (no plans to publish
  OpenHarmony packs).
- Official .NET 11.0.2 watcher: `dotnet/core` latest release is `v11.0.1` (2026-12-09);
  `dotnet/runtime` tag `v11.0.2` absent, `dotnet/sdk` tag `v11.0.102` absent, SDK
  `release/11.0.1xx` still has `VersionSDKMinorPatch=1`; builds tarball for 11.0.102 returns
  404. Still waiting for official 11.0.2 (expected 2027-01-12).
- OpenSSL: latest 3.5-series release remains `openssl-3.5.10` (2026-12-01); no `3.5.11` tag.
- No upstream PR, branch, tag, comment, review or check was modified by this pass.

## 2026-12-29 post-merge recheck and #17948 closeout

- `dotnet/arcade#17948` — **MERGED** 2026-12-27T22:42:57Z by `jkotas`; head
  `42f4020043f5`, merge commit `2b0d61eb66f76dd74841d6e7a6449eed87cfdf30`.
  The merged `eng/common/native/NativeAotSupported.props` content (API `ref=2b0d61eb66f7`)
  has SHA-256 `52b3c1289e99533b0c55786566b70302bd0018570ab1133e28a15fb4cc852b40`, identical to
  `arcade` fork branches `fix/nativeaot-openharmony-cross` /
  `fix/nativeaot-openharmony-removal-upstream` and the vendored files on `runtime-ohos`
  (`feature/openharmony`, `feasibility/openharmony-x64-20261224`, `fix/nativeaot-gate-p0`),
  `sdk-ohos` (`feature/openharmony`) and `aspnetcore-ohos` (`feature/openharmony`).
  `maui-ohos` retains its intentional `browser`/`wasm` exclusions (hash
  `d845e169...`), still with no OpenHarmony rejection entry. No additional `eng/common`
  content sync commit is required for this file.
- Ran `sh scripts/check-arcade-removal-rollout.sh`: **11 PASS / 0 FAIL**
  (`Arcade NativeAotSupported OpenHarmony removal rollout check OK`). Frozen 11.0.2/service
  branches were not modified.
- `dotnet/runtime#139424`: still open (head `04b1b8a19a23`, updated 2026-12-28,
  `mergeable_state=unstable`; same 3 unrelated CI failures). New review discussion on
  2026-12-28 converged on removing hardcoded target-OS lists: derive crossgen2 target OS from
  RID, add `Crossgen2TargetOS`, delete runtime `ResolveReadyToRunCompilers` copy; `jkotas`
  replied "Yes, that looks great!". `am11` opened replacement PRs `dotnet/arcade#17963`,
  `dotnet/sdk#57753`, `dotnet/runtime#139965` (all open on 2026-12-28; `#17963` goes first).
- `dotnet/sdk#57618`: still open (head `3a1458a41e98`, updated 2026-12-29,
  `mergeable_state=unstable`, same 2 CI failures). New Copilot review from `MiYanni` notes one
  comment-only blocking fix (remove the list-sync comment line) and overlap with the
  replacement PR direction; awaits maintainer decision.
- `dotnet/dotnet-buildtools-prereqs-docker#1863`: still open, no new activity since
  2026-12-19; the 12 graph failures are unchanged. `openssl-3.5.10.tar.gz` under the
  `netcorenativeassets` external path still returns HTTP 404 on 2026-12-29.
- `dotnet/runtime#132866`: latest issue activity before this pass was the author's
  2026-12-27 status update (16 comments). Posted the 2026-12-29 status update after explicit
  user confirmation: `https://github.com/dotnet/runtime/issues/132866#issuecomment-8169913300`
  (records `#17948` merged, replacement PR direction for `#139424`/`sdk#57618`, `#1863`
  blocked, `#42384` pending, and downstream rollout check PASS).
- Other OpenHarmony-related open items: `dotnet/maui#42384` remains open with 0 comments
  awaiting the MAUI API board; `duckdb/duckdb#27882` and `#27884` remain open with
  2026-12-20 stale-bot warnings and bot review blockers. No other upstream PR/issue/branch/tag
  was modified by this pass.

## 2026-12-29 follow-up recheck, upstream comments, and downstream sync

- `dotnet/arcade#17963`: head `a81fdd8a135b`, open/mergeable/blocked, 10/10 check-runs
  success, 0 reviews/comments (updated 2026-12-28). Posted downstream validation comment:
  `https://github.com/dotnet/arcade/pull/17963#issuecomment-8173135331`.
- `dotnet/sdk#57753`: head `4146a70f03cf` (updated 2026-12-29T03:02:49Z), open/blocked.
  MiYanni Copilot review at 02:33 flagged that `Crossgen2TargetOS=linux-musl` was not
  normalized; am11 fixed it in `4146a70f03` (move `linux-*` handling out of the empty
  override branch; add `linux-musl` override row and `openbsd-x64`/`browser-wasm`/
  `wasi-wasm` rows). Latest check rollup: 11 success, 1 neutral, 2 skipped, 7 no conclusion.
  Downstream ported the fix (`7124dec36e`, `f628ef60b0`, `6ef19a9a83`), 30/30 tests pass.
  Posted downstream validation comment:
  `https://github.com/dotnet/sdk/pull/57753#issuecomment-8173136094`.
- `dotnet/runtime#139965`: head `c71af06abeee` (merge of `main`; functional diff unchanged
  from `d63ab615e7b8`), open/blocked; Copilot review recommends approval (COMMENTED),
  0 review comments; latest check rollup: 3 success, 11 neutral, 7 no conclusion.
  Downstream build/override-path verification passed. Posted downstream validation comment:
  `https://github.com/dotnet/runtime/pull/139965#issuecomment-8173136795`.
- PR cleanup per review (2026-12-29):
  - `dotnet/sdk#57618` closed as superseded by `dotnet/sdk#57753` (closed
    2026-12-29T04:09:35Z): `https://github.com/dotnet/sdk/pull/57618#issuecomment-8173849505`.
  - `dotnet/runtime#139424` was trimmed to only the `CommandLineHelpers.ValidOS` update
    (`main` list + `openharmony`, sync comment removed; head `186acef41a8`, title
    "Add openharmony to Crossgen2Tasks ValidOS") and remains open for review:
    `https://github.com/dotnet/runtime/pull/139424#issuecomment-8173848829`.
- Other upstream state: `dotnet/arcade#17948` merged 2026-12-27; `dotnet/runtime#132866` has
  17 comments with the author's 2026-12-29 status update; `dotnet-buildtools-prereqs-docker#1863`
  had no maintainer reply since 2026-12-19, so posted a 2026-12-29 follow-up tagging `@dkurepa`
  (previous mirror uploader) with the `openssl-3.5.10.tar.gz` upload request:
  `https://github.com/dotnet/dotnet-buildtools-prereqs-docker/pull/1863#issuecomment-8175148531`;
  `dotnet/maui#42384` open with 0 comments (updated 2026-12-24; `jkotas` subscribed 2026-12-29).
- Downstream synced and pushed: `sdk-ohos` feature `7124dec36e`, prep `f628ef60b0`, release
  `6ef19a9a83` (prep/release trees identical); runtime feature `06f4bdaa290`, feasibility
  `ca17d272ec6`, prep/release `6c0f48c5b1b`; arcade fix `1128eeb61`, prep/release
  `1d2636d5f`. No new release tags/artifacts.
- Official 11.0.2 watcher on 2026-12-29: `latest-release='11.0.1'`, tag/ref-pack absent,
  `sdk-source=11.0.1xx(patch=1)` (exit 0); expected 2027-01-12.

## 2026-12-29 later update (CI green, upstream merge/review, #1863 storage freeze)

- **CI checks for latest pushed work:** `ohos-workload-selftest` run `52517421001` success on
  `45a8aa64` (strict rerun docs), run `52514650333` success on `7d7db574`, run `52514242601`
  success on `1e2278cb`; `ohos-dockerharmony-matrix` run `52456354681` success on `cb71e885`
  (push containing trust-probe positive OCSP fixture); `runtime-ohos`
  `ohos-nativeaot-gate-guard` run `52517447120` success on `c11bf017`; `sdk-ohos`
  `ohos-install-tests` run `52446607643` success and `ohos-nativeaot-gate-guard` run
  `52446607566` success on `76024a33e8`.
- `dotnet/arcade#17963`: **MERGED** 2026-12-29T03:50:12Z by `jkotas` (approved; merge commit
  `4196914442d7e31825ac24408f100a0af201b2a5`). Local arcade `fix/nativeaot-openharmony-cross`
  `1128eeb61` and 11 prep/release `1d2636d5f` already carry the equivalent change.
- `dotnet/sdk#57753`: new head `142aace30430b5a234e6d05f0a7920d762ece206` (04:55:56Z);
  commits include `4c9bea61609b` (narrow `win` prefix), merge of main (`254a82f370a1`), and
  `142aace30430` (exact equality `targetOS == "win"`). Copilot review at 04:55:56Z says ready
  for human approval; current check rollup has 3 known failures (`Build Insights`,
  `dotnet-sdk-public-ci`, `dotnet-sdk-public-ci (Build Monitor Helix Jobs)`; 14 success,
  1 neutral). Downstream ported exact equality: sdk feature `18efeb2517`, prep `4352e9d95d`,
  release `32491c991a`; 30/30 tests on feature/release, prep/release trees identical.
- `dotnet/runtime#139965`: unchanged head `c71af06abeee`, open/blocked, no new comments.
- `dotnet/runtime#139424`: head `186acef41a8` (trimmed ValidOS-only), open/blocked; Copilot
  review at 2026-12-29T05:58:04Z recommends approval with no open issues; awaits human.
- `dotnet/dotnet-buildtools-prereqs-docker#1863`: `dkurepa` replied 2026-12-29T07:35:00Z
  (`https://github.com/dotnet/dotnet-buildtools-prereqs-docker/pull/1863#issuecomment-8178224826`):
  internal discussions are underway about upcoming repository changes; they cannot add
  anything to `netcorenativeassets` during this period and expect something after the
  holiday season. PR remains open/blocked with the same 12 unrelated graph failures;
  mirror upload/rebuild is paused externally until after holidays.
- `dotnet/maui#42384`: still open with 0 comments/labels/assignees; `jkotas` subscribed
  2026-12-29T01:33:42Z; no disposition yet.
- x64 optional tracks unchanged: badssl strict rerun already completed and archived;
  bare-metal/KVM timing, `createdump` policy, and official x64 MAUI workload pack remain
  external/open decisions.

## 2026-12-29 OpenHarmony community RFC submission

- Submitted OpenHarmony RFC PR: https://gitcode.com/openharmony/community/pull/1831
  (`springmin/community:rfc-dotnet-openharmony-support` → `openharmony/community:master`,
  based on `31b3ddc5c421`; fork branch commits `76a48c5`, `fb403a4`, `8b3fa33`).
  File: `rfcs/20261229-dotnet-openharmony-support.md` (3 commits, 1 added file / 467 lines).
- PR state: open; companion Issue `#369` linked
  (`https://gitcode.com/openharmony/community/issues/369`); gate passed on 2026-12-30:
  `codeCheck` pass (0 issues), `format_check` success (`docs_check`/`DocCodeCheck`/
  `gn_format_check`/`api_check` all success), labels `dco检查成功`/`静态检查成功`/
  `格式化检查成功`; `waiting_on_author` removed (gate event
  `6b34e63c64650f998bf0de9e`, runlist
  `https://dcp.openharmony.cn/workbench/cicd/detail/6b34e63c64650f998bf0de9e/runlist`).
  Fix commits on fork branch: `4d3da9f` (cleared all 29 initial Minor WordsTool findings
  and normalized Markdown headings/paragraphs/bare URLs) and `9361e70` (cleared remaining
  `WordsTool.doc1` “认证” finding). Auto-assignees: `dong_jinguang`,
  `im-off-this-week`; Approver/Tester/Reviewer/Merger still unassigned; sponsor/SIG
  assignment and review/approval pending. The PAT cannot write `openharmony/community`
  PR comments (403), so any further PR comment must be posted from the web UI.
- Prepared one-page reviewer summary and paste-ready PR comment:
  `docs/plans/2026-12-29-ohos-rfc-1831-review-packet.md`. It summarizes the decisions
  requested (community home/sponsor, workload/feed/signing ownership, D5 support matrix,
  platform API/sandbox contracts, packaging/security assets, MAUI D3/D4 OpenHarmony-side
  commitments, device/CI resources, release policy) and proposes an umbrella RFC plus focused
  follow-up issues/RFCs if reviewers prefer a narrower scope.
- Next: send `[RFC]` email to `dev@openharmony.io` / CPF PMC (if not already sent) and
  request a sponsor/SIG technical review meeting; watch for review comments and approval.
  No further `start build` retrigger is needed unless the RFC is amended; frozen branches
  and tags remain untouched.

## 2026-12-30 upstream merge sweep, runtime sync, and L7 cleanup status

- `dotnet/runtime#139424` — **MERGED** 2026-12-29T23:32:34Z at
  `473acbb20b5203ea98b1035eeaf661d70e2acc8b` (add `openharmony` to
  `CommandLineHelpers.ValidOS`). Synced to runtime fork branches preserving history:
  `feature/openharmony` (`62cbc7a8c9b`), `feasibility/openharmony-x64-20261224`
  (`e9142407577`), `prep/11.0.2` (`cf0b423a0d7`), `release/ohos-11.0.2` (`41a715672af`).
- `dotnet/runtime#139965` — **MERGED** 2026-12-29T22:32:26Z
  (`Delete the ResolveReadyToRunCompilers copy from Crossgen2Tasks`); already present on
  all four runtime fork branches (`06f4bdaa290`/`ca17d272ec6`/`6c0f48c5b1b`).
- `dotnet/sdk#57753` — **MERGED** 2026-12-30T01:13:18Z at
  `233f8204131275d789a424784d967962baaf1fea`; sdk fork `feature/openharmony`,
  `prep/11.0.102`, and `release/ohos-11.0.102` already carry the adapted target-OS
  derivation (30/30 resolver tests recorded). `dotnet/sdk#57618` closed superseded; no port.
- `dotnet/arcade#17963` — **MERGED** 2026-12-29T03:50:12Z at
  `4196914442d7e31825ac24408f100a0af201b2a5`; local arcade branches equivalent
  (`TargetingPacks.BeforeCommonTargets.targets`). `#17948` rollout check remains
  11 PASS / 0 FAIL.
- L7 cleanup is intentionally not deleting overlays yet: `sdk-ohos/eng/PortableRuntimeIdentifierGraph.openharmony.json`
  and `ohos-workload/packs/.../ridgraph/` mirrors plus the `stock-crossgen2` overlay/switch
  in `sdk-ohos/eng/ohos-install/build/build-ohos-all.sh` remain until in-tree R2R/Crossgen2
  defaulting is validated on API 26 / API 22 / containers (R2R header, startup/perf,
  regression). No force-push/rebase/rewrite was performed.
- L7 validation attempt: dispatched `springmin/sdk-ohos` `ohos-full-build` run
  `52768555845` at ref `release/ohos-11.0.102` with `runtime_ref=release/ohos-11.0.2`,
  `aspnetcore_ref=release/ohos-11.0.2`, `sdk_ref=release/ohos-11.0.102`,
  `in_tree_r2r=true`, `upload_release=false`. The run failed at preflight (before any build)
  with `Microsoft.NETCore.App 11.0.2 is not installed; ... expected before the official
  11.0.2 .NET release`. Wait for official 11.0.2 packs (expected 2027-01-12), update
  `BOOTSTRAP_SDK_VERSION`/`BOOTSTRAP_RUNTIME_VERSION` and host-pack pins in
  `sdk/eng/ohos-install/versions.env`, then re-dispatch. No R2R build/device evidence yet;
  RID graph mirrors and stock-crossgen2 remain.
- L7 reference validation on 11.0.1 bootstrap (temporary branches
  `test/l7-intree-r2r-20261230` in runtime-ohos/sdk-ohos): dispatched `ohos-full-build`
  run `52852790072` with `runtime_ref=test/l7-intree-r2r-20261230` (release/ohos-11.0.1 +
  `#139424`/`#139965`), `aspnetcore_ref=release/ohos-11.0.1`, `sdk_ref=test/l7-intree-r2r-20261230`
  (release/ohos-11.0.101-r8 + `#57753`), `buildid=20261113.1`, `in_tree_r2r=true`,
  `upload_release=false`. Run completed **success** (artifact id `18286014131`, 466,835,068 B)
  and `sdk-artifact: PASS`, with in-tree markers (`PGO mibc seeded`, sfxproj crossgen2,
  out-of-tree runtime framework overlay skipped, crossgen2 probe OK). However the runtime
  framework stayed **PureIL**: the aspnetcore R2R ref scan found all 180 runtime DLLs non-R2R
  (`framework R2R: total=312 compiled=132 failed=180`), and the runtime pack nupkg is
  31,119,553 B vs the 39,940,025 B overlay baseline (tarball 17,503,042 B vs 35,244,169 B).
  In-tree R2R defaulting is therefore **not validated**; keep RID graph mirrors and
  stock-crossgen2 overlay/switch. Investigate runtime `CoreCLR.sfxproj` in-tree R2R packaging
  (and the `crossgen-framework.py` refs-vs-libdir loop) before cleanup; re-run on 11.0.2 after
  official packs.
- L7 fixes and successful reference revalidation (2026-12-31): sdk commit `88c5e3bb51` on
  `feature/openharmony` and `3cec361c99` on `test/l7-intree-r2r-20261230` fixed both causes:
  (1) pass `IN_TREE_R2R_PACK_ARGS` to the second `clr.aot+packs` build so it no longer
  overwrites the R2R CoreCLR pack with a PureIL pack; (2) make `crossgen-framework.py` scan
  `--libdir` for compile targets instead of all `refs`. Re-dispatched `ohos-full-build` run
  `52863614749` completed **success** (artifact id `18290096302`, 567,139,639 B) with
  `sdk-artifact: PASS`, `in-tree R2R` markers, and `framework R2R: compiled=132 failed=0
  total=132` (aspnetcore only). Runtime pack nupkg grew to `43,823,508 B` (from `31,119,553 B`
  PureIL / `39,940,025 B` overlay baseline) and runtime tarball to `35,181,486 B` (vs
  `17,503,042 B` / `35,244,169 B`), confirming framework R2R is now present without the
  out-of-tree overlay. Remaining L7 cleanup gate: API 26 / API 22 / container R2R header,
  startup/perf and regression validation; keep RID graph mirrors and stock-crossgen2 until
  those pass, then re-run on official 11.0.2 after packs.
- `dotnet/runtime#132866` — posted 2026-12-30 status update after explicit user confirmation:
  `https://github.com/dotnet/runtime/issues/132866#issuecomment-8222198175` (records the
  four merges, downstream sync, L7 gate, and #1863/#42384 status).
- `dotnet/dotnet-buildtools-prereqs-docker#1863` remains open/blocked: `openssl-3.5.10.tar.gz`
  mirror still 404 and maintainers paused `netcorenativeassets` uploads until after holidays;
  12 red graph legs are unrelated `apk-tools-static`/codeflow failures.
- `dotnet/maui#42384` remains open with 0 comments awaiting the MAUI API board.

## 2026-12-31 L7 in-tree R2R API/device/container validation

- Build under test: `ohos-full-build` run `52863614749` artifact `18290096302`
  (`dotnet-sdk-11.0.101-openharmony-arm64.tar.gz`, runtime pack/tarball, aspnetcore
  pack/tarball; temp refs `test/l7-intree-r2r-20261230` runtime + sdk,
  `release/ohos-11.0.1` aspnetcore, `buildid=20261113.1`, `in_tree_r2r=true`).
- Static R2R header check (PE COR20 `ManagedNativeHeader` / `RTR\0` signature, header
  27.0, flags 75 for runtime implementation images and 73 for CoreLib): in-tree runtime
  pack, runtime tarball and SDK tarball shared framework contain **101/181** R2R images
  (CoreLib + 100 implementation assemblies; R2R payload 71,543,296 B). The remaining 80
  entries are 706,048 B type-forwarding facades left PureIL; the reference installed GA
  overlay pack has 181/181 R2R (72,284,672 B R2R, +741,376 B of facade headers). AspNetCore
  pack and tarball are **132/132** R2R. All HAP benchmarks below verified the staged
  runtime payload (`libs/arm64-v8a/*.dll`): baseline 181/246 R2R vs in-tree 101/246 R2R,
  CoreLib R2R in both.
- API 26 (HAD-W32, HarmonyOS 7.0.0.136 / OpenHarmony-7.0.0.130, API26): built JIT
  `hello-maui-app` with `StartupProbe=true` using the artifact SDK/runtime pack (in-tree)
  and the installed GA `.dotnet` (baseline overlay); stock 11.0 workload Sdk pack 1.0.4
  host/shell. Valid cold starts after first-launch warmup: baseline (runs 2-4) managed
  Main→present median **443 ms**, AMS→present **1424 ms**; in-tree (runs 2-4) **447 ms**
  (+0.9%) and **1441 ms** (+1.2%); `canvas presented`, no crash. Full baseline (4 runs)
  443.5/1429 ms; in-tree valid runs 447/444/447 ms.
- API 22 (DEL-AL20, OpenHarmony-6.0.2.130, API22 band-compat): the 11.0 workload Sdk 1.0.4
  host does not load on API22 (direct reference to
  `OH_ArkUI_NativeModule_GetNativeAccessibilityProvider`, missing on API22) and the 11.0
  pack lacks app-local ICU staging. For the R2R comparison both baseline-overlay and
  in-tree 20-band JIT HAPs therefore used the Sdk 1.0.9 API22-compatible host/UI shell
  (same host/abc on both sides) and `InvariantGlobalization=true`. Managed Main→present
  median **393.5 vs 394.5 ms** (+0.25%), AMS→present **1856 vs 1831 ms** (-1.3%); all
  runs `canvas presented`, no crash. This validates in-tree framework R2R startup on the
  API22 band; API22 remains band-compat evidence, not a replacement for physical API20/23
  devices or 11.0 workload host/globalization validation.
- Containers (QEMU TCG + Podman, DockerHarmony `6.0`/`6.1`/`7.0` = API20/23/26): in-tree
  runtime full-globalization/TZ smoke passed on all bands (`GLOBPROBE cultures=819` with
  ICU72 on API20, `860` with ICU74 on API23/26; `TZPROBE ... Europe/Berlin ... tzones=419`;
  rc=0). Startup comparison in invariant mode with the same muxer/hostfxr to isolate
  framework R2R (12 alternating rounds after warmup; ASLR disabled for QEMU TCG stability)
  gave baseline vs in-tree median process ms **1310 vs 1230 (-6.1%)** API20, **1050 vs
  1090 (+3.8%)** API23, **1020 vs 1035 (+1.5%)** API26; internal init medians -7.0%,
  +4.2%, +1.4% respectively — all within the 5% regression bound.
- Outcome: L7 in-tree R2R R2R-header/startup/perf/regression validation **passed** on API
  26, API 22 band and containers. Cleanup (delete RID graph mirrors / remove
  `stock-crossgen2` overlay/switch) remains gated on the formal 11.0.2 run after official
  11.0.2 packs publish (expected 2027-01-12); no overlay/RID graph deletion, release/tag
  or upstream action was performed in this pass.

## 2026-12-31 read-only upstream recheck (no upstream changes)

- `dotnet/arcade#17948` merged 2026-12-27T22:42:57Z (see 2026-12-29 closeout above).
- `dotnet/runtime#139424` merged 2026-12-29T23:32:34Z; `dotnet/runtime#139965` merged
  2026-12-29T22:32:26Z; `dotnet/arcade#17963` merged 2026-12-29T03:50:12Z;
  `dotnet/sdk#57753` merged 2026-12-30T01:13:18Z.
- `dotnet/sdk#57618` closed unmerged (superseded by the RID/Crossgen2 target-OS derivation).
- `dotnet/dotnet-buildtools-prereqs-docker#1863` still open (5 comments); maintainer
  2026-12-29 comment says internal repository/netcorenative changes are paused over the holiday
  season and something will follow afterwards.
- `dotnet/runtime#132866` open with the 2026-12-30 status update posted
  (`issuecomment-8222198175`); `dotnet/maui#42384` open with 0 comments awaiting the API board.
- Official release tags `v11.0.2`, `v11.0.102` and `v11.0.2-openharmony` returned HTTP 404 on
  2026-12-31; official 11.0.2 packs remain expected 2027-01-12.
- No upstream PR, branch, tag or comment was modified in this pass.
