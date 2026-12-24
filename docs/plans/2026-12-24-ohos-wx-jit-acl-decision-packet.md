# L1 decision packet — OpenHarmony W^X / JIT compliance path

**Date:** 2026-12-24  
**Status:** decision packet for platform/product confirmation; no code or upstream PR change.  
**Related:** `2026-12-21-ohos-openbsd-model-reassessment-api20-23-26.md` (L1),
`2026-10-05-ohos-platform-limitations.md` (A1–A5),
`2026-10-03-ohos-jit-acl-prerec.md`, `2026-10-03-ohos-jitfort-enable.md`,
`2026-10-03-ohos-wx-runtime-review.md`, `2026-12-22-ohos-longterm-platform-schedule.md`.

## Decision requested

Should the OpenHarmony product release/mobile line:

- **Option A — Platform-contract path:** pursue an official OpenHarmony JIT ACL / executable-memory
  API with the platform owner and keep JIT gated on that official contract; or
- **Option B — AOT-only release policy:** formally freeze release/mobile builds as **AOT-only**,
  keep JIT as a debug/developer-only path (with its current documented limitations), and revisit
  only if the platform publishes a supported JIT ACL/API?

## Facts / current state

- Release/mobile artifacts default to **NativeAOT**; JIT is currently only usable with
  `DOTNET_EnableWriteXorExecute=0`, anonymous RWX mappings, hidden `prctl(0x6a6974)` (JITFORT)
  and experimental JIT ACL pre-recognition. These are not a stable public OpenHarmony contract.
- File-backed RX / `memfd` / double-mapping approaches are not an accepted app-visible executable
  memory path in the current sandbox (see platform limitations A1–A5); release/mobile JIT ACL is
  not approved.
- JIT is useful for developer/debug workflows and some compatibility tests on API26, but release
  signing/security policy cannot rely on hidden `prctl`/experimental ACL behavior.
- Upstream .NET runtime should not take OpenHarmony-only hidden JIT/ACL workarounds without a
  platform contract; this stays in the fork/platform layer until the platform owns an API.

## Options and trade-offs

| Option | Pros | Cons / requirements |
| --- | --- | --- |
| **A. Platform ACL/API first** | Enables compliant JIT in release/mobile; aligns with macOS `MAP_JIT`/OpenBSD `wxallowed`-style contracts; clean upstream story | Needs OpenHarmony official JIT ACL/API, release signing profile, platform owner commitment; likely multi-month to multi-release; cannot be assumed now |
| **B. Freeze release/mobile AOT-only now** | Matches current production evidence; avoids undocumented security bypasses; unblocks release/support messaging and documentation; JIT still available for debug | JIT-dependent debug/compat scenarios need explicit debug-only documentation; if platform later ships API, reopen as Phase D |
| Hybrid (recommended) | **Adopt B now + keep an explicit platform ask for A** | Update support matrix/FAQ to say release/mobile = AOT-only; keep JIT debug/opt-in clearly labelled unsupported for release; track platform API as a future enhancement |

## Recommendation

**Adopt Option B now, while keeping the platform contract ask open (Option A as a future
revision).**

1. Document release/mobile OpenHarmony as **AOT-only**; mark `DOTNET_EnableWriteXorExecute=0`,
   anonymous RWX, JITFORT and JIT ACL as debug/experimental only, not supported production paths.
2. Do not upstream hidden `prctl`/JITFORT/ACL hacks; keep any debug helper in the fork/platform
   layer and label it non-release.
3. Ask the OpenHarmony platform/Huawei owner for an official JIT ACL/executable-memory API and
   release-profile matrix; if it lands, reopen Phase D implementation and validation.
4. Preserve existing AOT/device evidence (API 20/23/26) and make sure release build defaults and
   docs match the AOT-only contract.

## Owner / timeline / exit gate

- **Decision owner:** OpenHarmony platform/product owner + runtime fork maintainer.
- **Timeline:** confirm by 2027-01–03 (L1 decision window); no implementation/upstream code before
  platform contract or product confirmation.
- **Exit gate:** approved official ACL/JIT API + release-profile matrix, **or** formally frozen
  AOT-only release policy with documented debug-only JIT limits.
