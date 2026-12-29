# Physical API 20 / API 23 device validation plan (procurement + acceptance runbook)

**Date:** 2026-12-23
**Status:** local preparation/runbook; physical API 20 and API 23 devices are still absent.
**2026-12-29 device inventory:** `hdc list targets` shows only API 22 (`DEL-AL20`,
OpenHarmony-6.0.2.130, arm64) and API 26 (`HAD-W32`/`HAD-W24`, 7.0.0.136, arm64); neither is a
substitute for the physical API 20/23 release gate.
**Related:** `2026-12-21-ohos-openbsd-model-reassessment-api20-23-26.md`,
`2026-12-19-ohos-dockerharmony-api-matrix.md`,
`2026-09-29-ohos-local-device-test-runbook.md`,
`2026-12-22-ohos-longterm-platform-schedule.md` (stream H).
**Release gate:** hardware execution is still required for API 20/23 HAP/ArkUI/Ability/权限/签名
matrix; API 22 phone proves only API 20–22 band compatibility, and API 26 does not accept an
API 20-target HAP (`code:9568297`).

## 1. Hardware requirements and procurement/borrow checklist

| Item | API 20 device | API 23 device | Notes |
| --- | --- | --- | --- |
| OS/API level | OpenHarmony 6.0 Release / API 20 | OpenHarmony 6.1 Release / API 23 | Confirm with `hdc shell param get const.ohos.apiversion` and system version |
| Arch | arm64 | arm64 | arm32 is parked |
| Form factor | phone or tablet aligned with product target | same | Record model/build; API 22 `DEL-AL20` remains a band-compat reference, not a substitute |
| HDC access | USB or wireless debugging enabled | same | Record connection method/serial; no lock screen (`10106102` blocks `aa start`) |
| Signing | Debug/debug-profile signing materials usable on the device; ability to install a signed HostApp/CLI HAP | same | External debug profile may be required; record profile/issuer/fingerprint |
| OS control | Developer mode; ability to unlock/keep screen awake; optional re-flash/stock build | same | Record image/build before and after tests |
| Network | Reachable for package/asset downloads or local artifact staging | same | Device may be offline; pre-stage SDK/workload/HAPs |
| Storage | Enough space for SDK/runtime/workload + HAP/logs (>= 2–3 GB) | same | Capture free space before install |
| Time window | 1–2 days on-site/remote lab | 1–2 days | Schedule together if possible |

Procurement/borrow actions:
1. Identify owner/budget/borrow source and target model/build for each API level.
2. Ask provider to keep developer mode/HDC usable and preserve exact OS build; do not re-flash
   without recording original build.
3. Prepare signing profile/debug certificate for the target bundle name; confirm `hdc install`
   of a small signed HAP before the main matrix.
4. Pre-stage artifacts: final validated SDK/workload bundle (`r8/1.0.22` for 12.0 dev or the
   relevant 11.0.2 candidate when official packs land), HostApp/AOT HAP, CLI probes, ICU/TZDIR/
   trust assets, HostApp shell/bundle design (non-shared shell identity works on API 22/26;
   confirm on API 20/23).
5. Record contact, device UDID/OS build, profile, and run date in the evidence file.

## 2. Acceptance matrix (execute per device)

### A. Build/install/launch

- [ ] Build HostApp/CLI with target TFM matching device API (`net11.0-openharmony20.0` / `23.0`
      or current line equivalent), static OpenSSL 3.5.10 PIC, AOT release default.
- [ ] Sign HAP with the device-accepted profile; record unsigned/signed SHA-256.
- [ ] Install/launch on device; verify `openharmony_app_main`, root navigation
      (`CoreNavigationPage`), first frame rendered (screenshot/hilog).
- [ ] Verify shell/bundle identity does not collide with preinstalled/system packages; API 20
      and 23 may differ from API 22/26 debug-shell setup.
- [ ] Run product smoke: PlatformImage decode/EXIF/resize, Maps non-throwing handler/surface,
      BlazorWebView mount + counter interaction, draw/basic layout.
- [ ] Run core controls smoke: Entry/Editor/Label/Button/CheckBox/Switch/Slider/Picker/
      DatePicker/TimePicker/ScrollView/CollectionView/Shell/Flyout/TableView/WebView.
- [ ] Run accessibility self-check (node publish/structure; external screen-reader action e2e
      remains platform-limited on current images).
- [ ] Optional: MediaElement via ArkWeb overlay/HLS on device image if MediaKit/HMS supports it.

### B. Runtime/loader/ICU/trust/tzdata

- [ ] `dotnet --info` and runtime version/fingerprint; confirm AOT/static linkage (only
      `libc.so` NEEDED or documented device libs).
- [ ] ICU band: API 20 must select ICU 72.1 (`OpenHarmony-v6.0.0.1-Release`, cultures=819);
      API 23 must select ICU 74.2 (`OpenHarmony-v6.1-Release`, cultures=860); test environment
      can set `ICU_DATA`/`LD_LIBRARY_PATH` or use installed profile; record resolved paths.
- [ ] Missing-data/invariant fallback should fail honestly (documented behavior), not crash.
- [ ] `TZDIR` bundle: `Europe/Berlin` offset `02:00`, DST=True, 419 zones; verify marker/skip
      behavior on second launch.
- [ ] Trust/CA bundle: `app` and `both` modes pass custom root/public negative/positive cases;
      record system CA availability on device.
- [ ] X.509: API 20/23 expected OpenSSL fallback (API 20 single-cert path/multilevel fallback,
      API 23 fallback/trust); verify status mapping (untrusted/expired) and no crash;
      API 26 sorted-chain opt-in remains API26-only.
- [ ] `Process.Start`/`/exec` if applicable (hello-web) and `System.Net.Security` managed NTLM
      fallback smoke.
- [ ] NativeAOT clean publish on device/clean-machine once API-20/23-compatible runtime pack
      is available; verify static crypto archive and device startup.

### C. Device/service/permission checks

- [ ] Permissions grant/deny flow for FileSystem/Clipboard/Notifications/Camera/Map/Push
      (capability-dependent; record what is present on image).
- [ ] Clipboard: write path; read only via keyboard Ctrl+V / system-allowed path; record ACL
      behavior.
- [ ] FileSystem/Preferences/SecureStorage data persistence across restart.
- [ ] Screen lock/battery/network/window lifecycle and `hdc` logs collection.
- [ ] Record unsupported platform services explicitly (MediaKit/DRM/a11y reader/freeform
      semantics) rather than marking pass.

### D. Evidence to commit

- Device info file: model, UDID/partial, OS build, API level (`const.ohos.apiversion`), kernel,
  signing profile/fingerprint, SDK/workload/HAP hashes.
- For each matrix group: command, expected, actual, pass/fail, artifact path (log/screenshot/
  dump if any), timestamp.
- Update `2026-12-21-ohos-openbsd-model-reassessment-api20-23-26.md` §3/§4 and create a dated
  results file `docs/plans/<date>-ohos-api20-api23-device-results.md`.
- Any discovered runtime/platform bug gets a separate minimal repro and owner; do not mix
  device acceptance failures with code changes in the same commit.

## 3. API 21 / 24 / 25 and container status

- **API 21 / 24 / 25:** no physical devices and no official DockerHarmony tags exist; current
  evidence is configuration/MSBuild/MSBuild-band level only. Expected band mapping: API 21 ->
  ICU 72.1 / platform band 20.0; API 24–25 -> ICU 74.2 / platform band 26.0. Do not claim
  runtime-device/container support; add an evaluation-only check to the existing container
  matrix if useful (configuration-level, not OS-level).
- **Containers already covered:** API 20 (`6.0` + ICU 72.1), API 23 (`6.1` + ICU 74.2), API 26
  (`7.0` + ICU 74.2) userland/loader/CLI/TZDIR/trust, plus API 22 physical-device band
  compatibility; these do **not** replace API 20/23 HAP/ArkUI/Ability/OS-sandbox gates.

## 4. Execution trigger

Start the matrix as soon as either physical device is available; do not block other local
work on procurement. Preserve 11.0.2 release branch history; do not force-push or rewrite it
while preparing or executing this plan.

## 5. 2026-12-29 11.0.2 arm64 release-gate preparation

**Readiness:** prepared and blocked on physical API 20/23 hardware. On 2026-12-29
`hdc list targets` reports only API 22 (`DEL-AL20`, OpenHarmony-6.0.2.130, arm64) and
API 26 (`HAD-W32`/`HAD-W24`, 7.0.0.136, arm64); API 22/26 runs provide band/regression
evidence only and cannot close this gate. Official 11.0.2 runtime/aspnetcore packs are still
awaited (expected 2027-01-12).

### 5.1 Preconditions and artifact record

- [ ] Confirm official 11.0.2 packs and final signed SDK/workload/HAP/CLI artifacts; record
      source branch commits and SHA-256 for SDK tarball, workload bundle, runtime packs,
      HostApp/CLI HAPs and self-sign payloads.
- [ ] For each device, record model, UDID, API (`const.ohos.apiversion`), full OS build,
      architecture, signing profile/fingerprint, free storage and screen-unlock state:
      ```sh
      hdc list targets
      hdc -t <id> shell param get const.ohos.apiversion
      hdc -t <id> shell param get const.product.model
      hdc -t <id> shell param get const.ohos.fullname
      hdc -t <id> shell uname -m
      ```
- [ ] Install the signed HostApp/CLI HAP with a clean bundle identity; verify first launch
      and `hdc` log capture before running the matrix.

### 5.2 Gate A — static OpenSSL 3.5.10 LTS + PIC

- [ ] Installed shim reports `OpenSSL 3.5.10` and `$compiler:` contains `-DOPENSSL_PIC`;
      `sh eng/ohos-install/tests/test-openssl-pic-guard.sh` PASS; no `no-shared` build.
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
- [ ] Install/launch the R2R HAP; capture `hdc hilog` and check startup/R2R execution with no
      fallback errors; record assembly/R2R metadata and cold-start observations.

### 5.4 Gate C — NativeAOT / static archive

- [ ] Clean-publish a NativeAOT sample with official 11.0.2 packs; verify expected
      `libs/arm64-v8a` payload shape, static OpenSSL archive linkage (`readelf`/NEEDED) and no
      unintended dynamic CoreCLR dependency.
- [ ] Install/launch; capture TLS/HTTP smoke and `hdc` logs; record HAP/payload SHA-256.

### 5.5 Gate D — runtime/platform matrix

- [ ] Execute §2 B/C on both API 20 and API 23: ICU band (72.1 vs 74.2), `TZDIR` 419 zones,
      trust `app`/`both` positive+negative, X.509 fallback, MTP/Kestrel JIT, NativeAOT,
      permissions/clipboard/filesystem/window lifecycle.
- [ ] Record unsupported platform services explicitly as `未测/不支持`, never as pass.

### 5.6 Evidence and sign-off

- [ ] Create `docs/plans/<date>-ohos-api20-api23-device-results.md` with one row per device
      check: command, expected, actual, pass/fail/unmeasured, artifact path, timestamp.
- [ ] Keep failures as separate minimal repros/owners; do not mix device acceptance failures
      with code changes in the same commit.
- [ ] Gate closes only after both physical API 20 and API 23 arm64 devices pass; container,
      API 22 band-compat and API 26 evidence cannot substitute.
