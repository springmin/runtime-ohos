# Cloud API 20 / API 23 physical-device validation (2026-12-31)

**Status:** PASS — core OpenHarmony API 20 and API 23 physical-device gate tests completed using
Huawei Developer Center AGC Cloud Debugging (cloud physical devices).

**Gate decision (2026-12-31):** the release gate accepts a cloud physical device with AGC Cloud
Debug logs/screenshots and signed HAP SHA-256 hashes as physical-device validation. This closes
the API 20 and API 23 core physical-device gate that was previously blocked; it does not claim
the extended lab/hdc-only interactive suites listed in *Scope notes*.

**App identity:** `mauidemo.dotnet.springmin.com` (maui demo, APP ID `6917619191853731730`),
signed with the registered `maui demo` debug certificate/profile (`maui demo profDebug.p7b`,
type=debug, bundle-name=`mauidemo.dotnet.springmin.com`, validity 2026-12-22 to 2027-12-22,
SHA-256 `e09a31cb459a81749b5fe90cbd02cae9158439edf19546effff9135555ab9d88`; certificate chain
`maui demo.cer`, 3 certificates, SHA-256
`5792f4500fa9d1b049da769697f151c8374905be7bf8456e6a29c6a6c4ccbf44`). All 12 final signed HAPs
passed `hap-sign-tool verify-app` and were accepted by cloud debug. Runtime/toolchain probes
and HostApp were built with .NET SDK/workload 12.0.100 (Sdk pack 1.0.10); API 20 HAPs carry the
explicit `compileSdkVersion=6.0.2.130` / `compileSdkType=HarmonyOS` metadata required by API 20
cloud install. The L7 baseline/in-tree comparison HAPs use the 11.0.1 runtime packs.

## Devices

| Band | Device | OS/API | Observed kernel / runtime | Session scope |
|---|---|---|---|---|
| API 20 | Pura 80 Ultra (LMU-AL10) | Build `LMU-AL10 6.0.0.107(SP12C00E107R7P4)`; API 20; `OpenHarmony-6.0.0.107` | HarmonyOS HongMeng Kernel 1.11.0 #1 SMP Sun Sep 28 13:24:05 UTC 2025; .NET 12.0.0-dev | HostApp product smoke+bench, ICU, TLS/trust/TZ, L7 baseline/in-tree |
| API 23 | Pura 80 Ultra (LMU-AL10) | Card 6.1.0.117; API 23; observed `OpenHarmony-6.1.0.115` | HarmonyOS HongMeng Kernel 1.12.0 #1 SMP Wed Apr 15 08:30:31 UTC 2026; .NET 12.0.0-dev | ICU, TLS/trust/TZ |
| API 23 | nova 14 Pro (MIA-AL00) | HarmonyOS 6.1.0.117; API 23; arm64-v8a | — | HostApp product smoke+bench, L7 baseline/in-tree |

All cloud sessions were released after tests; cloud quota remaining at end: 339 minutes. The
cloud app list was cleaned up: 10 old/failed test cards were removed and the 12 final cards for
the tests above were retained (an unrelated `com.flectar.mail` card was left untouched).

## Results

### 1. ICU / full globalization (API 20 = ICU 72.1, API 23 = ICU 74.2)

| API | Result | Required |
|---|---|---|
| 20 | `GLOBPROBE current=zh-Hans-CN invariant=False cultures=819 svCmp=1 num=1.234,50 curEur=True dateOk=True tr=True norm=True idn=xn--mnchen-3ya.example icu_data=/data/storage/el2/base/haps/entry/files/icu/` | cultures=819, invariant=False |
| 23 | `GLOBPROBE current=zh-Hans-CN invariant=False cultures=860 svCmp=1 num=1.234,50 curEur=True dateOk=True tr=True norm=True idn=xn--mnchen-3ya.example icu_data=/data/storage/el2/base/haps/entry/files/icu/` | cultures=860, invariant=False |

### 2. Trust / CA bundle / TLS / TZDIR (app and both modes)

| API / mode | cert_dir | chain custom/system/self/expired | TLS custom/system/self/expired/wrong_host | public HTTPS | TZPROBE |
|---|---|---|---|---|---|
| 20 app | `<empty>` | True / False(PartialChain) / False(UntrustedRoot) / False(NotTimeValid) | True(Tls13) / False / False / False / False | False | Europe/Berlin jan=+1, jul=+2, zones=419, tzdir=.../files/tzdata |
| 20 both | `<empty>` (system CA dir not available on this API20 image; app-only fallback as designed) | same | same | False | same |
| 23 app | `<empty>` | same pattern | True(Tls13) / False / False / False / False | False | same |
| 23 both | `/system/etc/security/certificates` | True / False(PartialChain) / False(UntrustedRoot) / False(NotTimeValid) | True(Tls13) / False / False / False / False | **True status=200** | same |

Notes:
- Custom-root positive and self/expired/wrong-host negative cases pass on both API bands;
  TLS custom negotiated `Tls13`.
- API 20 device has no app-visible system CA directory; `both` degrades to the app CA bundle
  (expected host behavior).
- API 23 `both` uses `/system/etc/security/certificates` and public HTTPS `https://example.com`
  returned HTTP 200.
- TZDIR bundle path was observed on the device and `Europe/Berlin` gave the expected winter/
  summer offsets and 419 zones. Second-launch marker-skip behavior is covered by the earlier
  API 26/container tzdata evidence, not re-asserted by this probe.

### 3. HostApp AOT product smoke + PlatformImage benchmark

| API | PRODUCTSMOKE summary | PRODUCTBENCH |
|---|---|---|
| 20 | `image=True maps=True blazor=True draw=True mapHandler=MapHandler blazorHandler=OpenHarmonyBlazorWebViewHandler ... pixels=ok validation=ok metadata=ok` | `downsize=33ms resize=80ms saveJpeg=102ms jpeg=71262 jpegDownsize=41ms jpegPng=357ms overall=ok` |
| 23 | same summary (image/maps/blazor/draw all true, pixels/validation/metadata ok) | `downsize=42ms resize=106ms saveJpeg=126ms jpeg=71262 jpegDownsize=53ms jpegPng=464ms overall=ok` |

API 20 full HiLog additionally captured AOT startup:
`runtime-mode=aot`, `OHOS_HOST start_app aot dlopen now=ok ... libControls.TestCases.HostApp.so`,
`window created (Window), content=CoreNavigationPage`, `canvas presented (1276x2617)`.
API 23 captured product smoke/benchmark summaries, foreground ability state (`state #FOREGROUND`)
and screenshot. HostApp AOT `.so` static linkage check: NEEDED only `libc.so`; exports
`openharmony_app_main`; static OpenSSL 3.5.10 PIC asset used. Screenshots are in
`api20/hostapp-screenshot.png` and `api23/hostapp-screenshot.png`.

### 4. L7 in-tree R2R runtime comparison (JIT StartupProbe, cold-start managed Main→present)

Static R2R headers in HAP runtime payloads:
- baseline overlay: **181 / 246** R2R (`System.Private.CoreLib.dll` baseline hash `fe5b4ddc...`)
- in-tree: **101 / 246** R2R (`System.Private.CoreLib.dll` in-tree hash `208efa44...`), matching the
  L7 artifact.

| API | Baseline Main→present (ms) | In-tree Main→present (ms) | Median delta (all 4 runs) | Median delta (runs 2–4) |
|---|---|---|---|---|
| 20 | [478, 456, 446, 437] | [540, 454, 464, 455] | 451.0 → 459.5 ms (+1.9%) | 446 → 455 ms (+2.0%) |
| 23 | [501, 501, 501, 523] | [501, 512, 527, 481] | 501.0 → 506.5 ms (+1.1%) | 501 → 512 ms (+2.2%) |

All runs: `canvas presented` with non-zero frame counts, no crash; all within the 5% regression
bound.

### 5. Final signed HAP hashes

All files are signed with the registered `maui demo` debug profile and passed `verify-app`
(see `logs/sign-*.log`). Full unsigned SHA-256 values, sizes, module metadata and sign-log
references are recorded in `haps-final.json`; the compact checksum manifest is
`SIGNED-HAPS.sha256`.

| API band | Cloud card (title / version) | Signed HAP | Signed SHA-256 |
|---|---|---|---|
| API 20 | `Controls.TestCases.HostApp` / `api20-hostapp-v3` | `hostapp-api20-v3-signed.hap` | `4116ef0a689763211d82104041dc61c3753d28ed5c3a5c5a1e6bf65c19b8093d` |
| API 20 | `ICUProbeAPI20V3` / `api20-v3` | `icu-api20-v3-signed.hap` | `9eb4d369a4ef64fc131b2e8062c279e898d4adf48abe423161498049792d0104` |
| API 20 | `TLSProbeAPI20AppV3` / `api20-app-v3` | `tls-api20-app-v3-signed.hap` | `54825b4c62b1800ef826ae664a85ec775d53cfa7f8acb76abf42049a236bdf7b` |
| API 20 | `TLSProbeAPI20BothV3` / `api20-both-v3` | `tls-api20-both-v3-signed.hap` | `a2ad9a54c4675ff63155412a939309dbe3a24dcff610cf1037bf1cd62d27457d` |
| API 20 | `hello-maui-app` / `l7-api20-baseline` | `l7-api20-baseline-signed.hap` | `4559467f147d060170b49088c199bb3e98d507be152f48f64bcc43d7b714f9ca` |
| API 20 | `hello-maui-app` / `l7-api20-intree` | `l7-api20-intree-signed.hap` | `2ea38630daa08964e47fe90f3435ce66a23b998119675ba6bd245d8eec3a4713` |
| API 23 | `Controls.TestCases.HostApp` / `api23-hostapp-v2` | `hostapp-api23-v3-signed.hap` | `c70870b542a785d6a10a33eef6ac72a889f1063355486903a4be9e336836f96c` |
| API 23 | `ICUProbeAPI23` / `api23` | `icu-api23-signed.hap` | `d32ae3b6d78f1cebe268dbca8350aad33df3e371e7a4496c05488b96cda3cfbe` |
| API 23 | `TLSProbeAPI23AppV3` / `api23-app-v3` | `tls-api23-app-v3-signed.hap` | `8b2392b83c8859513486265efa9141514fbbbb801707604e90b5c86b5a0fdca2` |
| API 23 | `TLSProbeAPI23BothV3` / `api23-both-v3` | `tls-api23-both-v3-signed.hap` | `8baca19024e9d1ea4d3189fb40616d585b1aeac9c4b015b5eadabb794cb30c5e` |
| API 23 | `hello-maui-app` / `l7-api23-baseline` | `l7-api23-baseline-signed.hap` | `f464927a78e2fbdd4e5c3f239344e467dc69194cf221398761f0fa68572bfc59` |
| API 23 | `hello-maui-app` / `l7-api23-intree` | `l7-api23-intree-signed.hap` | `9b60dceaf691f6bcefaf5c0c7809997033ff1055ceac40f1d4c82544200bb957` |

## Evidence archive

The reproducible evidence package is archived in the repository-local gitignored artifact area:

- `runtime-ohos/artifacts/evidence/cloud-api20-api23-20261231/cloud-api20-api23-evidence-20261231.tar.gz`
  (logs, screenshots, machine-readable results, manifests, probe sources, runner scripts)
- `.../cloud-api20-api23-evidence-20261231.tar.gz.sha256` (archive checksum;
  SHA-256 `c87414bab10c5175b350e8faaddea6c526ba2e1ef7048d1dee49d8fcbf55591d`)
- `.../haps-final.json`, `.../SIGNED-HAPS.sha256`, and the 12 final signed HAP binaries under
  `.../haps/` (preserved with their recorded SHA-256 values)

The archive itself contains a `SHA256SUMS` manifest of all packaged files.

## Scope notes

This cloud run completed the API20/API23 physical-device core gate tests that were previously
blocked: HostApp product smoke+benchmark, ICU/TZDIR/trust/TLS app/both, and L7 in-tree R2R
startup/regression. It does not replace the existing API22/API26 local-device evidence or the
API20/23/26 container matrix. Full interactive Controls UI/Appium suites, local hdc-based
deeplink/a11y/clipboard/permission/soak matrices and an on-device HTTP client for `hello-web`
are not exposed through the cloud browser Console in a 20–40 min shared session; existing
API22/API26/CI evidence remains for those areas. API 21/24/25 remain configuration-only. Kept
RID graph mirrors and stock-crossgen2 overlay intact pending official 11.0.2 packs and formal
revalidation.
