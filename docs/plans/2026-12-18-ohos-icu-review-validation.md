# OpenHarmony ICU PR review follow-up validation

**Date:** 2026-12-18
**Device:** HAD-W24 (product model HAD-W32), HarmonyOS 7.0.0.130(SP16C00E100R13P5), API 26, aarch64
**PR:** dotnet/runtime#139493 (follow-up commit `0f3e7a79928`)

## Changes verified

- The OpenHarmony `libhmicuuc.z.so` / `libhmicui18n.z.so` pair remains the primary ICU path.
- When the pair cannot be loaded or yields no versioned ICU symbol, the loader cleans up and
  falls back to the generic versioned-library probe (`libicuuc.so.<version>` /
  `libicui18n.so.<version>`), including `DOTNET_ICU_VERSION_OVERRIDE`, followed by the existing
  `suse` fallback.
- The generic probe helpers/macros are compiled for `TARGET_OPENHARMONY` as well.

## Test artifacts

- Signed `libcoreclr.so` rebuilt from the 11.0.1 r8 OpenHarmony tree with the PR's
  `pal_icushim.c` fallback patch applied:
  `0e24301104e7ede904d9e870a43fa719cab98ff2a3737d6f6297ffd9a26e222f` (4,934,008 B).
- Standalone loader `libSystem.Globalization.Native.so` built directly from the PR branch
  `0f3e7a79928` and signed: used for native loader probe cases.
- App-local ICU assets: ICU 74.2 (`OpenHarmony-v6.1-Release`, `icudt74l.dat`) and ICU 72.1
  (`OpenHarmony-v6.0.0.1-Release`, `icudt72l.dat`).

## Native loader probe

`loader-probe direct|preload <glib> <libdir> <name>` with unmodified host preload simulation:

```text
RESULT mode=direct LoadICU=1 ICUVersion=74.2.0.0 pcref=hm74-direct
RESULT mode=preload LoadICU=1 ICUVersion=74.2.0.0 pcref=hm74-preload
RESULT mode=direct LoadICU=1 ICUVersion=72.1.0.0 pcref=hm72-direct
RESULT mode=preload LoadICU=1 ICUVersion=72.1.0.0 pcref=hm72-preload
RESULT mode=direct LoadICU=1 ICUVersion=74.2.0.0 pcref=legacy74-fallback
RESULT mode=direct LoadICU=1 ICUVersion=74.2.0.0 pcref=legacy74-stub
RESULT mode=direct LoadICU=1 ICUVersion=74.2.0.0 pcref=legacyboth-default
RESULT mode=direct LoadICU=1 ICUVersion=72.1.0.0 pcref=legacyboth-override72
```

## Managed globalization smoke tests

All runs had `DOTNET_SYSTEM_GLOBALIZATION_INVARIANT` unset and asserted
`invariant=False`, full culture count, number/currency/date/casing/normalization/IDN output.

### Packaged HAP with host ICU preload

- ICU 74.2 (signed HAP `74424481d4bc00b9efff4f202e549a157a00553967d14b288676cc5b83e9439e`):
  ```text
  PROBE glob current=zh-Hans-CN ui=zh-Hans-CN invariant=False cultures=860 svCmp=1 deCmp=-1 date=jeudi 17 décembre 2026 num=12.456,79 cur=1.234,50 €
  PROBE ok
  ```
  `icu_data=/data/storage/el2/base/haps/entry/files/icu/` confirms the host preloaded the
  app-local ICU pair and exported app-local data.
- ICU 72.1 (signed HAP `718cc5ba3566776b12cf3434e56901c560a4197cbc003a94264b0c50ed4aa55e`):
  same probe with `cultures=819`, `PROBE ok`.

### Direct shell launch without preload

`sdk/dotnet globprobe.dll` launched directly from the shell with no HAP host preload:

```text
# ICU 74.2 assets
GLOBPROBE current=en-US invariant=False cultures=860 num=12.456,79 cur=1.234,50 € svCmp=1 tr=İ norm=é
# ICU 72.1 assets
GLOBPROBE current=en-US invariant=False cultures=819 num=12.456,79 cur=1.234,50 € svCmp=1 tr=İ norm=é
```

### Legacy ICU pair fallback

The device's `libhmicu*.z.so` pair was made unavailable in the test `LD_LIBRARY_PATH` with
stub files (both load-failure and load-succeeds-without-versioned-symbols cases) while only
legacy `libicuuc.so.74` / `libicui18n.so.74` remained:

```text
# broken hm pair shadow
GLOBPROBE current=en-US invariant=False cultures=860 num=12.456,79 cur=1.234,50 € svCmp=1 tr=İ norm=é
# signed hm pair stub (loads, no versioned symbols)
GLOBPROBE current=en-US invariant=False cultures=860 num=12.456,79 cur=1.234,50 € svCmp=1 tr=İ norm=é
```

With both legacy 72 and 74 pairs present and a broken hm-pair shadow,
`DOTNET_ICU_VERSION_OVERRIDE=72` selected the legacy 72.1 pair:

```text
GLOBPROBE current=en-US invariant=False cultures=819 num=12.456,79 cur=1.234,50 € svCmp=1 tr=İ norm=é
```

Evidence logs/HAPs are under `/data/storage/el2/base/tmp/opencode/e2e-r8/pr-icu-review/`.
