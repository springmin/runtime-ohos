# KaihongOS x86 / OpenHarmony x64 API and support assessment

**Date:** 2026-12-24  
**Status:** research / assessment only; no x64 runtime pack, SDK, workload or release change was
made and no support/GA claim is made. Stage 0/1 local groundwork has started on the
`feasibility/openharmony-x64-20261224` branch (`8646a0ad4c7`): x64 OpenSSL 3.5.10 PIC/ICU 75.1
static assets, direct NativeAOT crypto archive and x64 System.Native/System.Globalization.Native/
System.Security.Cryptography.Native.OpenSsl.so built locally; see
`2026-12-24-ohos-x64-stage1-local-progress.md`.
**Related:** `2026-12-23-ohos-x64-and-upstream-ci-proposal.md` (L8),
`2026-12-22-ohos-longterm-platform-schedule.md` (L8), `2026-12-24-ohos-l9-l2-pr-ready-drafts.md`
(L9), `2026-12-21-ohos-openbsd-model-reassessment-api20-23-26.md`.

## 1. Executive recommendation

**Start a bounded x86_64/KaihongOS feasibility track now** (stages 0–1 below), but **do not
declare x86/x64 release support yet**. KaihongOS desktop x86 6.1 is now publicly released, based
on OpenHarmony 6.1 LTS / **API 23**, runs on **x86_64** (`x86_64_system`), ships standard
OpenHarmony HAP/SDK tooling, and independent verification has installed a standard
OpenHarmony-signed HAP on it. Our runtime already carries `openharmony-x64` RID/source/build
hooks and an x64 DockerHarmony environment job, so the cheapest next step is to build and
validate an `openharmony-x64` runtime pack/CLI in the existing amd64 container, then validate it
on a KaihongOS 6.1 x86 VM/physical machine. Keep arm64 API 20/23/26 as the primary release gate;
keep the x64 claim limited to userland/CLI/KaihongOS-compatibility evidence until MAUI/ArkUI x64
and workload packaging are proven.

## 2. Research findings (as of 2026-12-24)

### 2.1 KaihongOS desktop x86 6.1

- Official release **2026-12-24**: KaihongOS desktop (x86) **V6.1.2.00**, based on
  **OpenHarmony 6.1 LTS**, supports physical-machine installation (Intel Core 2nd–14th gen,
  Iris Xe MAX / Arc A, AMD Ryzen 2000–7000 / Radeon R9 380/RX), VMware/QEMU/Hyper-V, KVM, and
  ships OpenHarmony SDK + toolchain / native VS Code + ArkTS plugin for "develop OpenHarmony on
  OpenHarmony".
- Independent verification (`THUDou/Deepin-HarmonyOS-Bridge`, 2026-11):
  KaihongOS `6.1.1.11` reports **API 23**, device type **`x86_64_system`**; a standard Stage HAP
  compiled with OpenHarmony SDK (compileSdk 26, min/target API compatible) and signed with the
  **OpenHarmony test certificate** (`OpenHarmony.p12` + `OpenHarmonyProfileRelease.pem`)
  installed and started via `hdc install`/`aa start`; file/TCP app behavior ran.
- Vendor deviations to treat as compatibility risks: `ohos.permission.READ_PASTEBOARD` was
  rejected on KaihongOS 6.1 during install (removed from that app), showing some permission/signing
  policy differences from stock OpenHarmony; KaihongOS also has its own desktop/vendor components.
  The HAP must remain standard OpenHarmony Stage; do not depend on Kaihong-only APIs in the core
  runtime/MAUI layer.
- KaihongOS 6.1 x86 has a public resource page (`developer.kaihong.com/X86`, free download;
  public SDK/system image packages) and an official developer platform advertising system image,
  secondary-development packages and Public SDK. No Kaihong SDK/image was downloaded or executed
  in this assessment; that is stage-0 validation.

### 2.2 OpenHarmony 6.1 / x86_64 platform contract

- OpenHarmony 6.1 Release officially pairs with Public SDK **6.1.0.31 (API Version 23 Release)**;
  API 23 matches our existing `net12.0-openharmony23.0` band and ICU 74.2 policy.
- OpenHarmony standard userland is **musl + LLVM**, target triple **`x86_64-linux-ohos`** for
  x86_64 alongside `aarch64-linux-ohos`; the local OpenHarmony SDK API 26 native component contains
  both `sysroot/usr/lib/x86_64-linux-ohos` and `aarch64-linux-ohos` (and `llvm/lib/...`), and
  public SDK native toolchains are used to build x86_64 OpenHarmony binaries by community ports.
- Community QEMU/x86_64 images exist for OpenHarmony 6.1 / API 23 (and 7.0), and an independent
  llama.cpp port documented x86_64 OpenHarmony 7.0 musl/LLVM runtime verification. This is
  evidence that x86_64 OpenHarmony userland is viable, not a guarantee of our runtime's x64
  binaries.

### 2.3 Our current x64 state

- Runtime: `openharmony-x64` is already in `eng/PackageRids.props` as a community RID
  (`IsOfficial=false`), in the portable RID graph, and in the local apphost RID list;
  `AotCompilerCommon.props` already maps x64 to `x86_64-linux-ohos` `libc++_shared.so`.
- Existing CI: `ohos-workload` `ohos-dockerharmony-matrix.yml` x64 job proved the GitHub-hosted
  `ubuntu-latest` amd64 + DockerHarmony amd64 environment (run `51344032217`, **success**);
  `scripts/dockerharmony/x64-managed-probe.sh` now supports `--icu-dir` and full diagnostics for
  x64 ICU shared assets.
- Stage 1 container validation (2026-12-25): `runtime-ohos` feasibility workflow run
  `51731667021` **success** built x64 runtime packs (CoreCLR/NativeAOT/host/ref/crossgen2/ILCompiler)
  and a minimal SDK, built OpenHarmony-style x64 ICU 74.2 shared assets, and passed the
  DockerHarmony amd64 managed probe: loader direct/preload (`ICUVersion=74.2.0.0`,
  `u_strlen=2`, `ucol_clone=1`), CLI globalization/TZDIR (`invariant=False`, `cultures=860`,
  `TZPROBE ... tzdst=True`) and trust app/both cases (`X64_MANAGED_PROBE PASS`). This is
  container userland validation with a feasibility-only synthetic `Microsoft.OpenHarmony.Runtime`
  managed pack + locally built ICU 74.2 shared libraries, not device validation or a release claim.
- Missing pieces: no real `Microsoft.OpenHarmony.Runtime.*.openharmony-x64` / x64 SDK/workload
  pack yet; no x64 workload/HAP packaging path; no MAUI/x64 graphics/ArkUI/HAP validation; no
  KaihongOS 6.1 x86 VM/physical test from our lab; no KaihongSDK/API-version-specific review
  beyond the standard OpenHarmony 6.1 API 23 contract.

## 3. What "start support" should mean (staged plan)

| Stage | Scope | Exit criteria | Owner |
| --- | --- | --- | --- |
| **0 — API/platform contract (now)** | Confirm KaihongOS x86 6.1 API 23 SDK alignment; record SDK/image version/hash, musl/LLVM target triple, HAP signing/cert acceptance, `hdc`/`hilog` behavior; run a minimal x86_64 native probe + ArkTS HAP in KaihongOS VM; record vendor permission deviations (e.g. pasteboard) as compatibility notes | Written compatibility matrix: standard OpenHarmony API 23 APIs supported/degraded/vendor-specific; standard HAP install/start reproduced; generic OpenHarmony API scope confirmed (no Kaihong-only API dependency) | OpenHarmony platform/product owner + test infra |
| **1 — x64 runtime pack/CLI build + container probe (next)** | Build `openharmony-x64` CoreCLR + NativeAOT runtime packs/host/CLI using OHOS x64 NDK and x64 static OpenSSL 3.5.10 PIC + ICU 74.2 assets; run existing `x64-managed-probe.sh` in DockerHarmony amd64 (loader, CLI globalization/TZDIR, trust) and upstream-x64 compile CI draft | x64 pack hashes + loader/CLI/TZDIR/trust matrix green in container; no arm64-only assumptions; `X64_MANAGED_PENDING` replaced by real results; captured in L8/L9 evidence | runtime/sdk + CI/infra |
| **2 — KaihongOS 6.1 x86 VM/physical validation** | Install/run JIT + NativeAOT hello console/ASP.NET Core app on KaihongOS 6.1 x86 VM and one physical x86_64 machine; validate native host, ICU 74.2, OpenSSL/TLS, TZDIR/trust, HAP packaging/signing/install; check sandbox/diagnostics boundary on x64 | Reproducible API 23 x86_64 userland/CLI/ASP.NET Core validation; signed HAP install/start on KaihongOS; documented vendor deviations; no release promotion yet | platform/test infra + runtime/sdk |
| **3 — MAUI/workload x64 + product release decision (later)** | Build/validate x64 MAUI slice/OpenHarmony graphics/workload HAP packaging; decide release artifact/feed policy and product support boundary | Product decision + full gates (interaction/pixel/device equivalent) before any x64 release claim | fork/workload + product owner |

## 4. Recommendation details and guardrails

- **Start stage 1 now** because the marginal cost is now bounded: runtime x64 source hooks exist,
  x64 DockerHarmony environment is green, and API 23 aligns with an already-supported band.
- **Track API 23 x86_64 first**; keep API 26 container validation as generic/container scope and
  do not expand to arm32 or other API bands.
- **Treat KaihongOS as a compatibility target, not a new API/platform name**: keep
  `TargetsOpenHarmony`/`TARGET_OPENHARMONY`/`openharmony-x64` and standard OpenHarmony APIs;
  vendor-specific Kaihong APIs belong in an optional extension package/downstream layer only if
  product demand appears. Keep HAP signing/permission differences documented and tested.
- **Do not change frozen 11.0.2/release branches or claim release support** from this
  assessment; stage 1 uses non-release candidate/prep branches and CI/container evidence only.
- **Dependencies/risks:** x64 runtime pack build requires x64 OHOS NDK sysroot + x64 static
  OpenSSL/ICU assets; KaihongOS VM/physical access is external (we only have an amd64 container
  here, no KaihongOS x86 device/VM attached); upstream `#1863` mirror/container rebuild affects
  x64 asset CI; KaihongOS permission/signing differences may require compatibility matrix rather
  than runtime code changes.

## 5. Sources (read-only)

- KaihongOS desktop x86 6.1 release (V6.1.2.00, OpenHarmony 6.1 LTS, 2026-12-24):
  `https://www.ithome.com/1/047/122.htm`, `https://tech.ifeng.com/c/8z7atPvb9ab`
- KaihongOS developer platform / X86 resources: `https://developer.kaihong.com/X86`,
  `https://developer.kaihong.com/freedownload`
- KaihongOS 6.1 API 23 / x86_64_system and HAP install/run verification:
  `https://github.com/THUDou/Deepin-HarmonyOS-Bridge/blob/main/docs/08-verification-log.md`
- OpenHarmony 6.1 Release / Public SDK 6.1.0.31 (API 23):
  `https://github.com/openharmony-rs/openharmony-docs/blob/master/zh-cn/release-notes/OpenHarmony-v6.1-release.md`
- OpenHarmony x86_64 musl/LLVM target and community verification:
  `https://github.com/momo0410/llama.cpp-openharmony-port`,
  `https://cnblogs.com/guoqiangqi/p/23491372`
- Local evidence: runtime-ohos x64 RID/build hooks (`eng/PackageRids.props`,
  `eng/targetingpacks.targets`, `src/coreclr/tools/aot/AotCompilerCommon.props`),
  `ohos-workload` x64 job `51344032217`, local SDK sysroot x86_64-linux-ohos, and
  `2026-12-23-ohos-x64-and-upstream-ci-proposal.md`.
