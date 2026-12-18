# OpenHarmony ICU loader: minimal upstream runtime change

**Date:** 2026-12-17
**Status:** MERGED upstream as dotnet/runtime#139493 (merge commit `926e92a13d47807e03999ebb83708296c782cea3`, 2026-12-18).
**Local branch:** `pr/ohos-icu-loader` at `0f3e7a79928` (two commits), based on `upstream/main` (`472d9fd336e`); fork branch deleted after merge.
**Review follow-up:** `0f3e7a79928` keeps the generic versioned-library probe and `DOTNET_ICU_VERSION_OVERRIDE` as a fallback when the OpenHarmony device pair fails; both review comments were answered with on-device validation (see `2026-12-18-ohos-icu-review-validation.md`).
**Scope:** runtime only — `src/native/libs/System.Globalization.Native/`.

## Change

OpenHarmony ships the device ICU as `libhmicuuc.z.so` and `libhmicui18n.z.so` with versioned
public symbols (`u_strlen_72`, `u_strlen_74`, ...). The patch adds an OpenHarmony branch to the
existing mobile ICU loader model:

- The build uses the existing system-ICU path when `CLR_CMAKE_TARGET_OPENHARMONY` is set
  (`CMakeLists.txt`, `configure.cmake`); only ICU headers are needed at build time.
- `pal_icushim.c` resolves the two OpenHarmony libraries at runtime, attaches to an
  already-preloaded instance with `RTLD_NOLOAD` first, otherwise opens the library normally,
  and probes versioned symbol suffixes from 255 down to 50.
- If the OpenHarmony pair cannot be loaded or yields no versioned symbol, the loader falls back
  to the existing generic versioned-library probe, including `DOTNET_ICU_VERSION_OVERRIDE`
  handling (follow-up commit `0f3e7a79928`).
- The existing upstream optional `ucol_clone` path (resolved before the `ucol_safeClone`
  fallback) covers OpenHarmony 6.1, which ships `ucol_clone_74` without `ucol_safeClone_74`;
  this patch does not change the cross-platform collation clone fallback.
- Missing ICU data reports the `ICU_DATA` hint without silently switching to invariant mode.

The patch is 3 files / +80 -4 lines and carries no workload staging, asset transport, API-band
mapping, signing, or distribution policy.

## Verification evidence

- Loader compiled with the OpenHarmony NDK and validated on device against both supported bands:
  - ICU 72.1 (`OpenHarmony-v6.0.0.1-Release`, `icudt72l.dat`, API 20)
  - ICU 74.2 (`OpenHarmony-v6.1-Release`, `icudt74l.dat`, API 26+)
- Native loader probe (`LoadICU` + versioned symbol lookup): direct and host-preloaded paths
  report `LoadICU=1`, `u_strlen=2`, `ucol_clone` success; versions `72.1.0.0` and `74.2.0.0`.
- Rebuilt SDK host runtime (`libcoreclr.so`, `libSystem.Globalization.Native.so`) with
  `DOTNET_SYSTEM_GLOBALIZATION_INVARIANT` unset:
  `current=en-US invariant=False cultures=860 num=12.456,79 cur=1.234,50 € svCmp=1 tr=İ norm=é`.
- Failure paths: invalid/missing ICU data aborts with `Could not load ICU data` plus the
  `ICU_DATA` diagnostic; explicit `DOTNET_SYSTEM_GLOBALIZATION_INVARIANT=1` keeps the supported
  opt-out.
- Review-follow-up validation on API 26 (HarmonyOS 7.0.0.130) with rebuilt signed coreclr
  `0e243011...` and PR-built loader:
  - Packaged HAP with host preload: ICU 74.2 `cultures=860`, ICU 72.1 `cultures=819`, `PROBE ok`;
  - Direct shell launch without preload: ICU 74.2 `cultures=860`, ICU 72.1 `cultures=819`;
  - Legacy-only pair fallback: `cultures=860`; `DOTNET_ICU_VERSION_OVERRIDE=72`: `cultures=819`;
  - Native loader probe direct/preload both bands `LoadICU=1`, legacy fallback `ICUVersion=74.2.0.0`,
    override `72.1.0.0`. See `2026-12-18-ohos-icu-review-validation.md`.

## Boundary (out of scope for this PR)

The runtime change deliberately does not own:

- ICU binary/data asset transport or storage in git;
- API-band selection (20 -> ICU 72.1, 26 -> ICU 74.2);
- manifest SHA-256/ELF validation, HAP staging, signing, or profile `LD_LIBRARY_PATH`;
- SDK host `icu/<release>/` packaging and installer UX.

Those stay in the workload/SDK distribution layers. See
`2026-12-17-ohos-fork-only-ledger.md` for ownership and exit conditions.

## Submission checklist

- [x] Confirm with the maintainer that an upstream runtime PR may be opened for this batch.
- [x] Push `pr/ohos-icu-loader` and open a single-topic PR (`System.Globalization.Native: add OpenHarmony ICU loader`, dotnet/runtime#139493).
- [x] Do not include `docs/plans/` or workload/SDK staging files in the upstream PR.
- [x] After upstream merge, drop the fork branch and keep only the workload/SDK staging layers.
