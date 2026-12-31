# Local PC / phone extended test results (2026-12-31)

**Status:** local extended validation run completed on the local PC API 26 device and the local
API 22 phone. Results are recorded as local-device/band-compat evidence and do not replace the
API 20/23 cloud physical-device core gate or the API 22/26 earlier device matrices.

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

## Not executed / remaining gaps

- Full interactive Controls gallery/Appium suite: no Appium/OpenHarmony UI test driver is installed
  in this environment; HostApp product smoke passed on both devices.
- Device-level clipboard ACL read acceptance: `maui demo` debug profile has no
  `ohos.permission.READ_PASTEBOARD` ACL; host-side clipboard/ACL selftests pass.
- Restricted permission grant/deny matrix (camera/map/push/notifications), MTP device test host,
  and long soak (>1 min) were not rerun in this pass.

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
