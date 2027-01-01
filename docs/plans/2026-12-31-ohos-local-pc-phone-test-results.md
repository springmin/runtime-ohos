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

## Follow-up validation batch 2 (2026-12-31 evening)

### 1. PublicAPI baselines synced (no analyzer suppression)

- Updated `net-openharmony/PublicAPI.Unshipped.txt` for Core, Controls.Core and
  BlazorWebView with the post-merge public surface (`CornerRadius` per-corner changes,
  `IInputBorder`/`ISearchBarClearButtonVisibility`/`IWebViewRequestDelegate`,
  `BlazorWebView.AppType`/`AppRootElementId`/`SetAppType<TApp>` etc.).
- `Core`, `Controls.Core`, `Microsoft.AspNetCore.Components.WebView.Maui` and the HostApp AOT
  publish all build **without** `-p:WarningsNotAsErrors=RS0016;RS0017` (0 RS0016/RS0017
  warnings).

### 2. Host binaries synced in local preview packs

- The rebuilt signed host (`sha256
  efd4cb91d73bec9582be2f6c7c75f3cf3bbe92e1b6c179228d38f77ec9eb17a4`) was copied into the
  local gitignored `hosts/arm64-v8a` directories of preview.22, preview.23, preview.24,
  preview.28, preview.31, 1.0.0 and 1.0.3; the installed SDK 12 pack 1.0.10 and SDK 11 pack
  1.0.4 already carry the same binary.

### 3. Post-merge regression gates

- **OpenHarmonyProductSmoke (after merge):**
  - API 26 PC: `summary image=True maps=True blazor=True draw=True
    mapHandler=MapHandler blazorHandler=OpenHarmonyBlazorWebViewHandler` (`blazor component
    initialized`).
  - API 22 phone: same `image=True maps=True blazor=True draw=True` summary and
    `OpenHarmonyBlazorWebViewHandler` component initialized.
- **MTP device test host rebuilt with SDK 12.0.100 / pack 1.0.10 + new host and externally
  signed** (`OpenHarmonyTest1-signed.hap` sha256
  `afed81f2235d5e8a540da6a35b6346e461708f565975f5f87fd04ca3e3748d08`):
  - API 26 PC: **PASS** `total 2, failed 0, succeeded 2` (5.4 s).
  - API 22 phone: **PASS** `total 2, failed 0, succeeded 2` (8.6 s).
- **5-minute soak (superseded baseline):** the earlier pre-final-host run
  (`/tmp/opencode/fix-tests/soak-followup/`, PID `65097` PC / `10930` phone) was replaced by
  the 2027-01-01 final-host soak recorded under “Release-line sync (12.0 / 1.0.24) and
  final-host soak (2027-01-01)” below.
- **Host/shell checks:** all 9 `selftest-host-*.sh` scripts pass (a11y-table 14/0, asset
  12/0, clipboard 10/0, environment 12/0, icu 9/0, registry 6/0, status 11/0, trust 9/0,
  window-bridge 12/0); `build-arkts-shell.sh --check-sources` and `--check-pack-abc` pass.
- **Maui slice gates:** `run-platformimage-tests.sh` PASS 16/16; `verify-slice.sh
  --slice-tfm` PASS (net11.0-openharmony20.0 slice, warnings-as-errors). `verify-slice.sh`
  default built the net11.0 slice vehicle OK but its unit-test restore cannot find
  `xunit 4.0.2` in the configured feeds; `verify-slice.sh --tfm` with SDK 11 hits the local
  compiler/package mismatch (`Controls.BindingSourceGen` references Roslyn `5.13.0.0`, SDK 11
  compiler is `5.12.0.0`). The equivalent real-TFM Core/Controls build under SDK 12 is
  covered by the HostApp publish above.

### 5. API 22 / API 26 WebView re-validation (offline page + Gallery)

- Built a local `HtmlWebViewSource` probe (`HeightRequest=900`, inline green page):
  - API 26 PC and API 22 phone both navigate (`data:` URL) and visibly render
    `LOCAL WEB OK` / `Offline WebView probe`; the WebView area is full requested height
    (phone screenshot confirms visible painted region, no blank surface).
- `HostApp` `WebView Gallery` re-tested after the fixes:
  - API 26 PC visibly renders the GitHub header/content (web load/navigated logged).
  - API 22 phone renders the GitHub top bar/content after load (previously white in the
    same gallery probe); screenshot `hostapp-phone-webview-gallery4.jpeg`.

### 6. Lazy-kit import smoke (all 17 modules)

The compiled UI abc contains the concrete module records (verified with `strings`):
`@ohos:abilityAccessCtrl`, `@ohos:app.ability.*`, `@ohos:batteryInfo`,
`@ohos:bluetooth.access/ble/connection`, `@ohos:bundle.bundleManager`,
`@ohos:calendarManager`, `@ohos:commonEventManager`, `@ohos:contact`,
`@ohos:file.photoAccessHelper`, `@ohos:file.picker`, `@ohos:geoLocationManager`,
`@ohos:multimedia.camera/cameraPicker/image/media`, `@ohos:net.connection`,
`@ohos:notificationManager`, `@ohos:power`, `@ohos:print`, `@ohos:web.webview`.

Device smoke results (API 26 PC / API 22 phone; kit probe HAP with
`network;location;calendar;bluetooth;print;webview-media`):

| Module / capability | API 26 PC | API 22 phone |
|---|---|---|
| batteryInfo/power/commonEventManager/bundleManager | status `Full/AC`; `ver=1.0.0 build=1`; no errors | status `Full/Usb`; `ver=1.0.0 build=6000`; no errors |
| connection (NetworkKit observer starts at page load) | `network access=None profiles=` logged; no lazy error | same result; no lazy error |
| image (screenshot packer) | `screenshot ok=True 2090x1394` | `screenshot ok=True 1080x2444` |
| geoLocationManager | permission dialog → `count=1 first='上海市||中国'` | permission dialog → `count=1 first='上海市'` |
| notificationManager | request/check `Granted`, publish `True` | system dialog allowed → request/check `Granted`, publish `True` (no `Notification disabled`) |
| media (AVPlayer) | load/play → `Completed pos=1500 dur=1500`; states `Initialized/Prepared/Playing/Completed/` | same `Completed pos=1500 dur=1500` |
| calendarManager | permission allowed → `supported=True count=0` | permission allowed → `supported=True count=0` |
| access / btConnection / ble (Bluetooth + GATT) | permission allowed → `bt supported=True enabled=True paired=2`; GATT `supported=True status=Failed` (invalid probe address) | same (`paired=2`, GATT `supported=True status=Failed`) |
| print | `print supported=True result=True`; print UI opened (PC preview showed “文件格式不支持” for generated probe PDF — print content rendering remains a follow-up) | `print supported=True result=True` |
| cameraPicker + photoAccessHelper | camera picker and photo picker system UIs opened; no lazy/undefined errors | same on phone |
| contact | manifest without `contacts` answers `supported=False count=0` (`READ_CONTACTS` not declared); an explicit `contacts` HAP fails install `9568289` (ACL-level `READ_CONTACTS`, like clipboard) | not declared; same unavailable answer |

### 7. ACL status

- `connect-api-cli provision acl-status --app-id 6917619191853731730` still returns
  `ohos.permission.READ_PASTEBOARD` `status: 0` (pending review); `acl-query` returns no
  granted ACL. No ACL profile exists, so `clipboard-acl-accept.sh` remains **blocked**.

### 8. Accessibility provider status=4 investigation

- Current images: API 26 PC `HAD-W32` / `OpenHarmony-7.0.0.136(SP7C00E100R13P5)`;
  API 22 phone `DEL-AL20` / `OpenHarmony-6.0.2.130(SP27C00E130R3P8)`.
- `libace_ndk.z.so` symbol check (pulled from device):
  - API 26 PC exports `OH_ArkUI_NativeModule_GetNativeAccessibilityProvider@@ACE_NDK`
    (introduced API 23), yet the host still reports `accessibility provider status=4` and
    managed status logs `accessibility events dropped: no provider is attached`; the CUSTOM
    node was created/added to NodeContent (status progressed 3→4) and the provider
    acquisition/registration failed on this image.
  - API 22 phone does **not** export the API 23 provider symbol at all (only
    `OH_ArkUI_AccessibilityProviderRegisterCallback*`,
    `OH_ArkUI_AccessibilityProvider_Create/Dispose` and the XComponent variant); the runtime
    resolver returns null, so status=4 is the designed fail-closed result on API 22.
- Conclusion at the time: on both current images this was read as a platform/provider
  limitation (API 22 lacks the API; current API 26 image appeared to refuse the custom-node
  provider), not a missing shell call or a registration-order crash. Appium therefore saw only
  ArkUI shell/Web nodes; the MAUI shadow tree node count (72) was published but not exposed to
  accessibility services. **Corrected in batch 3 below**: on API 26 the provider API was
  exported, but the host's `dlsym(RTLD_DEFAULT, ...)` lookup returned null in the NAPI
  module's load namespace; resolving through a direct `libace_ndk.z.so` handle fixes it
  (`accessibilityStatus=1`, `provider attached`).

## Follow-up validation batch 3 (2026-12-31 late / 2027-01-01)

This batch closes fix items 1, 2, 3, 5, 6 and 8 and refreshes the regression matrix for item 7.
Device evidence covers API 26 PC `127.0.0.1:44041` and, after the phone's hdc authorization was
restored, API 22 phone `5NC0225C10037279` (`DEL-AL20`, OpenHarmony 6.0.2.130, API 22). The phone
health/screen-time policy required selecting “今日使用不受限” for HostApp and the print service
before those apps could launch; that is a device policy state, not an app failure.

### 1. Slice / SDK / TFM and unit-test gate

- `eng/openharmony/verify-slice.sh` now derives `VERIFY_DOTNET_TFM` from
  `Directory.Build.props` (`net12.0`, overridable by the workflow `dotnet_tfm` input), resolves
  pack ref/lib paths and test output paths for that TFM, and runs the xunit v3 MTP test
  executable directly instead of looking for a legacy xunit console runner.
- `Microsoft.Maui.Core.OpenHarmony.UnitTests.csproj` targets `$(_MauiDotNetTfm)`, uses
  `xunit.v3.mtp-v2` (MTP v2 executable), and `Microsoft.Maui.Platform.OpenHarmony.csproj`
  defaults its slice vehicle to `$(_MauiDotNetTfm)` (`net12.0` fallback).
- SDK 12.0.100 runs: `verify-slice.sh` default **PASS** (34 unit tests passed, net12.0);
  `verify-slice.sh --slice-tfm` **PASS** (`net12.0-openharmony20.0`);
  `verify-slice.sh --tfm` with `OpenHarmonyTargetFrameworkVersion=20.0` **PASS**
  (`Microsoft.Maui.Core` + `Microsoft.Maui.Controls`, warnings as errors).

### 2. Regression guards

- **Lazy kit imports:** `build-arkts-shell.sh` rejects a code-line dynamic `import('@kit.X')`
  and pins the 12 `import lazy { ... } from '@kit.*'` contract lines. A new T19 in
  `selftest-build-arkts-shell.sh` drives both red controls (dynamic import and a deleted lazy
  line); full run **227/0**.
- **Host same-JS-thread callback:** new `scripts/selftest-host-js-thread.sh` pins the retained
  `callback_ref`, the `HostIsJsThread()` direct-dispatch branch ordering before the TSFN wait,
  and `HostSinkReset` reference deletion, with two red controls; **5/0**. All ten
  `selftest-host-*.sh` scripts pass (a11y-table 14/0, asset 12/0, clipboard 10/0, environment
  12/0, icu 9/0, js-thread 5/0, registry 6/0, status 11/0, trust 9/0, window-bridge 12/0).
- **Handler HeightRequest regression tests:** `OpenHarmonyPlatformTests.cs` now covers concrete
  `WebView` / `HybridWebView` and a fake `IOpenHarmonyMediaElementView` at `HeightRequest=900`
  (explicit height honored; default -1 stays 400); all 34 unit tests pass in item 1.

### 5. Print PDF format fix (`fileUri.getUriFromPath`)

- Root cause: the shell passed the raw sandbox file path to `print.print`, while the
  OpenHarmony print API expects a file URI; the system preview therefore answered
  “文件格式不支持”. The shell now wraps the path with
  `const printUri: string = fileUri.getUriFromPath(path);` before `print.print([printUri], context)`.
- Rebuilt the UI/headless abc (`modules.ui.abc` 642304 B sha256
  `f31060d65e6cd86aeec4163ef2343e6e0b0d06fa3e95829f4b65a5d376d199f4`; headless 29708 B sha256
  `79d6ac15ec7dc1b9354ad756744689dca51926db6e6d6aa237dcd40246f37d8a`) and installed them into
  preview.22/23/24 and 1.0.3; `--check-sources`, `--check-pack-abc` and a 34-test slice run pass.
- API 26 PC kit probe (`kit-new6-pc-signed.hap` sha256
  `8c55e9d09c21b01362bbbff7789646d16bfc03160fd104926b7359e13dd2b394`, host sha256
  `0229782cf88c85592e2d71c9723d395e1ee8b34b24ae3737b359d14c6beb5b6e`):
  `print supported=True result=True`; the print preview now renders the probe document
  (`Hello OpenHarmony print probe line 2`, 1/1, `Print to PDF`) in
  `print-after-final2.jpeg` (before: `kit-print-pc.jpeg` showed “文件格式不支持”).
- API 22 phone (kit probe phone-signed sha256
  `95fae5286fa530bf59b2affeaa5742eb184a9f00a9a8c1e9e0ef8b87b03e2595`): after allowing the
  print service first-run consent, `print supported=True result=True` and the print preview
  renders the same document (`Hello OpenHarmony print probe line 2`, 1/1) in
  `phone-print-after3.jpeg`.

### 6. Connectivity (`GET_NETWORK_INFO`)

- Root cause: `OH_NetConn_HasDefaultNet`/`GetDefaultNetSync` need
  `ohos.permission.GET_NETWORK_INFO` (system_grant), while the default `network` feature only
  declared `INTERNET`. Added the permission entry (with
  `$string:permission_reason_network_info`) to the feature matrix in
  preview.22/23/24/1.0.3 `OpenHarmony.Hap.targets` and the string to the template
  `string.json`; updated `selftest-hap-targets.sh` T5 (default 2 permissions; `all` 9 non-ACL
  permissions; 138/0, 1 skip) and `docs/openharmony-hap-packaging.md`.
- API 26 PC with the rebuilt kit probe: `network access=Internet profiles=WiFi` (before:
  `network access=None profiles=`); packaged manifest carries `INTERNET` + `GET_NETWORK_INFO`.
  API 22 phone with the same kit probe: `window title applied: kit: network
  access=Internet profiles=WiFi` (`phone-kit-net.log`; before: `None`/empty).

### 8. Accessibility provider status=4: local lookup bug fixed

- Batch 2's platform-limitation conclusion is corrected for API 26 PC. The device library
  `/system/lib64/libace_ndk.z.so` exports
  `OH_ArkUI_NativeModule_GetNativeAccessibilityProvider@@ACE_NDK`, but the NAPI host is loaded
  by the ArkTS runtime and its `dlsym(RTLD_DEFAULT, ...)` returned null in that load namespace
  (the old status stayed 4 before ever calling the provider).
- First fix attempt resolved through `dlopen("libace_ndk.z.so", RTLD_LAZY | RTLD_NOLOAD)` with
  a fallback to a fresh `RTLD_LAZY | RTLD_LOCAL` load. On API 22 the symbol is absent, so the
  fresh load ran there and broke ArkWeb's network path (`request had no reponse within 5
  seconds`, WebView stayed white). Removing the fresh-load fallback (keeping only the
  already-loaded `RTLD_NOLOAD` handle) restores API 22 WebView while keeping API 26 PC a11y
  working. Final host sha256:
  `714d4e685f4a60ba23b2c709a152a1e24deef306b71619e60ee6effc6c7d90c1`.
- `host_napi.cpp` now resolves via `dlsym(RTLD_DEFAULT, ...)` then
  `dlopen("libace_ndk.z.so", RTLD_LAZY | RTLD_NOLOAD)` only; added a NAPI
  `accessibilityDiagnostic` string (`provider attached` / `provider refused (rc=... provider=...)`
  / `provider API unavailable (...)`) and the shell self-check dialog now prints that line.
  Added source pins for `RTLD_NOLOAD` + diagnostic to `selftest-host-a11y-table.sh`.
- API 26 PC final HostApp: `accessibilityStatus: 1 (attached - expected)`,
  `provider: provider attached` (`pc-varB-a11y.xml`); earlier kit probe nodes=76
  (`a11y-after.jpeg`), HostApp nodes=17. Previously status 4/provider refused.
- API 22 phone final HostApp: self-check reads `accessibilityStatus: 4 (custom node attached
  but provider refused)`, `accessibilityNodeCount: 12`, `provider: provider API unavailable
  (OH_ArkUI_NativeModule_GetNativeAccessibilityProvider not exported)` (`phone-varB-a11y.xml`);
  the API 22 image genuinely lacks the API 23 symbol, so the diagnostic now names the
  fail-closed cause explicitly.

### 3. Host / shell / release pack gates

- Final signed host sha256 `714d4e685f4a60ba23b2c709a152a1e24deef306b71619e60ee6effc6c7d90c1`
  synced into preview.22/23/24/28/31, 1.0.0, 1.0.3, installed SDK 12 pack 1.0.10 and installed
  SDK 11 pack 1.0.4; UI/headless abc and provenance installed into the four tracked packs.
  Added regression pins for print URI (`check_print_uri_contract`, selftest-build-arkts-shell
  T20 red controls, 233/0) and GET_NETWORK_INFO (all four packs matrix/string pin, plus T5
  resolved module.json assertion; selftest-hap-targets 139/0, 1 skip with default SDK dotnet).
- `lint-packs.sh` OK (87 files / 16 packs); `selftest-packs.sh` 28/30 (T9 known-payload mirror
  check fails only because the branch manifest lists the pending official 11.0.2
  `Microsoft.AspNetCore.App.Runtime.openharmony-arm64 11.0.2` without a `cut-kit.sh` pin; no
  official 11.0.2 packs yet); `selftest-verify-kit.sh` **135/0**;
  `selftest-repo-hygiene.sh` **25/0**; `selftest-build-arkts-shell.sh` **233/0**;
  `selftest-hap-targets.sh` **139/0** (1 skip).
- **MTP device test host rebuilt with final host/abc** (`OpenHarmonyTest1-signed.hap` sha256
  `f48d33ccbf657baa41bb6b38239cc23ce35466632649b440ad144b1110e9f1ce`; host `714d4e68...`,
  abc `f31060d6...`, permissions INTERNET + GET_NETWORK_INFO, runtime jit):
  API 26 PC **PASS** `total 2, failed 0, succeeded 2` (5.8 s); API 22 phone **PASS**
  `total 2, failed 0, succeeded 2` (9.2 s).
- Release preparation for 11.0.2: official `v11.0.2-openharmony` tags are still absent
  (GitHub API 404 for both runtime-ohos and aspnetcore-ohos on 2027-01-01). Generated a temp
  Sdk 1.0.4 nupkg from source 1.0.3 (`pack-local-workload.sh`, 47,718,621 B) and verified it
  contains final host `714d...`, UI abc `f310...`, headless abc `79d6...`, GET_NETWORK_INFO
  matrix and reason string; temp 1.0.4 dir/feed removed (not committed). Preparation checklist
  updated in `ohos-workload/docs/plans/2026-12-08-ohos-workload-11.0.2-release.md`.
- Existing release tarballs `dist/openharmony-workload-1.0.7.tar.gz` (sha256
  `4f5215b0e22822c950a83a0006a5662337ccfeeafc8a31a258bcacb408239165`, manifest 1.0.7/Sdk 1.0.4)
  and `dist/openharmony-workload-1.0.24.tar.gz` (sha256
  `c8c75f8e9e51a2efe7fdb143bde79897e734cc6b41be9be131fc634b689668c6`, manifest 1.0.24/Sdk 1.0.11)
  were verified structurally (manifest/feed versions all present, installers present); they were
  not republished or retagged.

### 7. Device regression matrix (API 26 PC) and Before / After evidence

Fresh HostApp AOT HAP built with final host (`hostapp-build5-varB-pc-signed.hap` sha256
`3f2e3ab47a7b7996b85dca40e34677cb3b916d99436dc56b2e8bd9f83f761d3d`, host sha256
`714d4e685f4a60ba23b2c709a152a1e24deef306b71619e60ee6effc6c7d90c1`, abc sha256
`f31060d65e6cd86aeec4163ef2343e6e0b0d06fa3e95829f4b65a5d376d199f4`, bundle
`mauidemo.dotnet.springmin.com`, 9 permissions, runtime mode `aot`, static PIC OpenSSL):

| Scenario | Before (API 26 evidence) | After (API 26 fresh capture) |
|---|---|---|
| Entry focus / typing | Entry Gallery froze / system “not responding” (`api26-entry-1s.png`, `api26-entry-7s.png`); `APP_INPUT_BLOCK`/`THREAD_BLOCK_3S` during Entry focus | HostApp `Entry Gallery` opens; target Entry accepts typed `hello` with IME suggestion bar and no freeze/block (`host-entry-final.jpeg`, earlier `host-entry-typed.jpeg`); earlier defect probe also logged `bigentry text len=5 value='hello'` |
| Notifications | shell `@kit.NotificationKit` dynamic import exposed no `notificationManager`; request/publish failed with `undefined` property errors | kit probe HAP `kit-new6-pc-signed.hap`: permission dialog allowed → `notification check=Granted`, `publish=True`; system NotificationCenter parses `__100_20020196_mauidemo.dotnet.springmin.com__7` (`kit-final2.log`) |
| TableView Gallery | no `TableView Gallery` entry in `CorePageView` (not covered) | HostApp `TableView Gallery` opens and renders Settings (`Text row`, `Detail`, `Switch row`) and Values (`Row 1`–`Row 3`) (`host-tableview-final.jpeg`, earlier `host-tableview.jpeg`) |
| WebView Gallery | blank white WebView surface (`api26-webview-gallery.png`) | HostApp `WebView Gallery` loads and paints GitHub header (Products/Developers/Resources/Sign in) (`pc-web-final.jpeg`, earlier `host-webview2.jpeg`); offline `HtmlWebViewSource` probe still renders `LOCAL WEB OK` |
| a11y self-check | `accessibilityStatus: 4 (custom node attached but provider refused)`, provider refused | HostApp final host & kit probe: `accessibilityStatus: 1 (attached - expected)`, `provider: provider attached` (HostApp final layout `pc-varB-a11y.xml`, kit probe nodes=76 / `a11y-after.jpeg`) |
| Print preview | “文件格式不支持” in print preview (`kit-print-pc.jpeg`) | document preview `Hello OpenHarmony print probe line 2`, 1/1, Print to PDF (`print-after-final2.jpeg`) |
| Connectivity | `network access=None profiles=` | `network access=Internet profiles=WiFi` (`kit-final.log`) |

- **API 22 phone re-validation (after hdc authorization was restored):**
  - HostApp final-host phone-signed `hostapp-build5-varB-phone-signed.hap` sha256
    `b8dcfa9c7d3d0ea109e39185e5810f079e488694e61e0b4f128fbdc9e214f6ec` (host `714d...`,
    abc `f310...`, `aot` runtime, 9 permissions):
    - Entry Gallery: target Entry accepts `hello` with IME keyboard shown, pid alive and no
      freeze (`phone-host-entry-final.jpeg`).
    - TableView Gallery opens and renders `Settings` / `Text row` / `Detail` / `Switch row` /
      `Values` / `Row 1`–`Row 3` (`phone-host-tableview-final.jpeg`).
    - WebView Gallery: loads `https://github.com/dotnet/maui` and renders the GitHub page
      header (`web page` logged; `phone-web-varB.jpeg`). The earlier build with host
      `0229782c...` timed out here (`request had no reponse within 5 seconds`), which isolated
      the fresh-load resolver fallback fixed above.
    - a11y self-check: `accessibilityStatus: 4` with explicit
      `provider API unavailable (OH_ArkUI_NativeModule_GetNativeAccessibilityProvider not
      exported)` (`phone-varB-a11y.xml`), expected fail-closed API 22 result.
  - Kit probe phone run (`kit-new6-phone-signed.hap` sha256
    `95fae5286fa530bf59b2affeaa5742eb184a9f00a9a8c1e9e0ef8b87b03e2595`, host `022978...`
    before the resolver fallback removal; print/Connectivity/notification paths unchanged by
    the resolver-only final fix):
    - Connectivity: `network access=Internet profiles=WiFi` (`phone-kit-net.log`).
    - Notifications: permission dialog allowed via `Permissions.RequestAsync` →
      `notification request=Granted`, `check=Granted`, `publish=True`, and system NC saved
      `__100_20020208_mauidemo.dotnet.springmin.com__7` (`phone-kit-notif.log`,
      `phone-kit-notif-request.jpeg`).
    - Print: `print supported=True result=True`; phone print preview renders the document
      (`Hello OpenHarmony print probe line 2`, 1/1) in `phone-print-after3.jpeg`.
    - Offline WebView `HtmlWebViewSource` probe (`HeightRequest=900`): renders full green
      `LOCAL WEB OK` / `Offline WebView probe` region (`phone-kit-web.jpeg`).
    - a11y self-check: status 4 with explicit `provider API unavailable
      (OH_ArkUI_NativeModule_GetNativeAccessibilityProvider not exported)` (`phone-kit-a11y.xml`),
      the expected API 22 fail-closed result.

## Release-line sync (12.0 / 1.0.24) and final-host soak (2027-01-01)

- **12.0 / 1.0.24 sync rebuilt and pushed:** `ohos-workload` `feature/openharmony-12`
  commits `334d582` (fix), `436379b` and `25ef337` (docs), pushed to
  `origin/feature/openharmony-12` (normal fast-forward push; no force push, tag or release).
  Ported the finalized batch 2/3 fixes to the active Sdk pack `1.0.11`: `import lazy`
  optional kits, print URI conversion (`fileUri.getUriFromPath`), `accessibilityDiagnostic`
  display, `GET_NETWORK_INFO` + `permission_reason_network_info`, same-JS-thread `HostCallJs`
  callbacks and RTLD_NOLOAD-only accessibility-provider resolution, on top of the 12.0
  TZDIR environment contract. Active-pack source/target/shell regression gates extended.
  - **1.0.11 artifacts:** arm64 host `44020cab58e11d3011454dc7551a18f50bc5de74a35238a56764e0d64e3fc823`
    (396,112 B), x64 host `466297ea2383c90c8bef884d6fa8129a767a965dc231cd7f3df2d3f924e56077`
    (404,304 B), UI abc
    `0a72c956e3d167275c2b06379ef8b9c2992e2f82838c61614437acbae78e994d` (647,516 B),
    headless abc
    `51ebc414d4de1db478478ff050751431c6b1d697cd13efb85c6c3923137d3891` (32,908 B,
    unchanged), `pages/Index.ets` source
    `db96a43bb0057b5e7154d80b7c5a403d114c0e1299820aa6ed4f2ceae8713076`.
  - **Bundle:** rebuilt local `ohos-workload/dist/openharmony-workload-1.0.24.tar.gz`
    (93,647,456 B, sha256
    `f8c5b3349c3955c583dd3833a3aa1ff17490cfef6955e06ca22d62b7329bf10f`); Sdk 1.0.11 nupkg
    (47,877,299 B) verified to carry the updated arm64/x64 hosts, UI/headless abc,
    `Index.ets` provenance, `GET_NETWORK_INFO` targets/string and all ICU assets. Installed
    offline into `sdk12-x64-test2` via the bundle installer: `dotnet workload list` reports
    `openharmony 1.0.24/12.0.100`, Sdk 1.0.11 installed and 1.0.10 garbage-collected; the
    installed pack's host/abc hashes match the bundle.
  - **Gates:** `selftest-12-workload.sh` **57/0**; `selftest-build-arkts-shell.sh`
    **238/0**; `selftest-hap-targets.sh` **139/0** (1 skip); all 10 host selftests pass
    (`selftest-host-js-thread.sh` 5/0, a11y-table 14/0, environment 13/0, asset 12/0,
    clipboard 10/0, icu 9/0, registry 6/0, status 11/0, trust 9/0, window-bridge 12/0);
    `SDK_BAND=12.0.100 ICU_REQUIRE_X64=1 sync-icu-assets.sh --check` passes.
  - **MTP device test host** built against installed 1.0.11
    (`OpenHarmonyTest1-signed.hap` sha256
    `76cdb4bde31d97ca1e5b141658a9c0ddc3fe3508ba07eb853c407c56543db395`, 96,619,671 B;
    embedded host `44020cab...`, abc `0a72c956...`, permissions INTERNET +
    `GET_NETWORK_INFO`): API 26 PC **PASS 2/2** (5.763 s); API 22 phone **PASS 2/2**
    (9.869 s).
  - **HostApp AOT** built against installed 1.0.11 (`hostapp-signed.hap` sha256
    `f56b2f7494be4f4109e24a66f875cefd422ba0cfcb39fb0d0f2168a166a1c108`, 87,436,169 B;
    embedded host `44020cab...`, abc `0a72c956...`, 9 permissions, runtime mode `aot`):
    product smoke **PASS** on API 26 PC (summary logged after 3 s) and API 22 phone (after
    8 s): `image=True maps=True blazor=True draw=True mapHandler=MapHandler
    blazorHandler=OpenHarmonyBlazorWebViewHandler` with PlatformImage/Maps/Blazor
    component checks. Screenshots and hilog: `hostapp124-devices/{pc,phone}/`.
  - **Persistent archive and x64 handoff:** candidate artifacts and evidence were frozen at
    `/storage/Users/currentUser/ohos-evidence/openharmony-workload-1.0.24-1.0.11-20270101/`
    (`MANIFEST.md` + `SHA256SUMS`: bundle, Sdk 1.0.11 nupkg, HostApp/MTP/kit signed HAPs,
    evidence tarball). The x64 regression runbook for the x86_64 test machine was committed
    and pushed to `ohos-workload` `feature/openharmony-12` commit `867fab6`
    (`docs/openharmony-x64-1.0.11-regression-validation.md`); execution there remains pending.

### Final 5-minute soak with final host baseline `714d4e68...`

- Replaced the 2026-12-31 19:30 pre-final-host baseline with a fresh 5-minute soak using
  the final-host HostApp (`hostapp-build5-varB-pc-signed.hap` /
  `hostapp-build5-varB-phone-signed.hap`, embedded host
  `714d4e685f4a60ba23b2c709a152a1e24deef306b71619e60ee6effc6c7d90c1`, abc
  `f31060d65e6cd86aeec4163ef2343e6e0b0d06fa3e95829f4b65a5d376d199f4`, runtime mode `aot`);
  sampled every 30 s (11 samples):
  - API 26 PC: PID `63145` stable across all 11 samples (12:15:02–12:20:10), RSS 150,672–153,852 kB, threads 28–32, states R (running)/S (sleeping), no matched fault lines; end status `VmRSS 153,868 kB / Threads 28 / State S (sleeping)`. `hidumper -e --list` shows no new fault record during the soak window (the last app `signalExit` entry is 12:14:44, from the force-stop before sample 0).
  - API 22 phone: PID `53653` stable across all 11 samples (12:15:02–12:20:10), RSS 190,356–197,124 kB, threads 25–30, states R (running)/S (sleeping), no matched fault lines (per-sample RSS/threads parsed host-side from `/proc/$pid/status`, removing the earlier phone `awk` limitation); end status `VmRSS 197,140 kB / Threads 26 / State S (sleeping)`. `hidumper -e --list` shows no fault record during the soak window (the latest app entry predates it: 2026-12-31 14:19 AppInputBlock).
- Evidence: `/tmp/opencode/fix-tests/soak-finalhost/` (`samples-pc.csv` /
  `samples-phone.csv`, `meta.txt`, `fault-hilog-*.txt`, `faultlist-before/after.txt`, `faultlist-hidumper-after.txt`,
  `end-status.txt`, installed HAP hashes/logs) and `soak-finalhost.log`. The test HostApp was
  uninstalled from both devices and the device idle timeout restored after evidence capture.

## Batch 2/3 interaction revalidation on synced 1.0.11 pack (2027-01-01)

- Built a temporary JIT kit-probe HAP (`hello-maui-app`) against the installed 1.0.11 pack
  (`hosts/arm64-v8a/libopenharmonyhost.so` `44020cab...`, UI abc `0a72c956...`, 9 permissions
  including `GET_NETWORK_INFO`, compileSdk HarmonyOS 6.0.2.130; externally signed HAP sha256
  `fdc3cce549ace856481b8c3d9c3a5968365a1fdb162b2ec3b40b8b152bde44d4`, 103,195,020 B).
  The probe source was a scratch copy archived at `/tmp/opencode/fix-tests/kit124-probe-src/`
  (not committed; scratch `test/kit-probe` removed after the run).
- Re-ran the selected batch 2/3 interactions on both local devices with fresh installs
  (evidence in `/tmp/opencode/fix-tests/kit124-devices/{pc,phone}/`):
  - **Connectivity (`GET_NETWORK_INFO`):** `[kit] network access=Internet profiles=WiFi` on
    both API 26 PC and API 22 phone.
  - **Print URI preview:** `[kit] print supported=True result=True` on both; the system print
    preview renders `Hello OpenHarmony print probe line 2`, 1/1, with Print to PDF (PC) /
    另存为 pdf (phone) (`print-preview.jpeg` on each device).
  - **Notifications:** fresh install `check=Denied` → `request` system dialog allowed →
    `request=Granted`, `check=Granted`, `publish=True`; NC saved
    `__100_20020196_mauidemo.dotnet.springmin.com__7` on PC and
    `__100_20020208_mauidemo.dotnet.springmin.com__7` on phone
    (`notif-*-status.txt`, `notif-publish-hilog.txt`, `notif-dialog.json`).
  - **Entry input:** `app://kit/entry` focused the Entry; Appium `inputText('hello')` logged
    `entry text='h'` … `entry text='hello'` on both devices with the IME shown on phone, PID
    alive and no `APP_INPUT_BLOCK`/`THREAD_BLOCK_3S`/fault lines (`entry-status1.txt`,
    `entry-before.jpeg`, `entry-after.png`).
  - **WebView offline:** green `LOCAL WEB OK` / `Offline WebView probe` page rendered on both
    (`web-offline.jpeg`; status shows `web navigating/navigated data:text/html...`).
  - **WebView network:** `https://github.com/dotnet/maui` loaded and rendered on both; PC
    hilog `[maui] web page (slot 2): https://github.com/dotnet/maui` + `[maui] web finished`;
    phone `web load (slot 2)` → `web page (slot 2)` in 9.2 s with no 5 s request timeout and a
    rendered GitHub page (`web-network.jpeg`, `web-network-hilog.txt`/`web-network.log`).
  - **A11y self-check:** PC `accessibilityStatus: 1 (attached - expected)`,
    `accessibilityNodeCount: 76`, `provider: provider attached`; phone `accessibilityStatus: 4
    (custom node attached but provider refused)`, `accessibilityNodeCount: 72`, `provider:
    provider API unavailable (OH_ArkUI_NativeModule_GetNativeAccessibilityProvider not
    exported)` (`a11y-after.json`, `a11y-after.jpeg`).
- Result: all selected batch 2/3 interactions pass on both local devices with the synchronized
  1.0.11 host/abc. The probe HAP was uninstalled from both devices and idle timeouts restored
  after evidence capture.

## x64 handoff regression (completed 2027-01-01)

- The synced 1.0.11 candidate (bundle `f8c5b334...`, Sdk `1.0.11`, x64 host `466297ea...`,
  UI abc `0a72c956...`) was rebuilt and validated on the stock KaihongOS 6.1.2.00 x86_64/API 23
  VMware VM using `x64-regression-handoff-20270101.zip` (sha256 `ca8ae44d...`). **V0–V7 PASS**:
  V1 TLS/TZ/CRL/createdump boundary; V2 WebFull run1/run2 `passed=23 failed=0` with HTTP/3 and
  `dp-persist` new→reused; V3 MAUI draw/a11y/pixels/input `entry-text:x64probe`; V4 a11y
  provider status=1; V5 subwindow guard `code=801`; V6 600 s soak (601 s, PID 19092 alive,
  `draws` 2→16942), 0 fatal hilog markers, capture JPEG/PNG and layout complete; V7 optional
  supplemental self-built WebView probe passed offline `HtmlWebViewSource` and HTTPS
  `https://example.com/` (`final offline=ok;https=ok`, using VM NAT outside the offline
  V0–V6 scope). Raw evidence: updated report sha256
  `fb95f363b512f320c16c3e13b35b37ab4c4f73b07db50723922501fc03aeb7e8`; V0–V6 result
  `x64-kit-results-20270101-175318.tar.gz` sha256 `81b9b9ef...`; V7 result
  `x64-v7-results-20270101.tar.gz` sha256 `f5d5b049...`; persistent archive
  `/storage/Users/currentUser/ohos-evidence/openharmony-workload-1.0.24-1.0.11-20270101/evidence/x64-handoff-20270101.tar.gz`
  sha256 `fa917e927bfee0ffd0f33244900b3614708e7aa36db76eb6d571ddeb9c8d0a1a`. Bounded x64
  feasibility only; no x64 release/GA claim and frozen branches unchanged.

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
- Release tarballs: 1.0.7 remains unchanged; 1.0.24 was rebuilt locally on 2027-01-01 with
  the synced 1.0.11 pack and verified/installed, but not published or retagged. On 2027-01-01
  both `v11.0.2-openharmony` tags still return GitHub API 404 (expected 2027-01-12), so
  `selftest-packs.sh` T9 known-payload pin for
  `Microsoft.AspNetCore.App.Runtime.openharmony-arm64 11.0.2` remains unset. The source 1.0.3
  pack and temp-generated Sdk 1.0.4 nupkg were verified ready.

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
- 12.0/1.0.24 sync evidence: `/tmp/opencode/fix-tests/`
  (`hostapp-124-sdk1011-pc-phone-signed.hap`, `OpenHarmonyTest1-124-sdk1011-signed.hap`,
  `pack-bundle-12.log`, `install-124-sdk12.log`, `selftest-shell-12.log`,
  `selftest-hap-12.log`, `mtp12-pc-124.log`, `mtp12-phone-124.log`,
  `hostapp12-run.log`, `hostapp124-devices/`, `soak-finalhost/`,
  `kit124-devices/`, `kit124-probe-src/`, `kit-124-sdk1011-signed.hap`, `kit124-publish.log`,
  `openharmony-workload-1.0.24-before-sync.tar.gz`).
- Batch 3 evidence: `/tmp/opencode/fix-tests/` (`kit-new6-pc-signed.hap`,
  `kit-new6-phone-signed.hap`, `hostapp-build5-varB-pc-signed.hap`,
  `hostapp-build5-varB-phone-signed.hap`, `print-after-final2.jpeg`, `a11y-after.jpeg`,
  `host-entry-final.jpeg`, `host-tableview-final.jpeg`, `pc-web-final.jpeg`,
  `host-entry-typed.jpeg`, `host-tableview.jpeg`, `host-webview2.jpeg`, `kit-final.log`,
  `kit-final2.log`, `pc-varB-a11y.xml`, `phone-host-entry-final.jpeg`,
  `phone-host-tableview-final.jpeg`, `phone-web-varB.jpeg`, `phone-varB-a11y.xml`,
  `phone-kit-net.log`, `phone-kit-notif.log`, `phone-kit-notif-request.jpeg`,
  `phone-print-after3.jpeg`, `phone-kit-web.jpeg`, `phone-kit-a11y.xml`,
  `mtp-final-pc.log`, `mtp-final-phone.log`, `verify-slice-final.log`).
