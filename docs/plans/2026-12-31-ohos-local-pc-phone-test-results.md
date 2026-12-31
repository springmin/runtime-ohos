# Local PC / phone extended test results (2026-12-31)

**Status:** local extended validation run completed on the local PC API 26 device and the local
API 22 phone. Results are recorded as local-device/band-compat evidence and do not replace the
API 20/23 cloud physical-device core gate or the API 22/26 earlier device matrices.

**Follow-up (2026-12-31):** Appium + HarmonyOS driver installed and verified; HostApp Controls
gallery pages opened on both devices with several interactive checks passing and observed
Entry-text-input / Notifications / HostApp-AOT binding failures; permission probe matrix run
(camera/location grant+deny passed, Map launch false, Notifications failed in shell,
geocoding 0 placemarks, Push unavailable); MTP device test host passed 2/2 on both devices;
5-minute soak passed on both; API 22 Blazor legacy-EH build still fails; ACL application
`ohos.permission.READ_PASTEBOARD` submitted via Huawei CLI/console and is pending review. Local
test HAPs were uninstalled from both devices at the end of the run.

## Devices

| Role | hdc target | Hardware / OS | Identity |
|---|---|---|---|
| Local PC device (API 26) | `127.0.0.1:44041` | HAD-W32 / HAD-W24 software `7.0.0.136(SP7C00E100R13P5)`, `OpenHarmony-7.0.0.130`, API 26, arm64 | UDID `8CC049C567C6C5331AD565DBD05BE99F0FC1112F444B04CB49A8387321618054` |
| Phone (API 22) | `5NC0225C10037279` | DEL-AL20, `OpenHarmony-6.0.2.130`, API 22, arm64 | UDID `AE871664412D52B73EAD27C9618F412E07872B45943937EC1AD5C9AB8A955FE0` |

Signing used the registered `maui demo` debug profile (`mauidemo.dotnet.springmin.com`, bound to
both UDIDs) via `ohos-workload/scripts/sign-for-device.sh --external`. Test HAPs were removed from
both devices after the run (only the pre-existing unrelated `com.flectar.mail*` packages remain).

## Host PC tests

| Test | Result |
|---|---|
| `maui-ohos/eng/openharmony/run-platformimage-tests.sh` (`PLATFORMIMAGE_TEST_TFM=net11.0`, `LD_LIBRARY_PATH=~/.harmonybrew/lib` for ICU) | **PASS 16/16** |
| `ohos-workload/test/maui-platform-verify` prebuilt headless interaction suite (`dotnet bin/Debug/net11.0/verify.dll`) | **PASS** `checks=827 total=829 floor=809 assert=True`; fresh rebuild with local SDK 11.0.101 is blocked by the preview `updated-memory-safety-rules` C# compiler feature (CS8652/CS9389), not a product-code failure |
| `test/hello-blazorwasm/arkts-host/test/run-tests.sh` | **PASS 43/0** |
| `test/a11y-client` node offline tests | **PASS 6 checks** |
| `selftest-host-a11y-table.sh` | **PASS 14/0** |
| `selftest-host-clipboard.sh` | **PASS 10/0** |
| `selftest-host-trust.sh` | **PASS 9/0** |
| `selftest-host-status.sh` | **PASS 11/0** |
| `selftest-host-environment.sh` | **PASS 12/0** |
| `selftest-host-icu.sh` | **PASS 9/0** |
| `selftest-host-window-bridge.sh` | **PASS 12/0** |
| `selftest-a11y-client.sh` | **PASS 12/0** |
| `selftest-clipboard-acl-accept.sh` | **PASS 111/0** |

## Local PC device (API 26)

| Test | Result |
|---|---|
| HostApp AOT product smoke + benchmark (`hostapp-api23-v3-signed.hap`) | **PASS**: `image=True maps=True blazor=True draw=True`, pixels/validation/metadata ok; bench `downsize=47ms resize=106ms saveJpeg=109ms jpegPng=397ms overall=ok`; screenshot captured |
| hello-web JIT ASP.NET Core device test (`hello-web-jit.hap`, bundle `demo.example.com`) | **PASS**: HTTP/1.1 `/`, health, h2c HTTP/2, HTTPS ALPN HTTP/2, HTTP/3 (`http_version=3`), `/sha1`, `/exec` (`exec-ok||0`), MVC `/api/ping`, Razor, Blazor render, SignalR `/hub` WebSocket, Blazor negotiate, `/diagnostics` (`rid=openharmony-arm64`, framework `.NET 11.0.1`, `quic=true`, `http3=true`), WebSocket `/ws`; cookie auth + DataProtection round-trip and key/cookie persistence after force-stop/restart |
| device-round Blazor A/B (`default` + `-nocsp`, bundle `mauidemo.dotnet.springmin.com`) | **PASS both**: `BLZ_BOOT` + `BLZ_RENDERED`; counter click `Current count: 1` on both variants |
| device-round dynamic slots | **PASS**: `web slot create=2`, `destroy=1`; remove/readd C observed. Current sample UI only exposes A/B/C; legacy D/E buttons not present (`capacity_raw=0`) |
| a11y self-check (after closing overlapping `demo.example.com` window) | **PASS probe**: dialog read `accessibilityStatus: 4 (custom node attached but provider refused)`, `accessibilityNodeCount: 72`; recorded as platform/provider limitation, not provider-attached |
| deeplink `app://media/probe` | hot activation **delivered=1**; cold activation logged `delivered=0` (subscriber active after cold start) |
| 1-minute soak | **PASS**: pid `10249` stable, RSS 305844→309380 kB, threads 70→66, no new fault, AWAKE |

## Phone (API 22)

| Test | Result |
|---|---|
| HostApp AOT product smoke + benchmark (`hostapp-api20-v3-signed.hap`) | **PASS**: `image=True maps=True blazor=True draw=True`, pixels/validation/metadata ok; bench `downsize=44ms resize=107ms saveJpeg=81ms jpegPng=455ms overall=ok`; screenshot captured |
| hello-web JIT ASP.NET Core device test (bundle `mauidemo.dotnet.springmin.com`, fport 5080/5081/5443) | **PASS**: HTTP/1.1, h2c HTTP/2, HTTPS HTTP/2, HTTP/3 (`http_version=3`), `/sha1`, `/exec`, MVC, Razor, Blazor render, SignalR WebSocket, Blazor negotiate, diagnostics (`quic=true/http3=true`), WebSocket `/ws`; cookie auth + DataProtection round-trip and persistence after force-stop/restart |
| device-round Blazor A/B (`default` + `-nocsp`) | **FAIL both**: `BLZ_BOOT=True`, `BLZ_RENDERED=False`. ArkWeb on this API 22 image rejects .NET 11 WASM exception handling: `This browser/engine doesn't support WASM exception handling` / `CompileError: WebAssembly.compile(): invalid value type 'exn', enable with --experimental-wasm-exnref @+1282`. CSP on/off behaves identically (not a CSP/page-path failure) |
| dynamic slots | **PASS manual explicit coordinates** (device-round green-button heuristic assumes a 3120-wide window and misclassified on 1080×2444): `web slot create=2`, `destroy=1`, `[maui-capacity]` restore/replay slot 2 markers present |
| a11y self-check | **PASS probe**: dialog read `accessibilityStatus: 4 (custom node attached but provider refused)`, `accessibilityNodeCount: 72` |
| deeplink `app://media/probe` | hot activation **delivered=1**; cold activation `delivered=0` |
| 1-minute soak | **PASS**: pid `12228` stable, RSS 361176→288084 kB, threads 85→89, no new fault; screen entered SLEEP at minute 1 but process remained alive |

Notes:
- An OTA system dialog (`软件更新 ... 6.1.0.135 SP9`, buttons 下载并安装/详细信息/稍后) popped
  over early phone runs; it was dismissed with `稍后` before the final runs.
- Phone Blazor failure is an ArkWeb engine capability issue on `OpenHarmony-6.0.2.130`; it is
  not a signing or page-path failure.
- Host PC `maui-platform-verify` was executed from the existing prebuilt binary because the local
  .NET 11.0.101 compiler does not support the current slice's preview memory-safety rules; the
  API 26/22 device results used externally signed cloud-line HAPs (`l7-api23-baseline-signed.hap`,
  `l7-api20-baseline-signed.hap`, versionCode 2320/2020) and a locally built `hello-web` JIT HAP.

## Follow-up local validation (2026-12-31, same devices)

### Appium / HarmonyOS UI driver

- Installed Appium `3.9.1` under `/tmp/opencode/local-device-tests-20261231/appium-ohos` and built
  `zhihu/appium-harmonyos-driver` `1.0.1` locally (not published on npm; dependency
  `hypium-driver ^6.0.7201`). Installed the driver from the local source into isolated
  `APPIUM_HOME=/tmp/opencode/local-device-tests-20261231/appium-home`; server started at
  `http://127.0.0.1:4723` and reports `harmonyos@1.0.1`.
- Verified real WebDriver sessions on both devices with `platformName=harmonyos`,
  `appium:automationName=harmonyos`, `appium:udid=<device>`: session create/delete, native layout
  source, screenshot, coordinate `mobile: clickGesture`, `mobile: desktop` gestures,
  `mobile: inputText`, `mobile: terminateApp`/`activateApp`, and clicking native permission
  dialog buttons by their system node IDs/coordinates.
- Appium's element tree for `mauidemo.dotnet.springmin.com` exposes only the ArkUI window shell
  and hidden text input because the MAUI a11y provider remains status `4` (provider refused);
  MAUI controls are therefore driven by coordinates/screenshots. No OpenHarmony-targeted
  `TestCases.*.Tests` project exists in `maui-ohos` (only platform-specific Android/Mac/WinUI/iOS
  test projects plus `TestCases.HostApp`), so the Controls gallery was driven directly through
  Appium.

### Controls gallery smoke (HostApp cloud-signed HAPs)

- Opened 15 of 16 required Controls pages plus AbsoluteLayout Feature Matrix (16 gallery
  screenshots) on **both** API 26 PC and API 22 phone by row index in `CorePageView` (gallery
  row labels are blank in the AOT HostApp build, though rows remain hit-testable; this is an
  observed AOT binding issue in the sample app): AbsoluteLayout Feature Matrix, Button,
  CheckBox, CollectionView, DatePicker, Editor, Entry, Flyout Feature Matrix, Label, Picker,
  ScrollView, Shell Feature Matrix, Slider, Switch, TimePicker and WebView galleries.
  `TableView` has no gallery entry in `CorePageView` and was not covered.
- Interactive checks: CheckBox toggle changed state on both devices; Switch toggle changed state
  on both; Slider required a drag (tap alone did not change) and changed value on both;
  DatePicker and TimePicker opened native/MAUI pickers on both; Picker dropdown opened with items
  on API 26 via the gallery picker (feature-matrix page rendered on both); ScrollView scrolled on
  both; WebView Gallery loaded `github.com/dotnet/maui` content on API 22 phone while API 26
  showed a blank white WebView surface; Shell/Flyout Feature Matrix pages rendered.
- **Entry text-input failure:** focusing Entry Gallery on API 22 and sending text via Appium
  (`uitest` input) caused `APP_INPUT_BLOCK` and the system killed the app (log shows key events
  followed by `NotifyAppFault:APP_INPUT_BLOCK, processExit:1` and `kill ... APP_INPUT_BLOCK`).
  On API 26, typing into HostApp's search Entry displayed the text then raised the system
  "Controls.TestCases.HostApp没有响应" (not responding) dialog. Text input is **not** a pass.

### Restricted-permission grant/deny matrix

- Built a dedicated probe copy of `hello-maui-app` with `app://perm/<op>` routes and non-ACL
  declarations (`network;location;calendar;bluetooth;print` + `CAMERA;MICROPHONE`), signed with
  the registered `maui demo` profile. Detailed log: `/tmp/opencode/local-device-tests-20261231/PERMISSION-MATRIX.md`.
- **API 26 PC:** camera `check-before=Denied` → system dialog → allow → `request=Granted
  check-after=Granted`; location `Denied` → dialog `本次使用允许/始终允许/不允许` → allow →
  `request=Granted check-after=Granted`; geocode `placemarks=0`; map `TryOpenAsync opened=False`;
  notifications `request=Denied` (no dialog).
- **API 22 phone:** camera dialog → deny → `request=Denied check-after=Denied`; location
  vertical dialog (`本次使用允许/仅使用期间允许/不允许`) → deny → `request=Denied
  check-after=Denied`; geocode after deny `placemarks=0`; notifications `request=Denied`;
  `show-notification` managed returned `ok=True` but shell failed; push unavailable.
- **Bugs/limitations found:** shell notification path fails on this image with
  `Cannot read property isNotificationEnabledSync of undefined` / `requestEnableNotification of
  undefined` and `notification publish failed: Cannot read property publish of undefined`
  (`@kit.NotificationKit` dynamic import does not expose `notificationManager`); geocoding
  returned no placemarks even with location granted on API 26; Map launcher dispatched `False`;
  Push Kit token API/AGC entitlement is absent. These are recorded as failures/unavailable, not
  passes.

### MTP device test host (Microsoft.Testing.Platform / xUnit v3)

- Built a two-test xUnit v3 project (`net12.0-openharmony26.0`) with SDK 12.0.100/workload
  1.0.10 (test host device assemblies included), package `mauidemo.dotnet.springmin.com`,
  externally signed with the `maui demo` debug profile (unsigned HAP also had to be externally
  signed; SDK auto-sign was rejected with `9568257 fail to verify pkcs7 file`).
- Ran `dotnet test -c Release --no-build -p:OpenHarmonyTestDeviceId=<device>`; the proxy
  installed the HAP, forwarded port 27183, ran both tests on device, and uninstalled it:
  - API 26 PC: **PASS** `total: 2, failed: 0, succeeded: 2` (4.620 s).
  - API 22 phone: **PASS** `total: 2, failed: 0, succeeded: 2` (8.234 s).
  Evidence: `/tmp/opencode/local-device-tests-20261231/mtp-device-test/test-pc.log`,
  `test-phone.log`, `sign.log`.

### Long soak (5 minutes)

- `/tmp/opencode/local-device-tests-20261231/soak-extended/` sampled both devices every 30 s
  (11 samples, 14:49:53–14:55:10) with the locally built `hello-maui-app` JIT probe HAP.
- API 26 PC: **PASS** PID `20973` stable across all 11 samples, RSS 303404→312052 kB (range
  302172–315284 kB), threads 64–73, no fault lines (`fault-hilog-pc.txt` empty).
- API 22 phone: **PASS** PID `35869` stable across all 11 samples (mostly sleeping), end RSS
  238520 kB / threads 86 (the on-device CSV sampler's `awk` was unavailable, so per-sample
  RSS/threads are absent; start/end PID identity and no fault lines confirmed); no fault lines
  (`fault-hilog-phone.txt` empty).

### API 22 Blazor WASM legacy-EH attempt

- Clean-published `hello-blazorwasm` with `-p:WasmEnableExceptionHandling=false
  -p:WasmEnableSIMD=true` (`PublishTrimmed=false`, `InvariantGlobalization=true`), packed/signed
  a probe HAP, installed and launched on API 22 phone.
- Result: **still FAIL** — `BLZ_BOOT` succeeds, then `dotnet.runtime.js` reports
  `Assert failed: This browser/engine doesn't support WASM exception handling` and
  `CompileError: WebAssembly.compile(): invalid value type 'exn', enable with
  --experimental-wasm-exnref @+1282`; `BLZ_RENDERED` absent. The API 22 ArkWeb engine limitation
  remains.

### Clipboard ACL application (`ohos.permission.READ_PASTEBOARD`)

- Authenticated `connect-api-cli` via browser Huawei OAuth (token cached, expires 59m,
  auto-refresh enabled). `provision acl-eligible` returned 82 permissions including
  `ohos.permission.READ_PASTEBOARD` (id `bec30d1ebac0497b95`, `system_basic`, `user_grant`,
  scene `acl,privacy`, devices `全部`).
- Submitted `provision acl-apply --app-id 6917619191853731730 --acls acls.json` with a truthful
  clipboard-read reason (first attempt rejected: reason must be 1–256 chars; shortened to 172
  chars, then `ret.code=0, msg=success`).
- Status: `provision acl-status` returns
  `{"aclPermissionList":[{"name":"ohos.permission.READ_PASTEBOARD","status":0}]}` — CLI maps
  status 0 to `pending-review`; `acl-query` is empty; browser ACL console page shows status
  **审核中** (updated `2026-12-31 15:17:34`), screenshot `acl/acl-page.png`, text
  `acl/acl-page.txt`.
- Existing profile `maui demo prof` (id `2110832732660625216`) has both local UDIDs but no ACL;
  no new profile was created because the ACL is not yet granted. Device clipboard ACL read
  acceptance (`clipboard-acl-accept.sh --build --sign external`) remains **blocked pending
  review/approval** and a new signed profile containing the ACL.

## Defect-fix follow-up (2026-12-31 evening, same devices)

The failures above were triaged and fixed in the `ohos-workload` host/shell and the
`maui-ohos` platform slice; the same local PC (API 26) and phone (API 22) were re-tested with
locally built SDK 12 HAPs carrying the rebuilt host and ArkTS shell.

### Fixes

- **Shell lazy kit imports:** every remaining dynamic `await import('@kit.X')` in the UI shell
  was replaced by `import lazy { ... } from '@kit.X'` (API 18 compatible), so the compiler emits
  concrete `@ohos:*` imports instead of unresolved kit module objects. `modules.ui.abc`
  (642012 B, sha256 `202f175d11cae08a19fa873a7b06a90df97f96c7e5ac7ff4627f13082389bebe`) and the
  rebuilt headless `modules.abc` (29708 B) plus `abc-provenance.json` were installed into
  preview.22/23/24 and 1.0.3; `--check-sources` and `--check-pack-abc` pass.
- **Host same-JS-thread deadlock:** `HostCallJs` now invokes the retained shell callback
  directly when already on the ArkTS/JS thread (keeping the TSFN path for other threads), and
  `HostSinkReset` releases the callback `napi_ref`. This removes the 5 s self-deadlock that
  froze `OpenHarmonyEntryHandler.SetFocus` and the synchronous ability/notification/geocode/
  flashlight/share callbacks.
- **WebView/overlay sizing:** `OpenHarmonyWebViewHandler`, `OpenHarmonyHybridWebViewHandler`
  and `OpenHarmonyMediaElementHandler` now honour an explicit `HeightRequest` instead of
  capping the desired height at 400 DIP.
- **HostApp AOT gallery:** `CorePageView` uses typed lambda bindings (source-generated) so the
  gallery labels are retained under NativeAOT; added a `TableView Gallery` entry/page.
- **Post-merge build repairs:** restored the HostApp BlazorWebView project reference and
  reflection JSON switch, restored the `OPENHARMONY` Blazor service registration, updated the
  OpenHarmony package handler partial to the new `StartWebViewCore(IServiceProvider,
  BlazorWebViewHostPage)` contract, and added a dual-shape corner-radius conversion (works with
  both the 11.0 packages and the merged in-tree per-corner `CornerRadius` API).

### Device re-validation

- **API 26 PC:**
  - Entry focus/typing works end to end (`bigentry text ... value='hello word'`, no
    `THREAD_BLOCK_3S`/`APP_INPUT_BLOCK`).
  - Notifications: `request=Granted`, `check=Granted`, `publish=True`; status line reports
    `battery ... package=mauidemo.dotnet.springmin.com version=1.0.0 build=1`.
  - Geocoding after location grant: `geocode count=1 first='上海市||中国'`.
  - Map/launcher/share/flashlight re-check: `map tryopen=True`, `launcher tryopen=True`,
    `sharetext done`, `flashlight supported=False` (no torch on this PC) with on/off no-throw.
  - WebView: probe page and HostApp `WebView Gallery` visibly render GitHub content (title
    `web navigated https://github.com/dotnet/maui`); the previous blank surface was not
    reproduced once the window was foreground and the fixed shell/host were used.
  - HostApp AOT (`hostapp-aot-fixed-signed.hap`, sha256
    `ddc191a9830e11c9491677f6479cebac0ff0643407d2d6bc2699d3a1dad18f9c`): gallery row labels
    are visible; `TableView Gallery` opens and renders Settings (`Text row`/`Detail`/`Switch
    row`) and Values (`Row 1`–`Row 3`).
- **API 22 phone:**
  - Entry focus + Appium `inputText('hello')` delivers `h/he/hel/hell/hello` with the app
    PID alive and no `APP_INPUT_BLOCK`/`THREAD_BLOCK`.
  - Geocoding: location permission dialog granted → `geocode count=1 first='上海市||中国'`.
  - Map/launcher/share/flashlight: `map tryopen=True`, `launcher tryopen=True`,
    `sharetext done`, `flashlight supported=True` with on/off logs.
  - Notifications: the shell now reaches `notificationManager` (no more `undefined` property
    errors); `request` returns Denied with shell log `Notification disabled`, and `publish`
    dispatches host-side (`publish=True`) but shell logs `notification publish failed:
    Notification disabled`. This device's notification enablement state is disabled (the
    enable dialog was not shown); API 26 proves the shell/host path when enabled.
  - HostApp AOT (`hostapp-aot-fixed-phone-signed.hap`, sha256
    `bad48b6eb128225754927adcd5e31988b27e97b7d80f69ac333aa4683a476dbb`): gallery row labels
    are visible; `TableView Gallery` opens and renders the same Settings/Values rows.
  - WebView on this API 22 phone: the earlier HostApp gallery loaded GitHub content; the
    follow-up probe with the height fix remained on a white loading surface while the page
    was still `Navigating` (network stall on the phone in this run), so the phone visual
    re-check is recorded as **not re-confirmed** after the sizing change.

### Host/shell checks after the fixes

- `selftest-host-status` 11/0, `selftest-host-window-bridge` 12/0,
  `selftest-host-environment` 12/0, `selftest-host-icu` 9/0, `selftest-host-clipboard` 10/0,
  `selftest-host-trust` 9/0, `selftest-host-a11y-table` 14/0, `selftest-a11y-client` 12/0.
- `build-arkts-shell.sh --check-sources`, `--check-pack-abc` pass.
- ACL `ohos.permission.READ_PASTEBOARD` status still `0` (pending review); no ACL profile yet.

## Not executed / remaining gaps

- Device-level clipboard ACL read acceptance: ACL application is pending Huawei review
  (`审核中`, status 0); no profile carrying `READ_PASTEBOARD` yet. Host-side clipboard/ACL
  selftests pass.
- `TableView` Controls smoke: no gallery entry in `CorePageView`; not run.
- Entry text-input smoke on device: API 22 `APP_INPUT_BLOCK` kill; API 26 not-responding dialog.
- Notifications permission/publish: shell `notificationManager` undefined (permission denied;
  publish host `ok=True` but shell publish failed).
- API 22 Blazor WASM remains blocked by the old ArkWeb engine lacking final WASM exception
  handling (legacy-EH publish still emits/requires exnref in the runtime).
- Full MAUI Appium `TestCases` UITests project is not available for OpenHarmony in this fork;
  Appium direct device automation and coordinate-driven gallery smoke were used instead.
- Push Kit token API/entitlement is absent in this slice/profile; Map launcher/geocoder did not
  dispatch/answer.

## Evidence paths

- `/tmp/opencode/local-device-tests-20261231/RESULTS.md` (full local summary)
- `api26-pc/`, `api22-phone/`: HostApp logs/screenshots/hashes.
- `api26-pc-hello-web/`, `api22-phone-hello-web/`: hello-web logs, signed HAP hashes.
- `api26-pc-round-blazor2/`, `api26-pc-round-extended/`, `api26-pc-round-a11y2/`,
  `api22-phone-round-blazor/`, `api22-phone-round-extended3/`,
  `api22-phone-a11y-tester/`, `api22-phone-manual-slots-a11y/`: device-round/tester-run raw
  reports, hilogs, screenshots and archives.
- `host-selftests/`, `local-platformimage-host.log`, `maui-platform-verify-run.log`,
  `blazor-host-node-tests.log`: host-side logs.
- `appium-server.log`, `appium-ohos/`, `appium-harmonyos-driver/`, `appium_*.mjs`: Appium
  server/driver logs and automation scripts.
- `api26-*-gallery.png`, `api22-*-gallery.png`, `api26-controls-contact-sheet.png`,
  `api22-controls-contact-sheet.png`, `api26-controls-interact-sheet.png`,
  `api22-controls-interact-sheet.png`, `api2*-perm-*.png/xml`: controls smoke screenshots,
  interaction results and permission dialogs.
- `PERMISSION-MATRIX.md`, `perm-probe/`: permission probe summary, signed HAPs and build/sign
  logs.
- `mtp-device-test/`: MTP device test project, signed HAP, `test-pc.log`, `test-phone.log`,
  `sign.log`.
- `soak-extended/`: 5-minute soak CSVs, `meta-pc.txt`, `meta-phone.txt`, `fault-hilog-*.txt`.
- `blazor-legacyeh/`: legacy-EH publish, pack, sign logs/HAP and `phone-loaded.png`.
- `acl/`: ACL eligible/apply/status/query JSON, `acls.json`, `acl-page.txt` and
  `acl-page.png`.
