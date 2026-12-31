# Physical API 20 / API 23 device validation plan (procurement + acceptance runbook)

**Date:** 2026-12-23
**Updated:** 2026-12-31 — core physical-device gate executed via AGC Cloud Debugging; local
follow-up covered Appium/Controls gallery, permission matrix, MTP, 5-minute soak and ACL
submission.
**Status:** core API 20/23 physical-device gate **PASS** under the 2026-12-31 cloud-evidence
policy; local extended validation was additionally executed on the API 26 PC and API 22 phone
(2026-12-31). Follow-up local runs installed Appium/HarmonyOS driver, opened Controls gallery
pages on both devices (observed Entry text-input, Notifications-shell and AOT gallery-label
failures), ran the restricted-permission probe matrix, passed MTP 2/2 and 5-minute soak on both
devices, and submitted `READ_PASTEBOARD` ACL (pending Huawei review). API 22 Blazor WASM A/B
still fails on the older ArkWeb engine; device clipboard ACL acceptance remains blocked pending
ACL approval/new profile.
**Gate decision (2026-12-31):** the release gate accepts a cloud physical device with AGC Cloud
Debug logs/screenshots and signed HAP SHA-256 hashes as physical-device validation.
**Cloud execution (2026-12-31):** AGC Cloud Debugging on Pura 80 Ultra (API 20,
`OpenHarmony-6.0.0.107`), Pura 80 Ultra (API 23, `OpenHarmony-6.1.0.115`) and nova 14 Pro
(API 23, `HarmonyOS 6.1.0.117`); signed app `mauidemo.dotnet.springmin.com`. Results:
`2026-12-31-ohos-api20-api23-device-results.md`.
**Local execution (2026-12-31):** local PC device `HAD-W32`/`OpenHarmony-7.0.0.130` (API 26,
`127.0.0.1:44041`) and phone `DEL-AL20`/`OpenHarmony-6.0.2.130` (API 22,
`5NC0225C10037279`); results: `2026-12-31-ohos-local-pc-phone-test-results.md`.
**2026-12-29 local device inventory (historical):** `hdc list targets` shows only API 22 (`DEL-AL20`,
OpenHarmony-6.0.2.130, arm64) and API 26 (`HAD-W32`/`HAD-W24`, 7.0.0.136, arm64); the 2026-12-31
cloud run closed the core API 20/23 gate without local API 20/23 hardware.
**Related:** `2026-12-21-ohos-openbsd-model-reassessment-api20-23-26.md`,
`2026-12-19-ohos-dockerharmony-api-matrix.md`,
`2026-09-29-ohos-local-device-test-runbook.md`,
`2026-12-22-ohos-longterm-platform-schedule.md` (stream H).
**Release gate:** core API 20/23 physical-device validation is complete via cloud physical
devices under the gate policy above; API 22 phone proves only API 20–22 band compatibility, and
API 26 does not accept an API 20-target HAP (`code:9568297`). Extended suites not exposed by the
cloud Console remain unmeasured rather than assumed passed.

## 1. Hardware requirements and procurement/borrow checklist

| Item | API 20 device | API 23 device | Notes |
| --- | --- | --- | --- |
| OS/API level | OpenHarmony 6.0 Release / API 20 | OpenHarmony 6.1 Release / API 23 | Confirm with `hdc shell param get const.ohos.apiversion` and system version |
| Arch | arm64 | arm64 | arm32 is parked |
| Form factor | phone or tablet aligned with product target | same | Cloud run used phone devices; API 22 `DEL-AL20` remains a band-compat reference, not a substitute |
| HDC access | USB or wireless debugging enabled | same | Cloud session uses the Cloud Debug Console shell instead of local USB hdc |
| Signing | Debug/debug-profile signing materials usable on the device; ability to install a signed HostApp/CLI HAP | same | Cloud run used registered `maui demo` debug cert/profile; cloud debug accepts debug-signed HAPs |
| OS control | Developer mode; ability to unlock/keep screen awake; optional re-flash/stock build | same | Record image/build before and after tests |
| Network | Reachable for package/asset downloads or local artifact staging | same | Device may be offline; pre-stage SDK/workload/HAPs |
| Storage | Enough space for SDK/runtime/workload + HAP/logs (>= 2–3 GB) | same | Cloud images are shared retail devices; not persistent lab machines |
| Time window | 1–2 days on-site/remote lab | 1–2 days | Cloud sessions are 20–40 min shared windows; pre-stage signed HAPs |

Procurement/borrow actions:
1. Identify owner/budget/borrow source and target model/build for each API level.
2. Ask provider to keep developer mode/HDC usable and preserve exact OS build; do not re-flash
   without recording original build.
3. Prepare signing profile/debug certificate for the target bundle name; confirm `hdc install`
   of a small signed HAP before the main matrix.
4. Pre-stage artifacts: final validated SDK/workload bundle (`r8/1.0.22` for 12.0 dev or the
   relevant 11.0.2 candidate when official packs land), HostApp/AOT HAP, CLI probes, ICU/TZDIR/
   trust assets, HostApp shell/bundle design (the 2026-12-31 cloud run confirmed the non-shared
   `mauidemo.dotnet.springmin.com` bundle works on API 20/23 as well as API 22/26).
5. Record contact, device model/OS build, profile, and run date in the evidence file.

## 2. Acceptance matrix (execute per device)

**Status legend for the 2026-12-31 cloud run:** `[x]` verified in the cloud physical-device
session; `[~]` partially/scoped verified (details inline); `[ ]` not executed in the cloud
session and remains local-lab/CI work.

### A. Build/install/launch

- [x] Build HostApp/CLI with target TFM matching device API (`net11.0-openharmony20.0` / `23.0`
      or current line equivalent), static OpenSSL 3.5.10 PIC, AOT release default.
      *Cloud result:* HostApp AOT HAPs for API 20/23 were built with SDK/workload 12.0.100
      (Sdk pack 1.0.10) and static OpenSSL 3.5.10 PIC; the AOT `.so` exports
      `openharmony_app_main` and has NEEDED only `libc.so`. CLI HAP was not run in the cloud
      session.
- [x] Sign HAP with the device-accepted profile; record unsigned/signed SHA-256.
      *Cloud result:* all 12 final HAPs were signed with the registered `maui demo` debug
      certificate/profile, passed `hap-sign-tool verify-app`, and have signed and unsigned
      SHA-256 values recorded in the results doc / `haps-final.json`.
- [x] Install/launch on device; verify `openharmony_app_main`, root navigation
      (`CoreNavigationPage`), first frame rendered (screenshot/hilog).
      *Cloud result:* API 20/23 signed HAPs installed and launched; API 20 full HiLog confirms
      AOT `dlopen now=ok`, `window created (Window), content=CoreNavigationPage`, and
      `canvas presented (1276x2617)`; API 23 captured foreground state, product smoke and
      screenshot. Both HostApp `.so` payloads export `openharmony_app_main`.
- [x] Verify shell/bundle identity does not collide with preinstalled/system packages; API 20
      and 23 may differ from API 22/26 debug-shell setup.
      *Cloud result:* registered `mauidemo.dotnet.springmin.com` bundle installed/launched on
      both API bands without package collision; system packages were not modified.
- [x] Run product smoke: PlatformImage decode/EXIF/resize, Maps non-throwing handler/surface,
      BlazorWebView mount + counter interaction, draw/basic layout.
      *Cloud result:* both bands returned `[PRODUCTSMOKE] summary image=True maps=True
      blazor=True draw=True`, image `pixels=ok validation=ok metadata=ok`, Maps
      `handler=MapHandler pin=1 region=10km`, BlazorWebView
      `handler=OpenHarmonyBlazorWebViewHandler hostPage=OpenHarmonyBlazorSmoke/index.html
      component=initialized`; PlatformImage benchmark `overall=ok`. The Blazor counter touch
      interaction was not separately exercised through the cloud Console.
- [~] Run core controls smoke: Entry/Editor/Label/Button/CheckBox/Switch/Slider/Picker/
      DatePicker/TimePicker/ScrollView/CollectionView/Shell/Flyout/TableView/WebView.
      *Cloud status:* not executed in the cloud session (requires local/lab UI automation).
      *Local status (2026-12-31):* 15/16 required pages plus AbsoluteLayout opened on API 26
      PC and API 22 phone via Appium + HostApp; CheckBox/Switch/Slider drag/DatePicker/
      TimePicker/Picker (API 26)/ScrollView interactions worked, API 22 WebView loaded content
      (API 26 WebView blank); **FAIL**: Entry text input (API 22 `APP_INPUT_BLOCK` kill, API 26
      not-responding dialog), HostApp AOT gallery item labels blank, TableView has no gallery
      entry.
- [~] Run accessibility self-check (node publish/structure; external screen-reader action e2e
      remains platform-limited on current images).
      *Local status:* API 26/22 self-check probe returned status 4 (provider refused) / nodeCount
      72; also recorded as a limitation, not provider-attached pass.
- [ ] Optional: MediaElement via ArkWeb overlay/HLS on device image if MediaKit/HMS supports it.

### B. Runtime/loader/ICU/trust/tzdata

- [~] `dotnet --info` and runtime version/fingerprint; confirm AOT/static linkage (only
      `libc.so` NEEDED or documented device libs).
      *Cloud result:* probe logs report `.NET 12.0.0-dev`; HostApp AOT `.so` shows NEEDED only
      `libc.so`; CLI `dotnet --info` was not run in the cloud session.
- [x] ICU band: API 20 must select ICU 72.1 (`OpenHarmony-v6.0.0.1-Release`, cultures=819);
      API 23 must select ICU 74.2 (`OpenHarmony-v6.1-Release`, cultures=860); test environment
      can set `ICU_DATA`/`LD_LIBRARY_PATH` or use installed profile; record resolved paths.
      *Cloud result:* API 20 `cultures=819`, API 23 `cultures=860`, `invariant=False`, resolved
      `icu_data=/data/storage/el2/base/haps/entry/files/icu/`; all globalization assertions
      passed (svCmp/num/curEur/date/tr/norm/idn).
- [ ] Missing-data/invariant fallback should fail honestly (documented behavior), not crash.
      *Cloud status:* not re-run in this cloud session.
- [~] `TZDIR` bundle: `Europe/Berlin` offset `02:00`, DST=True, 419 zones; verify marker/skip
      behavior on second launch.
      *Cloud result:* both bands reported `tzdir=.../files/tzdata`, `Europe/Berlin`
      `jan=01:00:00,jul=02:00:00`, `zones=419`; the second-launch marker/skip behavior was not
      re-asserted by this probe (covered by existing API 26/container tzdata evidence).
- [x] Trust/CA bundle: `app` and `both` modes pass custom root/public negative/positive cases;
      record system CA availability on device.
      *Cloud result:* API 20 `app`/`both`: custom root positive, self/expired/wrong-host
      rejected, public negative; API 20 image has no app-visible system CA directory, so `both`
      degrades to app CA as designed. API 23 `both` uses
      `/system/etc/security/certificates` and public HTTPS `https://example.com` returned 200;
      API 23 `app` keeps public negative.
- [x] X.509: API 20/23 expected OpenSSL fallback (API 20 single-cert path/multilevel fallback,
      API 23 fallback/trust); verify status mapping (untrusted/expired) and no crash;
      API 26 sorted-chain opt-in remains API26-only.
      *Cloud result:* API 20/23 status mapping verified: system chain `PartialChain`, self
      `UntrustedRoot`, expired `NotTimeValid`; custom-root chain positive and TLS custom
      negotiated `Tls13`; no crash.
- [ ] `Process.Start`/`/exec` if applicable (hello-web) and `System.Net.Security` managed NTLM
      fallback smoke.
      *Cloud status:* not run in cloud session (Cloud Console shell has no curl/wget and no
      local hdc fport; existing API 26/CI/container evidence remains).
- [~] NativeAOT clean publish on device/clean-machine once API-20/23-compatible runtime pack
      is available; verify static crypto archive and device startup.
      *Cloud result:* pre-official HostApp AOT HAPs verified on API 20/23 cloud devices with
      static OpenSSL 3.5.10 PIC archive and device startup; on-device clean publish/CLI
      clean-machine remains existing API 26/CI evidence and will be repeated with official
      11.0.2 packs.

### C. Device/service/permission checks

- [~] Permissions grant/deny flow for FileSystem/Clipboard/Notifications/Camera/Map/Push
      (capability-dependent; record what is present on image).
      *Local status (2026-12-31):* camera/location grant (API 26) and deny (API 22) dialogs
      exercised through Appium; geocode 0 placemarks even with location granted; Map launcher
      `TryOpenAsync=False`; **Notifications FAIL** (request Denied with no dialog; shell
      `notificationManager` undefined for check/request/publish); Push unavailable (no Push Kit
      token API/entitlement). Details: `PERMISSION-MATRIX.md`.
- [~] Clipboard: write path; read only via keyboard Ctrl+V / system-allowed path; record ACL
      behavior.
      *Local status (2026-12-31):* host-side clipboard selftests pass; `ohos.permission.READ_PASTEBOARD`
      ACL submitted via `connect-api-cli` (`ret.code=0`), status **pending review (审核中, status 0)**;
      existing `maui demo prof` has no ACL, so device ACL read acceptance is blocked until granted
      and a new profile is issued.
- [ ] FileSystem/Preferences/SecureStorage data persistence across restart.
- [ ] Screen lock/battery/network/window lifecycle and `hdc` logs collection.
- [~] Record unsupported platform services explicitly (MediaKit/DRM/a11y reader/freeform
      semantics) rather than marking pass.
      *Cloud result:* recorded API 20 image's unavailable app-visible system CA directory;
      remaining service inventory was not run on the shared cloud images.

### D. Evidence to commit

- [~] Device info file: model, UDID/partial, OS build, API level (`const.ohos.apiversion`),
      kernel, signing profile/fingerprint, SDK/workload/HAP hashes.
      *Cloud result:* results doc and `device.json` captures record model/build/API/kernel;
      signing profile name/validity/SHA-256 and all signed/unsigned HAP hashes are in the
      results doc / `haps-final.json`; full UDIDs are not copied into docs.
- [x] For each matrix group: command, expected, actual, pass/fail, artifact path (log/screenshot/
      dump if any), timestamp.
      *Cloud result:* core pass/fail results, raw HiLog captures, screenshots, signed HAP
      hashes and timestamps are in `2026-12-31-ohos-api20-api23-device-results.md` and the
      evidence archive. Local extended API 26/API 22 results are in
      `2026-12-31-ohos-local-pc-phone-test-results.md` (`/tmp/opencode/local-device-tests-20261231/`).
- [x] Update `2026-12-21-ohos-openbsd-model-reassessment-api20-23-26.md` §3/§4 and create a dated
      results file `docs/plans/<date>-ohos-api20-api23-device-results.md`.
      *Done 2026-12-31:* `2026-12-31-ohos-api20-api23-device-results.md`.
- [x] Any discovered runtime/platform bug gets a separate minimal repro and owner; do not mix
      device acceptance failures with code changes in the same commit.
      *Cloud result:* no bug discovered in the tested core scope; unmeasured items remain
      unmeasured.

## 2b. Local extended validation (2026-12-31, API 26 PC + API 22 phone)

Run on the two locally attached devices with externally signed `mauidemo.dotnet.springmin.com`
HAPs (registered `maui demo` debug profile bound to both UDIDs), plus host-side tests on the
local PC. This is band/regression evidence for API 26 and API 22; it does not substitute for
API 20/23 API-level devices or change the API 21/24/25 configuration-only status.

- **Host PC tests:** PlatformImage host tests **16/16 PASS**; prebuilt
  `maui-platform-verify` headless interaction suite **PASS** (`checks=827 total=829 floor=809
  assert=True`; fresh rebuild with local SDK 11.0.101 blocked by preview
  `updated-memory-safety-rules` compiler support, not a product failure); Blazor ArkWeb host
  path tests **43/0**, a11y offline model **6**, and workload host selftests (host a11y
  table/clipboard/trust/status/environment/ICU/window-bridge, a11y-client, clipboard ACL
  acceptance stub) **all PASS**.
- **API 26 PC device:** HostApp AOT product smoke+benchmark **PASS** (`image/maps/blazor/draw`
  true, benchmark `overall=ok`); hello-web JIT full ASP.NET Core device round **PASS**
  (HTTP/1.1, h2c HTTP/2, HTTPS ALPN HTTP/2, HTTP/3, `/exec`, MVC, Razor, Blazor render,
  SignalR WebSocket, WebSocket `/ws`, DataProtection/cookie persistence across force-stop);
  Blazor A/B **PASS both** default/no-CSP (`BLZ_BOOT`+`BLZ_RENDERED`+counter click count 1);
  dynamic slots **PASS** (`web slot create=2 destroy=1`; remove/readd C; current sample has
  A/B/C only); a11y self-check probe **PASS** but reports `accessibilityStatus: 4 (custom node
  attached but provider refused)`, `accessibilityNodeCount: 72`; deeplink hot `delivered=1`
  (cold activation `delivered=0`); 1-minute soak **PASS** (PID stable, RSS 305844→309380 kB,
  no new fault).
- **API 22 phone:** HostApp AOT product smoke+benchmark **PASS**; hello-web JIT full device
  round **PASS** (same HTTP/2/HTTP/3/SignalR/Blazor/auth/DataProtection checks via hdc fport);
  dynamic slots **PASS by explicit coordinates** (`web slot create=2 destroy=1` and
  `[maui-capacity]` restore/replay markers; device-round green-button heuristic misclassified
  on 1080×2444); a11y self-check probe **PASS** (`accessibilityStatus: 4`,
  `accessibilityNodeCount: 72`); deeplink hot `delivered=1` (cold `delivered=0`); 1-minute
  soak **PASS** (PID stable, no new fault; screen entered SLEEP at minute 1); **Blazor A/B
  FAILED** for both default and no-CSP variants at render: the API 22 ArkWeb engine rejects
  .NET 11 WASM exception handling (`WebAssembly.compile(): invalid value type 'exn'`, needs
  `--experimental-wasm-exnref`), while `BLZ_BOOT` succeeds. CSP is not the cause.
- **Follow-up local runs (2026-12-31):** Appium `3.9.1` + locally built
  `appium-harmonyos-driver 1.0.1` installed and verified on both devices; Controls gallery pages
  opened on both (CheckBox/Switch/Slider drag/DatePicker/TimePicker/Picker/ScrollView interactions
  worked; **Entry text input fails** with API 22 `APP_INPUT_BLOCK` and API 26 not-responding
  dialog; HostApp AOT gallery labels blank; TableView absent; API 26 WebView blank surface);
  permission probe matrix covered camera/location grant+deny, geocode/map, notifications and
  push (**Notifications shell path fails** with `notificationManager` undefined); MTP device
  test host **PASS 2/2 on API 26 and API 22**; 5-minute soak **PASS** on both (stable PIDs, no
  fault lines; phone end RSS 238520 kB/threads 86); API 22 Blazor legacy-EH rebuild still fails
  with the same exnref/final-EH error; `READ_PASTEBOARD` ACL submitted and **pending review**.
- **Still not executed/blocked in this local pass:** device clipboard ACL read acceptance
  (pending Huawei review + new profile with ACL), TableView Controls smoke (no gallery entry),
  Entry text input pass, Notifications pass, Push token (unavailable), and API 22 Blazor WASM
  (ArkWeb engine lacks final Wasm EH).

## 3. API 21 / 24 / 25 and container status

- **API 21 / 24 / 25:** no physical devices and no official DockerHarmony tags exist; current
  evidence is configuration/MSBuild/MSBuild-band level only. Expected band mapping: API 21 ->
  ICU 72.1 / platform band 20.0; API 24–25 -> ICU 74.2 / platform band 26.0. Do not claim
  runtime-device/container support; add an evaluation-only check to the existing container
  matrix if useful (configuration-level, not OS-level). The 2026-12-31 cloud API 20/23 run does
  not change API 21/24/25 status.
- **Containers already covered:** API 20 (`6.0` + ICU 72.1), API 23 (`6.1` + ICU 74.2), API 26
  (`7.0` + ICU 74.2) userland/loader/CLI/TZDIR/trust, plus API 22 physical-device band
  compatibility; these do **not** replace the API 20/23 HAP/ArkUI/Ability/OS-sandbox gates
  (now covered at core level by the 2026-12-31 cloud physical-device run) or the unmeasured
  extended suites.

## 4. Execution status / trigger

Core cloud physical-device execution completed 2026-12-31 (see
`2026-12-31-ohos-api20-api23-device-results.md`). Keep this runbook for the extended local-lab
matrices and for the official 11.0.2 revalidation after the 2027-01-12 expected packs. Preserve
11.0.2 release branch history; do not force-push or rewrite it while preparing or executing
this plan.

## 5. 2026-12-29 / 2026-12-31 11.0.2 arm64 release-gate preparation

**Readiness (updated 2026-12-31):** the core physical API 20/23 gate is **closed by the accepted
cloud physical-device run** (results above). Official 11.0.2 runtime/aspnetcore packs are still
awaited (expected 2027-01-12), so the 11.0.2-specific artifact gates below remain pending; the
pre-official cloud run used 12.0.100/Sdk 1.0.10 for probes/HostApp and 11.0.1 packs for L7.
Local device inventory still shows only API 22 (`DEL-AL20`, OpenHarmony-6.0.2.130, arm64) and
API 26 (`HAD-W32`/`HAD-W24`, 7.0.0.136, arm64).

### 5.1 Preconditions and artifact record

- [ ] Confirm official 11.0.2 packs and final signed SDK/workload/HAP/CLI artifacts; record
      source branch commits and SHA-256 for SDK tarball, workload bundle, runtime packs,
      HostApp/CLI HAPs and self-sign payloads.
- [~] For each device, record model, UDID, API (`const.ohos.apiversion`), full OS build,
      architecture, signing profile/fingerprint, free storage and screen-unlock state:
      ```sh
      hdc list targets
      hdc -t <id> shell param get const.ohos.apiversion
      hdc -t <id> shell param get const.product.model
      hdc -t <id> shell param get const.ohos.fullname
      hdc -t <id> shell uname -m
      ```
      *Cloud result:* model/OS build/API/arch/kernel and signing profile are recorded in the
      results doc; full UDID/free-storage/screen-unlock state were not exposed through the
      cloud Console.
- [~] Install the signed HostApp/CLI HAP with a clean bundle identity; verify first launch
      and `hdc` log capture before running the matrix.
      *Cloud result:* signed HostApp installed/first-launched on API 20/23 with clean registered
      bundle identity; CLI HAP not run. Official 11.0.2 artifacts remain unchecked.

### 5.2 Gate A — static OpenSSL 3.5.10 LTS + PIC

- [ ] Installed shim reports `OpenSSL 3.5.10` and `$compiler:` contains `-DOPENSSL_PIC`;
      `sh eng/ohos-install/tests/test-openssl-pic-guard.sh` PASS; no `no-shared` build.
      *Cloud note:* HostApp AOT `.so` verified NEEDED only `libc.so` and static OpenSSL 3.5.10
      PIC asset used, but the official 11.0.2 installed-root shim probe remains for the
      official-pack revalidation.
- [ ] From `sdk-ohos`, run the parallel probe on the installed root:
      ```sh
      sh eng/ohos-install/tests/crypto-probes/run-crypto-probes.sh \
        --dotnet-root <installed-root> --workers 8 --iterations 8
      ```
      Require parallel `exportpar`/`keygenpar`/`x509par` passes twice (and TLS 1.3 +
      system-CA positive check when network is available; `--no-tls` for offline labs).
- [ ] Record shim path/hash, probe counts, failure logs and device network state.

### 5.3 Gate B — R2R / crossgen2

- [ ] Publish/ReadyToRun-build a device-targeted sample for the API band with
      `PublishReadyToRun=true`; verify build log/target metadata resolves
      `Crossgen2Tool.TargetOS=openharmony` and `TargetArch=arm64`, and source-only override
      propagation (`TargetOS=linux-musl` -> `Crossgen2TargetOS=linux`) where applicable.
      Full compile still waits for the official 11.0.2 crossgen2 pack; the SDK
      `ResolveReadyToRunCompilers` tests/target harness already cover property derivation.
- [~] Install/launch the R2R HAP; capture `hdc hilog` and check startup/R2R execution with no
      fallback errors; record assembly/R2R metadata and cold-start observations.
      *Cloud result (pre-official):* API 20/23 L7 baseline 181/246 R2R vs in-tree 101/246 R2R;
      4-run Main→present medians baseline 451.0 vs in-tree 459.5 ms (+1.9%) API 20 and
      501.0 vs 506.5 ms (+1.1%) API 23 (`canvas presented`, no crash, within 5% bound).
      Official 11.0.2 R2R gate remains pending.

### 5.4 Gate C — NativeAOT / static archive

- [ ] Clean-publish a NativeAOT sample with official 11.0.2 packs; verify expected
      `libs/arm64-v8a` payload shape, static OpenSSL archive linkage (`readelf`/NEEDED) and no
      unintended dynamic CoreCLR dependency.
- [~] Install/launch; capture TLS/HTTP smoke and `hdc` logs; record HAP/payload SHA-256.
      *Cloud result (pre-official):* HostApp AOT product smoke+benchmark passed on API 20/23
      (`image/maps/blazor/draw` all true, `PRODUCTBENCH overall=ok`); logs/screenshots and
      signed HAP hashes recorded. Official 11.0.2 NativeAOT clean publish remains pending.

### 5.5 Gate D — runtime/platform matrix

- [~] Execute §2 B/C on both API 20 and API 23: ICU band (72.1 vs 74.2), `TZDIR` 419 zones,
      trust `app`/`both` positive+negative, X.509 fallback, MTP/Kestrel JIT, NativeAOT,
      permissions/clipboard/filesystem/window lifecycle.
      *Cloud result (core subset):* ICU band, TZDIR offsets/zones, trust app/both, X.509
      fallback and NativeAOT HostApp smoke/bench passed on API 20/23. MTP/Kestrel JIT,
      `Process.Start`/hello-web, NTLM, permissions, clipboard, filesystem persistence and
      window lifecycle were not measured in the cloud Console and remain unmeasured/not pass.
- [ ] Record unsupported platform services explicitly as `未测/不支持`, never as pass.
      *Cloud note:* API 20 app-visible system CA directory absence is recorded as a platform
      limitation; remaining service inventory remains lab work.

### 5.6 Evidence and sign-off

- [x] Create `docs/plans/<date>-ohos-api20-api23-device-results.md` with one row per device
      check: command, expected, actual, pass/fail/unmeasured, artifact path, timestamp.
      *Done:* `2026-12-31-ohos-api20-api23-device-results.md` plus archive and signed HAP
      manifest; extended unmeasured checks are listed as scope gaps.
- [x] Keep failures as separate minimal repros/owners; do not mix device acceptance failures
      with code changes in the same commit.
      *Cloud result:* no failure in the tested core scope; no source changes mixed in.
- [x] Core physical API 20/23 gate closed 2026-12-31 by accepted cloud physical-device
      evidence on both bands; official 11.0.2 release-specific revalidation is still required
      after official packs publish (expected 2027-01-12), and the extended local-lab matrix
      remains open.
