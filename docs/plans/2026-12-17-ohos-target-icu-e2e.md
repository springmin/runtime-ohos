# OpenHarmony target ICU / full-globalization E2E evidence

**Date:** 2026-12-17
**Device:** HAD-W24 (product model HAD-W32), HarmonyOS 7.0.0.130(SP16C00E100R13P5), API 26, aarch64
**Host:** OpenHarmony localhost, connected over loopback hdc (`persist.hdc.port`).

## Runtime artifacts under test

- Rebuilt signed `libcoreclr.so`: `a67af9c3fc9c8b0d153536cdf3006c0fe0cb65494a233060c320a0f1d3656cfb`
  (4,934,008 B), from the 11.0.1 r8 / runtime OpenHarmony branch.
- Rebuilt signed `libSystem.Globalization.Native.so` with the OpenHarmony system ICU loader:
  `80de7b6920463ab509a9a8871560e89c6c2fa8e72b93f5109992e3ebcbec4e10` (97,024 B).
- Workload SDK pack `Microsoft.OpenHarmony.Sdk 1.0.4` with clean manifest-validated assets:
  - `OpenHarmony-v6.1-Release` (ICU 74.2, `icudt74l.dat`)
  - `OpenHarmony-v6.0.0.1-Release` (ICU 72.1, `icudt72l.dat`)
- No compat ICU alias files (`libhmicuuc/libhmicui18n` other than the canonical two names) were
  present in either HAP; the HAP ICU assets were staged by `OpenHarmonyStageIcuAssets` from the
  tracked manifests.

## Results

### API 26 HAP with ICU 74.2 assets (primary no-compat gate)

- Gate: `test/icu-probe/run-device.sh --api 26`, signed HAP
  `03619c1eaf41629587cb010306cd038ab1537cf2ce6c1436cc6f6f19a00fc593` (160,750,787 B),
  installed and launched successfully.
- Managed output:

```text
GLOBPROBE current=zh-Hans-CN invariant=False cultures=860 svCmp=1 num=1.234,50 curEur=True dateOk=True tr=True norm=True idn=xn--mnchen-3ya.example icu_data=/data/storage/el2/base/haps/entry/files/icu/
```

- This confirms: no invariant mode, no `DOTNET_SYSTEM_GLOBALIZATION_INVARIANT` default,
  full ICU74 culture/date/number/currency/casing/normalization/IDN behavior, and app-local
  ICU assets unpacked to `files/icu`.

### ICU 72.1 band on the API 26 device

- A second HAP was built with the API 26 TFM and `OpenHarmonyIcuAssetDir` pointing at the exact
  ICU 72.1 workload manifest/assets (`icudt72l.dat`, canonical two libraries, no compat aliases),
  signed HAP `25bf13b506ab48f464409bd66a80e7fa84bdbb21f3a262c37e1a10cb74b2f4db`.
- Installed and launched successfully on the same device; managed output:

```text
PROBE glob current=zh-Hans-CN ui=zh-Hans-CN invariant=False cultures=819 svCmp=1 deCmp=-1 date=jeudi 17 décembre 2026 num=12.456,79 cur=1.234,50 €
PROBE glob2 turkish=İ normC=é idn=xn--bcher-kva.example|bücher.example region=Deutschland|€ tz=UTC tz_shanghai=ERR:TimeZoneNotFoundException:...
PROBE ok
```

- The 819-culture count is the expected ICU 72.1 value (vs 860 for ICU 74.2), proving the
  runtime loader/staging selects the app-local ICU 72.1 band rather than the system ICU 74.
- A `net11.0-openharmony20.0` HAP was also built from the API 20 SDK pack, but the API 26 device
  rejects installing it with `code:9568297 install failed due to older sdk version in the
  device`. A physical API 20 device remains required to repeat the full OS/API 20 run; the
  ICU 72.1 runtime band itself was validated on API 26 via the override above.

## Container userland validation (API 20/23/26, 2026-12-19)

A sibling QEMU TCG + Podman run using `ghcr.io/hqzing/dockerharmony:{6.0,6.1,7.0}` closed the
API 20/23/26 userland/loader part of the gap: native ICU loader direct/preload and self-contained
CLI probes returned `LoadICU=1` / `cultures=819` for API 20 + ICU 72.1 and `cultures=860` for
API 23/26 + ICU 74.2; MSBuild evaluation confirmed the API 23 band boundary (20-22 -> ICU 72.1 /
platform 20.0, 23+ -> ICU 74.2 / platform 26.0). Raw evidence:
`qemu-alpine-podman/matrix/RESULTS.md`; summary and limitations:
`2026-12-19-ohos-dockerharmony-api-matrix.md`. The container does not provide ArkUI/Ability or
HAP install, so the physical API 20 device remains required for the full HAP matrix.

## Known observations / follow-ups

- `TimeZoneInfo.FindSystemTimeZoneById("Asia/Shanghai")` returns
  `TimeZoneNotFoundException` in the app sandbox while `TimeZoneInfo.Local` reports `UTC`;
  `/system/usr/share/zoneinfo` is not readable from the shell in this environment. This is a
  separate tzdata/sandbox follow-up, not an ICU asset/loader failure.
- Plain probe UI shell does not emit the optional host status log line; the device gate now
  asserts the managed `GLOBPROBE` output and app-local `ICU_DATA` path. The host-level status
  contract remains covered by `selftest-host-icu.sh` and the managed MAUI apps.
- **Follow-up status (updated 2026-12-20; supersedes the earlier open list):**
  - Full SDK CLI redist rebuild/artifact verification on Linux CI: **done** —
    `ohos-full-build.yml` run `50200969199` and final standard full build run
    `50494228448` (SDK tarball SHA-256 `a3c25061558d325aaafb9b270a69e32e9c222de4b493ed72969f2503e7a0f0af`).
  - Refreshed workload bundles carrying ICU assets: **published** — fork prerelease
    `ci-openharmony-workload-12-r5` has `openharmony-workload-1.0.19.tar.gz`
    (SHA-256 `8bc7a23b63487ae11db649dbbbf0837253f15e111aa00352d31afe2e20ce9a2f`);
    published `1.0.3`/`1.0.12` remain historical, `1.0.8` is superseded.
  - Upstream ICU PR: **merged** — `dotnet/runtime#139493` merged 2026-12-18 (`926e92a13d`).
  - Still outstanding: physical API 20/23 devices for the full HAP/ArkUI/Ability matrix
    (API 21/24/25 lack real device/container coverage; API 22 completed API20–22 band
    compatibility validation on 2026-12-22), and official .NET 11.0.2 runtime/aspnetcore
    packs (expected 2027-01-12).
  - **tzdata/TZDIR follow-up resolved (2026-12-21):** workload Sdk 1.0.8/1.0.9 stages
    `tzdata.zip` -> `filesDir/tzdata` + `TZDIR`; API26 real device (first/second launch,
    `Europe/Berlin`, 419 zones) and API20/23/26 containers pass (`2026-12-19-ohos-dockerharmony-api-matrix.md`,
    `ohos-workload/docs/12.0-openharmony-workload.md`). API22 ICU 72.1 probe (`cultures=819`)
    passed on 2026-12-22.
