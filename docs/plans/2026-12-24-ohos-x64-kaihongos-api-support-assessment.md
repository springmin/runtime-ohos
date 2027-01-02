# KaihongOS x86 / OpenHarmony x64 API and support assessment

**Date:** 2026-12-24  
**Status:** research / feasibility assessment only; no x64 release/GA support claim is made.
Stage 0/1 progress on `feasibility/openharmony-x64-20261224` and `ohos-workload`
`feature/openharmony-12` (`ba6e9fa`): x64 runtime packs built in CI run `51731667021`, x64
native host and x64 workload packs added to the 12.0.100 feasibility layout, and a real
`net12.0-openharmony23.0` x64 HAP packaged/signed and `hap-sign-tool verify-app` verified
locally (2026-12-25). On 2026-12-26 signed JIT and NativeAOT x64 HAPs were installed/launched
on the official KaihongOS 6.1.2.00 x86 image in a QEMU TCG VM; clean uninstall/install
(`rc=0`), managed globalization (`cultures=860`), TZDIR (`zones=419`, Europe/Berlin offsets),
and local X.509 chain trust (`both` mode custom+system) probes passed, with test-image-only
accommodations. On 2026-12-28 the same signed kit was validated on an **unmodified stock
KaihongOS 6.1.2.00 x86_64 VMware VM**: all runtime checks passed (JIT/AOT/WebFull 23/23
including HTTP/3, MAUI/input/801 subwindow, 10-minute stability, and all three capture
methods), with `createdump` still blocked by the stock procfs boundary and the probe-local
`system-root.pem` chain/TLS expected to be rejected (`PartialChain`/`AuthenticationException`)
because that private fixture root is not in the stock system CA store; physical bare-metal/KVM
and release gates remain pending. On 2027-01-01 the synced 1.0.11 candidate handoff regression
passed V0–V7 on the stock VMware x86_64 VM (V7 supplemental WebView; section 2.10). A separate
public-network capability track passed on the
arm64 API 26 device and local x64 QEMU TCG boot38, and on 2026-12-29 the stock VMware x64
9-check public-network run passed 9/9 per probe contract; a strict rerun obtained
`tls-expired-badssl` `AuthenticationException` while rerun self-signed/untrusted-root were
transport rejections, so across both runs each badssl endpoint has strict evidence once (no
single run all four strict; both contract PASS; section 2.9).
See `2026-12-24-ohos-x64-stage1-local-progress.md`,
`2026-12-26-ohos-x64-qemu-tcg-kaihongos-stage2.md`, and section 2.7 below for details.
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
  secondary-development packages and Public SDK. Sections 2.4–2.6 record the official image
  download/inspection and QEMU TCG VM validation.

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
- Missing pieces (as of 2.3, before the 2.5/2.6 work): no real
  `Microsoft.OpenHarmony.Runtime.*.openharmony-x64` / x64 SDK/workload pack yet; no x64
  workload/HAP packaging path; no MAUI/x64 graphics/ArkUI/HAP validation; no KaihongOS 6.1 x86
  VM/physical test from our lab; no KaihongSDK/API-version-specific review beyond the standard
  OpenHarmony 6.1 API 23 contract. The x64 workload/HAP and QEMU TCG VM portions were later
  addressed in 2.5/2.6; physical/KVM and MAUI/x64 graphics validation remain open.

### 2.4 2026-12-25 official image inspection (Stage 0 partial)

- Downloaded and verified the official resource named by
  `https://developer.kaihong.com/freedownload?resourceId=2121197641378353154`:
  `KaihongOS桌面版（x86）6.1社区版安装镜像包.zip（V6.1.2.00）` (4,410,122,543 bytes;
  ISO `kaihong-installer-V6.1.2.00.iso`, 4,416,864,256 bytes, SHA256
  `cffc8420e6a0357ccb252349dd99e5f7f9af7479405500f691b37da3734507d2`, CRC32 `4be49973`).
  The CDN access URL is obtainable through the public
  `/community-api/community/file/cdn/access-url?fileKey=MALL/resourceDownload/...` endpoint
  (short-lived signed URL), even though the UI asks for login.
- Extracted `/PAYLOAD/SYSTEM.SQUASHFS` -> `system.img` (ext4, built 2026-12-17) from the ISO.
  System parameters in `/system/etc/param/ohos_const/`:
  - `const.ohos.apiversion=23` (`apiminorversion=0`, `apipatchversion=0`)
  - `const.ohos.fullname=OpenHarmony-6.1.0.35`, `const.ohos.releasetype=Release`
  - `const.product.model=x86_64_system`, `const.build.product=x86_64_system`,
    `const.product.manufacturer=Kaihong`, `const.product.brand=Kaihong`
  - `const.product.software.version=KaihongOS 6.1.2.00`, `const.ohos.version=KaihongOS 6.1.2.00`
  - `const.product.devicetype=pc` (model/build fields say `x86_64_system`; the independent
    6.1.1.11 observation of `x86_64_system` as device type should be rechecked on a booted VM)
  - `const.ohos.version.security_patch=2026/02/01`
- The ISO `SYSTEM.SQUASHFS` payload has only `system.img`; `/vendor`, `/sys_prod` and
  `/chip_prod` are empty mount directories in that image. The live installer rootfs
  (`FILESYSTEM.SQUASHFS`) is a Debian-based Calamares LiveCD. Vendor/sys_prod content,
  permission/signing policy (including the previously observed `READ_PASTEBOARD` rejection)
  and HAP install behavior still require a real boot/install.
- Real x86_64 system ICU assets were found under `/system/lib64/platformsdk/` (not
  `/system/lib64/`): `libhmicuuc.z.so` (sha256 `e16c75ac...bc4fba`) and
  `libhmicui18n.z.so` (sha256 `bf931a31...a58957`), ICU 74.2, NEEDED `libc++.so`/`libc.so`;
  `/system/usr/icu/icudt74l.dat` sha256 equals OpenHarmony 6.1 `icudt74l.dat`
  (`479aa495...ddb759`). The system also ships `/system/lib64/libc++_shared.so`
  (`f24ff4ea...dab1`) and `/system/lib64/chipset-sdk-sp/libc++.so` (`16270908...e2dd`).
- **Vendor ICU compatibility gap found:** the KaihongOS `libhmicui18n.z.so` has 1,227
  `nm -D` symbol entries versus 1,245 on the OpenHarmony 6.1 arm64 workload asset and is missing 17 APIs
  required by the .NET globalization PAL: `ucol_openElements_74`, `ucol_closeElements_74`,
  `ucol_next_74`, `ucol_previous_74`, `ucol_getOffset_74`, `ucol_getVersion_74`,
  `udatpg_open_74`, `udatpg_getBestPattern_74`, `udatpg_close_74`, and all eight
  `usearch_*_74` search APIs. A one-shot x64 runtime probe using these real system libraries
  (run `51767747261`) aborted in `GlobalizationNative_LoadICU`:
  `Cannot get symbol ucol_closeElements_74 from libicui18n`.
  The same x64 runtime already passes with OpenHarmony-style ICU 74.2 shared libs built
  from upstream ICU (`scripts/build-ohos-icu-shared.sh`, run `51731667021`). **Resolution
  chosen and implemented (2026-12-25, option 1):** `ohos-workload` commit `c088fc5`
  (`feature/openharmony-12`, branch `feat/x64-icu-bundle`) bundles the complete
  OpenHarmony-style ICU 74.2 libraries in x64 HAPs instead of relying on the KaihongOS
  system pair:
  - `OpenHarmony.Icu.targets` (SDK packs 1.0.3/1.0.6/1.0.7/1.0.8/1.0.9) selects
    `icu/<release>/x86_64/` for `OpenHarmonyAbi=x86_64`, rejects x86_64 API < 23, and
    verifies the manifest ELF machine (`62` x86_64 / `183` arm64-v8a) before staging.
  - `scripts/sync-icu-assets.sh` supports `ICU_X64_ASSET_ROOT` /
    `ICU_REQUIRE_X64=1`, materializes `libhmicuuc.z.so`, `libhmicui18n.z.so`,
    `libicudata.so.74` and `icudt74l.dat` into `icu/OpenHarmony-v6.1-Release/x86_64/`,
    and tracks manifests for SDK packs 1.0.3 and 1.0.9 (hashes
    `ec116131...dd239`, `59dcc183...15bed4`, `61669d40...86712`, data `479aa495...db759`).
  - Published pinned x64 asset tarball `ohos-icu-assets-x64-1.tar.gz` (15,409,687 B,
    sha256 `f5dd2cbe5785511f94c431b88be0526905f8035c07691452128d56fbeab2de5b`) on
    `runtime-ohos` prerelease `ci-x64-icu74-shared`, and wired both arm64/x64 ICU tarballs
    into `.github/workflows/ohos-workload-bundle.yml`.
  - Local selftests: `selftest-icu-assets.sh` 12/12 on both bands,
    `selftest-p1-contracts.sh` 132/132 including x86_64 staging/API/ABI checks, and
    `pack-local-workload.sh` SDK 1.0.9 nupkg contains all x86_64 ICU assets; CI
    `ohos-workload-selftest` run `51772204349` **success**.
  Remaining after this step was the x64 native host/runtime workload packs and KaihongOS
  VM/physical Stage 2 install/run; the host/workload/HAP packaging part was completed next
  (see 2.5).
- Local test host is arm64 with TCG only (no KVM). QEMU TCG boot/install/launch of this x86_64
  image was later completed on 2026-12-26 (2.6); a KVM-capable x86_64 VM/physical target is
  still required for unmodified stock-image and release-grade Stage 2 validation. The official
  QEMU helper and guide are included in the package; UEFI firmware can use QEMU's
  `edk2-x86_64-code.fd`.

### 2.5 2026-12-25 x64 host, workload packs and HAP packaging/signing (Stage 1 packaging)

- Implemented in `ohos-workload` commit **`ba6e9fa`** on `feature/openharmony-12`:
  - `scripts/build-host.sh --arch x64 --version 1.0.9` builds/signs
    `hosts/x86_64/libopenharmonyhost.so` (ELF64 x86-64 DYN, 404,304 B, sha256
    `09ec8639...25bd0`, `.codesign`, allowed NEEDED list only); binary remains git-ignored.
  - `manifests/12.0.100/.../WorkloadManifest.json` lists
    `Microsoft.OpenHarmony.Runtime.26.0.openharmony-x64` `1.0.2`,
    `Microsoft.NETCore.App.Runtime.openharmony-x64` `12.0.0-dev` and
    `Microsoft.AspNetCore.App.Runtime.openharmony-x64` `12.0.0-dev` and adds the
    `openharmony-x64` workload platform; `OpenHarmony.PlatformItems.targets` widens the
    CoreCLR/NativeAOT/net12 AspNetCore runtime-pack RID lists to `openharmony-x64`.
  - Tracked metadata for the three x64 packs; `prepare-packs.sh` mirrors the net12 managed
    OpenHarmony assemblies, extracts the feasibility x64 BCL nupkg
    (`OPENHARMONY_X64_RUNTIME_NUPKG`, sha256 `15dec18e...8e523d`) and derives the managed-only
    x64 ASP.NET Core pack via `scripts/mirror-aspnetcore-pack-x64.py`;
    `prepare-servicing-packs.sh` carries x64 host/packs (`X64_HOST_SO`,
    `RUNTIME_X64_NUPKG`); `pack-local-workload.sh` / `pack-workload-bundle.sh` fail closed on
    incomplete x64 payloads or missing x64 ICU assets. `selftest-12-workload.sh` 45/45,
    `selftest-icu-assets.sh` 12/12 (both bands), `selftest-p1-contracts.sh` 132/132,
    `selftest-host-icu.sh` 9/9, `selftest-hap-targets.sh` 138/138, `lint-packs.sh`,
    `selftest-repo-hygiene.sh` 25/25 and `selftest-tasks.sh` pass locally.
- Local feasibility bundle `openharmony-workload-1.0.22.tar.gz` (92,937,978 B, sha256
  `c19853b3...656cc`) was installed into a fresh minimal 12.0 SDK copy (workload
  `1.0.22/12.0.100`): installed Sdk `1.0.9` with `hosts/x86_64/libopenharmonyhost.so` + x64
  ICU 74.2 assets and all three x64 runtime packs. This is a **local feasibility artifact**,
  not the published r8 bundle (`0aa27cf2...7dd7221`) and not published to any release. The two
  git-ignored x64 inputs (x64 host `.so` + x64 BCL nupkg) are now also available in a pinned
  feasibility-only prerelease asset `ohos-x64-workload-assets-1.tar.gz` (18,248,743 B, sha256
  `317f33c464a629a3986a4ac332a496794277b228ba0ebcdee425058da3a6c503`) on
  `runtime-ohos@ci-x64-workload-assets` (no release/support claim);
  `ohos-workload/scripts/fetch-x64-workload-assets.sh` downloads/verifies it, stages the host
  and prints the `OPENHARMONY_X64_RUNTIME_NUPKG` path. The same prerelease pins the x64
  minimal SDK `x64-minimal-sdk.tar.gz` (190,066 B, sha256
  `8f3898228b61b2982b1d28e360a19f0647283379512f5a4001aa98df4e38b171`).
- The staged HAP payload was executed under `qemu-user` (`qemu-x86_64`) against the extracted
  official KaihongOS 6.1.2.00 x86 system image's musl loader
  (`/system/lib/ld-musl-x86_64.so.1`) with the HAP's `libs/x86_64/` + `icudt74l.dat`: it printed
  `x64-hap-ok culture=en-US cultures=860` with either the HAP-bundled `libc++_shared.so` or
  KaihongOS's own `libc++_shared.so`. Negative control with KaihongOS's system ICU
  (`libhmicuuc.z.so`/`libhmicui18n.z.so`) aborted with
  `Cannot get symbol ucol_closeElements_74 from libicui18n`, confirming the option-1 bundled ICU
  requirement. This is payload/userland evidence only, not an installed Ability/ArkUI test.
- Published a real x64 test HAP with `net12.0-openharmony23.0`, `-r openharmony-x64`,
  `-p:OpenHarmonyAbi=x86_64`, `OpenHarmonyHapPackage=true`, `OpenHarmonyHapSigning=true`:
  signed HAP 99,306,320 B sha256 `d1aa0df0...32837f`, 221 entries, 208 files in
  `libs/x86_64/`, 18 x86-64 ELF files (ELFDATA/class 2, machine 62) all with `.codesign`,
  bundled x64 ICU 74.2 libs + `icudt74l.dat` in rawfile/icu, `runtime-mode.txt=jit`,
  `module.json` minAPIVersion `60000020` (unchanged API 20 floor) / targetAPIVersion
  `60101024` (API 23); `hap-sign-tool verify-app` **success** (debug profile/test keystore).
- VM install/launch was then completed under QEMU TCG on 2026-12-26 (2.6), including
  NativeAOT and TZDIR/trust-status/chain clean-install probes. Still not done: unmodified
  stock-image/KVM VM or physical x86_64 validation; x64 ASP.NET Core/TLS-handshake/diagnostics
  live validation; MAUI/x64 graphics/ArkUI validation; any x64 release/feed/GA decision. Arm64
  API 20/23/26 remains the primary release gate; 11.0.2 stays frozen.

### 2.6 2026-12-26 QEMU TCG KaihongOS 6.1 x86 VM install/launch (emulated Stage 2)

- Booted the official KaihongOS 6.1.2.00 x86 system/vendor/sys_prod/chip_prod images under
  QEMU 11.1.4 **TCG** (`-machine q35 -m 4G -smp 8 -cpu max`) with a 4 GiB resized data image;
  no KVM and no physical x86_64 machine. The disposable test images used harness-only
  accommodations (root vendor test service copying hdcd permissions; abilityms timeout ratio
  9; one-byte `libappkit_native.z.so` `Watchdog::ReportEvent` ret patch to suppress
  TCG-induced `THREAD_BLOCK_3S/6S` during first-run ICU copy). The official images are not
  modified; see `2026-12-26-ohos-x64-qemu-tcg-kaihongos-stage2.md`.
- The release-profile-signed x64 HAP (99,304,201 B, sha256 `b4a3fe23...40e0c`) was installed
  (`bm install`/`bm dump`, `uid 20020058`) and launched via `aa start` on the VM. Guest syslog
  shows `ICU data ready` (`icudt74l.dat` 31,981,568 B copied from rawfile),
  `payload-in-libs: running from .../entry/libs/x86_64`, `managed app x64hap-vm2.dll started`,
  JIT runtime mode, `globalization: invariant=0 icu=1 data=app`, `trust: mode=both`, ArkUI
  window surface frame drawn and `run_app exited: 0`. The probe wrote
  `X64_HAP_RESULT ok culture=zh-Hans-CN cultures=860 framework=.NET 12.0.0-dev os=Linux 6.6.101 ...`
  under the app private temp dir. This closes the emulated VM install/launch portion of
  Stage 2; physical/KVM stock-image validation and the rest of Stage 2 (ASP.NET Core, live
  TLS handshake, diagnostics) remain open, with no release claim.
- Extended clean-install probes (boot15/16, uninstall `rc=0`, 300 s `bm install` `rc=0`,
  `aa start` success) validated:
  - signed NativeAOT HAP (51,125,655 B, sha256 `15ffcf4f...ee7e5`) with
    `runtime-mode=aot`, `aot=1`, `aot entry rc=0`, `run_app exited: 0`,
    `X64_HAP_AOT_RESULT ok culture=zh-Hans-CN cultures=860 ... dynamicCode=False`;
  - signed TZDIR/trust probe HAP (99,639,289 B, sha256 `9e1e5c26...cb484`) with extracted
    `tzdata`/`TZDIR`, `zones=419`, `Europe/Berlin` offsets `jan=01:00:00,jul=02:00:00`,
    trust chain custom=True/system=True/self=False(`UntrustedRoot`)/expired=False(`NotTimeValid`),
    host `trust: mode=both ca=.../trust-ca.pem app=1 system=1`. This trust test used the
    local test certificate fixtures injected only into the disposable VM image (no
    network/TLS socket or external communication); the x64 NativeAOT local cross-build needed
    a test-only ILCompiler/libclrjit staging workaround described in the stage-2 note.
- Further clean-install probes (boot17-boot19) validated on the same QEMU TCG VM:
  - **ASP.NET Core** signed HAP (116,529,450 B, sha256 `d37fae4d...54cd0`): minimal Kestrel
    listener on `127.0.0.1` + `HttpClient` self-test returned
    `X64_HAP_ASPNET_RESULT ok ... ping=pong echo=echo-ok sha=b5b36be...8aa08
    framework=.NET 12.0.0-dev`; host `run_app exited: 0`. Full `hello-web`
    suite (Razor/SignalR/cookie auth/DataProtection/HTTPS/H2C/QUIC) was not run on x64.
  - **Real TLS/SslStream handshake** signed HAP (99,684,880 B, sha256 `a81810ce...086b1`;
    local cert fixtures, tzdata 2026.6, trust mode `both`): `tls custom ok=True
    detail=Tls13`, `tls system ok=True detail=Tls13`; self-signed, expired and wrong-host
    rejected with `AuthenticationException`; chain custom/system True, self
    `UntrustedRoot`, expired `NotTimeValid`; TZDIR `zones=419` + `Europe/Berlin` DST
    offsets. Loopback-only; no external/public network TLS.
  - **MAUI/x64 graphics/UI** signed probe HAP (107,685,978 B, sha256 `09231a21...59dc`),
    built from net12 proposal-branch prebuilt MAUI slice assemblies + x64 runtime pack:
    `X64_HAP_MAUI_RESULT state=drawn draws=2 ... drawn:rect=420x140,settled,
    lifecycle:Background,lifecycle:Foreground ... pid=4523`; host status shows
    `window 'main' registered`, `surface state=0 ... 857x499`,
    `canvas 857x499 ready`, `canvas presented (857x499)`, `window created (Window),
    content=ContentPage`, `accessibility provider status=1`. This proves managed MAUI
    host/window/custom GraphicsView draw/present/lifecycle on x64; no pixel readback
    (snapshot_display JPEG write failed) and no official x64 MAUI workload pack yet.
  - **Diagnostics/`createdump`** is blocked by the app-sandbox procfs: `createdump.so` is
    staged/executable and launches with `-d -n -f`, but `/proc` is mounted
    `hidepid=invisible,gid=3009`; a child shell cannot see `/proc/<parent>/mem` or
    `/proc/<parent>/status`, and `/proc/self/mem` is denied. `createdump` therefore fails
    with `Invalid process id: open(/proc/3809/mem) FAILED No such file or directory (2)`,
    exit 255, no dump file. Needs a platform/privileged-context or stock-image check; not a
    pass.
  - x64 SDK shell template gap fixed and carried into active Sdk pack `1.0.10` (pack bumped
    from 1.0.9; manifest/WorkloadDependencies `1.0.23`; published fork prerelease
    `ci-openharmony-workload-12-r9` bundle `openharmony-workload-1.0.23.tar.gz`
    93,586,518 B sha256 `3c29d3d0...3052b`, installed into the minimal 12.0 x64 SDK
    replacing Sdk 1.0.9 with 1.0.10):
    `Index.ets` `resolvePayloadDir` now probes `x86_64` alongside `arm64-v8a`/`arm64`;
    rebuilt `modules.ui.abc` 650,452 B, sha256
    `c846762b6984ace947ac6bf2a99e852bbb783cfa0cee638d78a8176b3c2dcc96`, provenance
    refreshed; `selftest-12-workload.sh` 53/53 (incl. offline Internal.Assets flow and
    the 1.0.11 shell-guard contract), `selftest-x64-probes.sh` 105/105,
    `selftest-build-arkts-shell.sh` 220/0, `selftest-host-trust.sh` 9/9. The unpublished
    next dev repack is manifest/dependencies `1.0.24` / Sdk pack `1.0.11` (UI shell
    `modules.ui.abc` 652,472 B, sha256
    `32e4084104f982626a07683543b5d88fe8ebfa15df20d19d5a298110b7980979`, provenance
    matching `Index.ets` sha `529707d2...81e21`; headless unchanged; r9/1.0.23/Sdk 1.0.10
    remains the published/CI-pinned prerelease and historical packs are unchanged).
    Boot20 QEMU TCG custom-CA/TZ probe
    (`x64hap-tlsdiag-release4.hap`) reports
    `BaseDirectory=/data/storage/el1/bundle/entry/libs/x86_64` and host
    `set_app_context: unchanged snapshot, replay skipped`; boot21-boot24 with 1.0.10-built
    HAPs repeat the unchanged-context status. Historical packs/r8 were not rewritten.
  - Offline ASP.NET static web assets package: `scripts/fetch-aspnetcore-internal-assets.sh`
    stages `Microsoft.AspNetCore.App.Internal.Assets.12.0.0-dev.nupkg` (derived from pinned
    dotnet12 build `12.0.0-alpha.1.26624.101`, source sha256 `fe7e3747...b9ccff`, derived
    649,829 B sha256 `3603ccdf...f9dfe`) into `.feed-extra`; `pack-workload-bundle.sh`
    requires and packs it into 12.0 x64 bundle feeds (fail-closed if absent).
  - Expanded application coverage (boot21-boot24, 1.0.10 shell):
    - ASP.NET Core signed HAP `x64hap-webfull-release4.hap` (122,295,578 B, sha256
      `7eaba6bb11e51b725dd5a65aed9d62bb2a31576b95bb3e53816ae59f21b215df`): two launches
      separated by force-stop returned `X64_HAP_WEB_FULL_RESULT ok passed=18 failed=0` with
      `static-web-assets=ok(len=250527)`, `razor-page=ok`, `dp-persist=ok(new)` then
      `ok(reused)`, plus Kestrel HTTP/1.1, MVC API/Razor views, Blazor negotiate +
      `HtmlRenderer`, SignalR JSON hub over WebSocket, raw WebSocket echo, cookie auth,
      DataProtection, h2c HTTP/2, HTTPS HTTP/1.1+HTTP/2 and diagnostics (`quic=false`);
      loopback-only. HAP sandbox needs explicit `ContentRootPath=AppContext.BaseDirectory`/
      `WebRootPath=wwwroot` for `MapStaticAssets` and explicit `files/dp-keys` because
      `LocalApplicationData` is empty. Boot25 offline HTTP proxy and boot26 offline CRL
      revocation close the local proxy/revocation gaps; public-network TLS and QUIC remain
      open.
    - MAUI/x64 signed HAP `x64hap-maui-release3.hap` (107,685,323 B, sha256
      `61b9f8e0...63a382`): draw/canvas present/accessibility provider status and
      per-window action listener + `tapped` from `uitest uiInput click` passed; boot26-29
      added calibrated Button/Tap/Swipe/Entry input, a11y shadow nodes, app-side pixel
      readback and subwindow attempt (shell failure); screen capture/snapshot remain
      unavailable; official x64 MAUI workload pack still open.
  - Durable probe sources/build script in `ohos-workload/test/x64-probes/`
    (`web-full`, `tls-diag`, `maui-graphics`, offline cert/CRL fixtures, `build-probes.sh`);
    offline contract gate `selftest-x64-probes.sh` is 91 checks and is wired into
    `ohos-workload-selftest`; `ohos-dockerharmony-matrix.yml` now has an `x64-probe-build`
    CI gate (pinned Linux x64 .NET 12 SDK `12.0.100-alpha.1.26615.101` sha256
    `776828e6...3a5731`, workload 1.0.23, pinned OpenHarmony 7.0 public SDK `26.0.0.38`
    tar sha256 `6bf6ae1e...317a4c42`, Java `app_packing_tool.jar`/`hap-sign-tool.jar`
    shims with JDK 17) that builds `web-full` and `tls-diag` and uploads
    `ohos-x64-probe-haps`; runs `51901483510` (artifact id `17893952543`),
    `51903861961` (artifact id `17895485116`, 100,573,966 B) and final probe-source run
    `51913767488` (artifact id `17899081147`, 100,573,795 B, digest `6ae272b4...7dc788`)
    succeeded.
  - Boot25-boot29 extended application coverage:
    - ASP.NET Core offline loopback **HTTP proxy**: `x64hap-webfull-release5.hap`
      (122,306,553 B, sha256 `bc4dfa76...42fc689`) boot25 returned
      `X64_HAP_WEB_FULL_RESULT ok passed=19 failed=0` with all boot24 checks plus
      `http-proxy=ok(hits=1)` (`SocketsHttpHandler` + `WebProxy`, absolute-form request via
      a one-shot local proxy), `static-web-assets=ok(len=250527)`,
      `dp-persist=ok(new)`, h2c/HTTPS/diagnostics (`quic=false`); loopback only.
    - Offline **CRL revocation**: `x64hap-tlsdiag-release6.hap` (99,716,137 B, sha256
      `34ad5071...7b5b8f`, boot26) returned `REVOCATION ok=True chain_good=True
      status_good=[] tls_good=True:Tls13 chain_revoked=False status_revoked=[Revoked]
      tls_revoked=False:AuthenticationException... crl_requests=good=1,revoked=1` using a
      loopback HTTP CRL server on 127.0.0.1:58080 with distinct CDP URLs per leaf and
      `X509ChainPolicy` `CustomRootTrust` + `X509RevocationMode.Online` for chain and
      `SslStream`; reused CDP URL in boot25 showed CRL caching, so fixtures use two URLs.
    - MAUI/x64 `x64hap-maui-release6/7.hap` (107,711,726/107,711,727 B, sha256
      `41a9c59a...d70e86` / `938445a9...54e9d`, boots26-29): accessibility shadow nodes
      (`nodes=9;roles=button=1+group=5+text=2+textInput=1;button=82,390;entry=66,340;display=1280x800@1.00;announce=True`),
      app-side `OH_Drawing_BitmapGetPixels` pixel readback
      `pixels:ok(fill=FF6B35FF,bg=FFFFFFFF)`, calibrated `uitest` input: root tap `tapped`,
      left swipe `swiped:Left`, Button `button-clicked`, Entry `entry-text:x64probe`
      (`uiInput text` character-by-character; full `x64typedx64probe` on boot26, `tyx64probe`
      before timeout on boot29). Window content offsets calibrated `(211,169)` (window
      `[211,132,857,536]`) and `(259,217)` (`[259,180,857,536]` after desktop settle);
      boots27/28 showed input is ignored while `bootstrap0` holds focus until desktop
      settles. `Application.OpenWindow` requested shell subwindow `sub-1`; the shell
      `Index.ets` `createSubWindow` path failed with `Cannot read property getWindowProperties
      of undefined` (`subwindow:Failed:...code=-1`) because KaihongOS resolved
      `createSubWindowWithOptions` with `undefined`. Without the two test-service permissions
      below, `uitest dumpLayout`/`screenCap` failed (broadcast reply timeout / a11y UI-test
      ability permission; `Failed to get display pixelMap`) and `snapshot_display` failed
      (JPEG write error even with developer mode true; VGA monitor uninitialized). Non-fatal
      shell chrome warnings: `getBundleInfoForSelfSync of undefined`, `window decor ...
      Capability not supported`, `setWindowTitle` capability.
    - **Boot30-boot34 characterization** (same test-image-only timing accommodations):
      - **Offline HTTPS CONNECT proxy** in `x64hap-webfull-release6.hap` (122,324,143 B,
        sha256 `b7a17cb8...32a79c`, boot30) returned
        `X64_HAP_WEB_FULL_RESULT ok passed=21 failed=0` with
        `https-proxy=ok(connect=1)` (loopback `CONNECT 127.0.0.1:5443` tunnel to Kestrel
        HTTPS with self-signed cert accepted by probe handler) and
        `https-h3=ok(skipped:quic-unsupported)` / `diagnostics=ok(quic=false)` because the
        HAP omitted `libmsquic.so`. A locally cross-built x86_64 `libmsquic.so` (MsQuic
        2.6.4 + static OpenSSL 3.5.10, 6,715,968 B, sha256
        `ff9d6417...3b885`, `NEEDED=libc.so`, cached at
        `/storage/Users/currentUser/ohos-x64-assets/msquic/lib/libmsquic.so`) is consumed
        by `build-probes.sh` via `X64_MSQUIC_LIB`. Boot31
        `x64hap-webfull-release7.hap` (129,098,572 B, sha256 `97d5d193...e1570`)
        reported `diagnostics=ok(quic=true)` (libmsquic loaded/`System.Net.Quic` available)
        but `https-h3=fail(...unable to establish HTTP/3 connection)`. Boot32 probe
        release8 enabled the documented `System.Net.SocketsHttpHandler.Http3Support`
        AppContext switch and added a direct `quic-loopback` check; direct QUIC server failed
        on missing mandatory `DefaultCloseErrorCode`/`DefaultStreamErrorCode` in the probe
        options (default -1 fails validation, sending TLS alert UserCanceled), fixed in
        release9. Boot33 `x64hap-webfull-release9.hap` (129,116,095 B, sha256
        `969eb0e7...b418a`) returned `passed=21 failed=1` with
        `quic-loopback=ok(ok(loopback))` and
        `diagnostics=ok(ok(quic=true,allowHttp3=true,isLinux=true,isOpenHarmony=true))`;
        only Kestrel `https-h3` failed (`HttpRequestException:Requesting HTTP version 3.0
        with version policy RequestVersionExact while unable to establish HTTP/3
        connection.`, no inner exception). The diagnostics disproved the earlier predicate
        hypothesis: `TargetsLinux` is true for `TargetOS=openharmony`, so
        `OperatingSystem.IsLinux()` is true, `GlobalHttpSettings.AllowHttp3` already defaults
        true, and `System.Net.Quic/Interop/msquic.cs` already selects Linux constants (no
        runtime predicate fix is needed or staged). Boot34 release10 (129,120,701 B, sha256
        `a92a3b6c...fc91bd`) removed the forced AppContext switch, added direct
        `quic-kestrel` h3 handshake and System.Net.Http/Quic EventSource + Kestrel
        Debug/Trace logging: `passed=22 failed=1` with
        `quic-loopback=ok(ok(loopback))`, `quic-kestrel=ok(ok(alpn=h3))`,
        `diagnostics=ok(ok(quic=true,allowHttp3=true,isLinux=true,isOpenHarmony=true))`, and
        only `https-h3` failed. The 163,988 B console log shows Kestrel's QUIC listener on
        `127.0.0.1:5443` and a completed h3 handshake for quic-kestrel, but HttpClient makes
        no HTTP/3 QUIC attempt before `ThrowGetVersionException`. IL inspection of the
        runtime-pack `System.Net.Http.dll` shows the HTTP/3 client path was trimmed at build
        time: `HttpConnectionPool.SendWithVersionDetectionAndRetryAsync` has no call to
        `TrySendUsingHttp3Async` (method absent) and treats `QuicConnection.IsSupported` as
        constant false (`ldc.i4.0`), clearing `_http3Enabled`, although `System.Net.Quic.dll`
        works. The arm64 12.0.0-dev feasibility `System.Net.Http.dll` (sha256
        `a64a9c72...85623b6`) has the same trimmed path, consistent with library-build
        ILLink resolving a PlatformNotSupported `System.Net.Quic` flavor
        (`IsSupported => false`). This is a runtime-pack build/trimming blocker requiring a
        runtime pack rebuild, not a KaihongOS limitation or probe-switch issue; no runtime
        source changes are staged.
      - **Presented-surface capture recovered on the test image**: after adding
        `ohos.permission.ACCESSIBILITY_EXTENSION_ABILITY` and
        `ohos.permission.CAPTURE_SCREEN` to the disposable root test service,
        `uitest dumpLayout` saved 14,654 B JSON (23 nodes: window `[211,132][1068,668]`,
        `DecorBar`, title `Text` `x64hap-maui`, `XComponent` `[211,169][1068,668]`, `A11Y`
        button, system buttons), and `uitest screenCap` saved a valid 1280x800 RGBA PNG
        (267,777 B, sha256
        `37a9f17bbdb5e22a53bdf64d9b263993beafa527770e5bd2e205ffa7c83c0ae8`; both `.png`
        and `.jpeg` outputs are PNG) whose pixels match the MAUI palette and geometry
        (`#FF6B35` GraphicsView `[219,177]-[622,300]`, `#FF4500` BoxView
        `[227,403]-[526,482]`, `#4169E1` Button `[227,535]-[359,582]`).
        `snapshot_display` still fails (`.png` suffix rejected; `.jpeg` write fails while
        DMS reports `GetScreenSnapshot: Failed to get pixelmap from RS, return nullptr!`);
        its failure is a snapshot_display/DMS-RS path limitation, not absence of a
        presented surface. These two permissions are test-image service accommodations,
        not product changes.
      - **Subwindow platform limit**: boot30 `x64hap-maui-release8.hap` (107,717,900 B,
        sha256 `061198fe...5566d8a`, embedded guard shell abc sha256
        `32e40841...80979`) kept a11y/pixels unchanged and changed the former TypeError
        into `window.findWindow(...) failed: ... The window is not created or destroyed.`
        (`1300002`) with `subwindow:Failed:...code=801`. The KaihongOS 6.1 x86 runtime
        neither returns nor creates a child window for `createSubWindowWithOptions`;
        x64 multi-window is therefore marked unsupported on this image (the shell guard
        is staged in the unpublished 1.0.11 Sdk pack so future runtimes fail honestly).
      - **createdump boundary**: boot31/boot32 `x64hap-tlsdiag-release8.hap`
        (99,408,916 B, sha256 `7b722dbf...598a72`; built without tzdata so TZPROBE was
        unset/1 zone) preserved TLS/trust/revocation results and reported
        `PROCDIAG proc_mount=proc /proc proc rw,relatime,gid=3009,hidepid=invisible`, app
        `dumpable_before=0`, `SHELLDIAG` child `/proc/4796/mem` and status ENOENT, and
        `CREATEDUMP exit=255 ... open(/proc/4796/mem) FAILED No such file or directory
        (2) ... Failure took 4ms`. After the dump attempt, `PROCBLOCK ... gid=20020058
        dumpable_before=0 prctl_set_rc=0 ... dumpable_after=1 restore_rc=0
        self_mem_after=exists=True open=True parent_mem_after=exists=False
        self_maps=ok(...) core_pattern=core ptrace_scope=<absent>`. Boot30 (calling
        `PR_SET_DUMPABLE=1` before createdump) made the app stop producing a result for
        the 900 s poll as createdump entered the ptrace-attach/suspend path. A privileged
        root service in gid `readproc` can read `/proc/<pid>/mem` and maps, but
        `createdump` only dumps its parent PID (no target-PID option; boot32 root
        invocation returned `Unrecognized argument`), so an app-spawned unprivileged
        child still cannot open the parent proc entries. Unprivileged app-sandbox
        auto-createdump remains unsupported/unsafe on this image pending a platform
        procfs/dump policy decision.
    - **HTTP/3 client runtime-pack trim fix (P0) and boot35 (2026-12-26)**: root cause was
      cross-targeting ILLink implementation-reference resolution in `eng/illink.targets`:
      OpenHarmony has no `-openharmony` managed TFM, and `GetProjectWithBestTargetFrameworks`
      with the `net12.0-openharmony` candidate mapped to the platform-agnostic `net12.0`
      `System.Net.Quic` flavor (`IsSupported => false`, PNSE), so ILLink trimmed
      `HttpConnectionPool.TrySendUsingHttp3Async` from runtime-pack `System.Net.Http.dll`
      (both x64 and arm64 12.0.0-dev feasibility packs); predicates were already correct
      (`isLinux=true`, `allowHttp3=true`). Fork-local fix `d838dbe27cd` adds
      `_GetOpenHarmonyProjectWithBestTargetFrameworksForILLink`, selected when
      `TargetsOpenHarmony=true`, resolving implementation refs with the `-linux` candidate
      (`net12.0-linux` -> `net12.0-unix`) without changing the portable RID graph.
      `ohos-x64-feasibility.yml` run `51952951541` (`build-x64` success) produced the rebuilt
      runtime pack `Microsoft.NETCore.App.Runtime.openharmony-x64.12.0.0-dev.nupkg`
      (18,186,814 B, sha256
      `b781c612a2449f35ce0d478c0ae3ef44e38ed0fa2c6b86e880030ff47eb0057a`) whose
      `System.Net.Http.dll` (sha256
      `6bfdb4d6139a08c732481c4f7cc9e7db014a3aaba8796b2935c775200e62a6a0`) retains
      `TrySendUsingHttp3Async` (IL verified). Its managed probe failed only because the
      workflow downloaded r8 workload 1.0.22 lacking x86_64 ICU assets; pin fixed to
      r9/1.0.23 in `3c40df260f8`, and rerun `51957945095` succeeded (all three jobs
      including `x64 DockerHarmony managed probe`). Boot35 installed signed
      `x64hap-webfull.hap` (129,175,998 B, sha256
      `4e9da98757a923fd214fc38926570dd6e73af0fe935436c1c26fbf69de756283`, fixed pack +
      1.0.11 shell abc sha256 `32e40841...80979`) (`bm install rc=0`, `aa start rc=0`) and
      returned `X64_HAP_WEB_FULL_RESULT ok passed=23 failed=0` with
      `https-h3=ok(ok(http/3))`, `quic-loopback=ok(ok(loopback))`,
      `quic-kestrel=ok(ok(alpn=h3))`,
      `diagnostics=ok(ok(quic=true,allowHttp3=true,isLinux=true,isOpenHarmony=true))`,
      `run_app exited: 0`; the 189,771 B console log shows `InjectNewHttp3ConnectionAsync`
      and `HTTP/3 GET https://127.0.0.1:5443/health - 200` over loopback. The final signed
      JIT probe HAPs with the fixed pack are `x64hap-console-jit.hap` (99,365,658 B, sha256
      `83cb6359...1141de527`), `x64hap-tlsdiag.hap` (99,779,701 B, sha256
      `7ee15032...902d9cd5`), `x64hap-webfull.hap` (129,175,998 B, sha256
      `4e9da987...756283`) and `x64hap-maui.hap` (107,773,197 B, sha256
      `e9a6acb3...2d93b60`); `hap-sign-tool verify-app` passed. `ohos-workload` committed the
      detailed VMware/physical manual and kit scripts (`6b4cfbba122` on
      `feature/openharmony-12`, mirrored `970d5a5` on `feat/x64-icu-bundle`) and published
      prerelease `x64-kaihongos-test-kit-20261226` with `x64-kaihongos-test-kit.tar.gz`
      (216,242,983 B, sha256
      `340282f5ad67a2998d9e1c1b939acfba013dea5742ad237af2da68833185966f`).
    - Detailed logs/hashes are in the stage-2 note. No x64 release/feed/GA claim;
      public-network TLS and public-network HTTP/3, official x64 MAUI pack and the
      createdump procfs/policy decision remain open; x64 multi-window is recorded
      unsupported on stock 6.1.2.00, presented-surface capture works for all three
      methods on the stock VMware image, and the x64 runtime-pack HTTP/3 client trim
      blocker was fixed in `d838dbe27cd` and validated loopback on boot35 and on the
      stock VMware VM (`passed=23 failed=0`, `https-h3=ok(http/3)`).

### 2.7 2026-12-28 official stock KaihongOS 6.1.2.00 x86_64 VMware validation

Unmodified official `KaihongOS 6.1.2.00` / `OpenHarmony-6.1.0.35` / API 23 /
`x86_64_system` / `pc` / kernel `6.6.101` image on VMware Workstation Pro 17.6.4
(Windows 11 host, UEFI, 8 vCPU, 16 GB RAM, 3D acceleration, 1280x800@1.00), using the
signed HAPs from `x64-kaihongos-test-kit-20261226` (HAP binaries unchanged in the
revised `x64-kaihongos-test-kit-20261228` manual-only revision):

- **T0/T1 environment & packaging**: stock image, no test root CA or test-service
  permissions injected; clean install/uninstall/start `rc=0` for all five HAPs; kit
  SHA256 verification OK.
- **T2 JIT / T3 NativeAOT**: `X64_HAP_RESULT ok culture=zh-Hans-CN cultures=860
  framework=.NET 12.0.0-dev os=Linux 6.6.101 ...`, `BaseDirectory=/data/storage/el1/bundle/entry/libs/x86_64`,
  ICU 74.2/app globalization, `run_app exited: 0`; AOT
  `X64_HAP_AOT_RESULT ok ... dynamicCode=False`, `aot=1`, `aot entry rc=0`, `run_app exited: 0`.
- **T4 TLS/trust/CRL/TZDIR/diagnostics**:
  - `chain custom ok=True status=[]`, `tls custom ok=True detail=Tls13`;
  - `chain self` (`UntrustedRoot`), `chain expired` (`NotTimeValid`),
    `tls self/expired/wrong_host` correctly rejected;
  - `chain system ok=False status=[PartialChain]` and `tls system ok=False
    AuthenticationException` are the **expected stock-image negative result**: the
    probe's `system-leaf.pem` is issued by private fixture `system-root.pem`
    (`CN=Maui Trust Probe System Root`), which is not in the HAP `trust-ca.pem` and not
    in the unmodified stock `/system/etc/security/certificates`. The QEMU test image
    previously injected that fixture root; a stock image must reject it. This is not a
    runtime regression. The manual was revised on 2026-12-28
    (`ohos-workload` `d0e68c5` / mirrored `34c9c9e`) to state this stock/ injected
    expectation and to require a separately declared injected test image for a positive
    system-trust check.
  - `REVOCATION ok=True`, `crl_requests=good=1,revoked=1`, revoked chain/TLS rejected;
  - `TZPROBE ... zones=419`, Berlin `jan=01:00:00,jul=02:00:00`;
  - `PROCDIAG proc_mount=proc /proc proc rw,relatime,gid=3009,hidepid=invisible 0 0`,
    `dumpable_before=0`, `CREATEDUMP exit=255 ... open(/proc/25335/mem) FAILED No such
    file or directory (2)`, `PROCBLOCK ... self_maps=ok(lines=4451,bytes=494403)`;
    confirms the `createdump` procfs boundary on the stock image too.
- **T5 ASP.NET Core loopback**: both runs `passed=23 failed=0`; run1
  `dp-persist=ok(ok(new))`, run2 `ok(ok(reused))`; `https-h3=ok(ok(http/3))`,
  `quic-loopback=ok(ok(loopback))`, `quic-kestrel=ok(ok(alpn=h3))`,
  `diagnostics=ok(ok(quic=true,allowHttp3=true,isLinux=true,isOpenHarmony=true))`; status
  `run_app exited: 0`. Existing console shutdown `ObjectDisposedException`/connection-abort
  trace noise does not affect the result.
- **T6/T7/T8 MAUI**: `state=drawn draws=2`, `nodes=9`
  (`button=1+group=5+text=2+textInput=1`), `button=82,390`, `entry=66,340`,
  `display=1280x800@1.00`, `announce=True`, `pixels:ok(fill=FF6B35FF,bg=FFFFFFFF)`;
  system input produced tap/swipe-left/button-clicked and final `entry-text:x64probe`
  (IME composition `向4`/`向` retry recorded in result), and `subwindow-open:...` then
  `subwindow:Failed:surface=:id=0:bounds=0x0:code=801` followed by
  Suspended/Resumed without crash.
- **T9 capture/layout baseline**: on the stock image all three commands succeeded:
  `uitest dumpLayout` JSON 23 nodes (`layout.json` 14,453 B, window `XComponent`
  `[0,37][857,536]`, title `x64hap-maui`), `uitest screenCap` PNG 1280x800 RGBA
  (`screen.png` 103,342 B, palette includes `#FF6B35`, `#FF4500`, `#483D8B`), and
  `snapshot_display` JPEG 1280x800 (`snapshot.jpeg` 45,571 B).
- **T10 stability/logs**: MAUI PID `25709` alive from 06:14:09 to 06:25:05
  (~10m56s), `draws=32919`; hilog 6352 lines with zero `THREAD_BLOCK`, `AppFreeze`,
  `LIFECYCLE_TIMEOUT`, fatal signals/segv/abort/crash markers.
- **Artifacts**: full returned archive `x64-kit-results-20261228-062505.tar.gz` sha256
  `6e966df9a26c0d41ebb044c4440706aacc99f8a68a9a3eb1ce9e7424a5b3b243`;
  clean V6.1.2.00 archive `x64-kit-results-612-clean-20261228.tar.gz` sha256
  `1cfa3437b97f76625e384e987efe4cb8b6d9ccf4e5d78f9e3a3e345cf0794865`;
  verification report `V6.1.2.00-verification-report.md`. The report's strict
  "not passed" label rests solely on the T4 system-fixture expectation corrected by the
  2026-12-28 manual revision; runtime checks T0–T3, T4 custom/CRL/TZDIR/diagnostics,
  T5–T11 all passed. Revised manual-only kit prerelease
  `x64-kaihongos-test-kit-20261228` tarball sha256
  `a580c5fe02aa97c8de0fe5670879646cb4dda62d8ebcb229464b1cd443025f28` (same HAP binaries).
- **Revised-kit clean rerun (2026-12-28)**: the same stock V6.1.2.00 VMware VM was
  re-run with the `x64-kaihongos-test-kit-20261228` manual revision (`TEST-PLAN.md`
  sha256 `8f805ebe6d877fe4d01d14b68642ce664a18849e097cd677375768af9ec9aea2`,
  HAP/scripts identical to 20261226 and guest `verify-x64-kit.sh` all OK). Under the
  revised stock criteria T0–T11 all passed and the second report records **通过**:
  baseline JIT/AOT `ok` (`run_app exited: 0`), T4 custom/TLS pass + stock system
  `PartialChain`/`AuthenticationException` expected negative + CRL/TZDIR pass +
  createdump `exit=255` boundary, WebFull run1/run2 `passed=23 failed=0` with
  `dp-persist=ok(ok(new))` → `ok(ok(reused))` and `https-h3=ok(ok(http/3))`, MAUI
  `state=drawn`/`nodes=9`/pixels/`tapped`/`swiped:Left`/`button-clicked` with clean
  `entry-text:x64probe` (no IME noise) and subwindow `code=801`, capture all three
  files (layout 23 nodes, PNG/JPEG 1280x800), and MAUI PID 2678 alive 17:09:54–17:20:38
  (~10m44s, `draws=11606`) with hilog 5950 lines and zero fatal/freeze/crash markers.
  Note: the report text says final `last_extra=x64probe`, but the final saved
  `maui-result-172038.txt` has `last_extra=Failed:surface=:id=0:bounds=0x0:code=801`
  because the subwindow event appends after input; the `entry-text` sequence is clean
  and ends at `x64probe` (functional pass, wording correction only).
  Result archive sha256: clean `x64-kit-results-20261228-170915-clean.tar.gz`
  `c30c98a9fcc54a59fe5bf902faebf2bbd6f52b4d69ae6a30382bf07664318e71`; full
  `x64-kit-results-20261228-172038.tar.gz`
  `eac13bef47f550553cb5c2a2f13de290087ce6b32c550dbef98755db2e298841`.

### 2.8 2026-12-28 ILLink HTTP/3 fix promoted to 12.0 dev and arm64 regression

- The fork-local ILLink fix `d838dbe27cd` (`eng/illink.targets`
  `_GetOpenHarmonyProjectWithBestTargetFrameworksForILLink`, resolving OpenHarmony
  implementation refs via `net12.0-linux` -> `net12.0-unix`) was cherry-picked onto the
  active 12.0 development branch `feature/openharmony` as commit `04b86bc62b3`
  (HTTP/3 trim was previously confirmed in both x64 and arm64 12.0.0-dev feasibility
  packs). The frozen `11.0.2` line and historical branches/tags were not modified.
- Arm64 regression build: `ohos-nativeaot-gate-probe.yml` run `52188447643` on
  `feature/openharmony` @ `ba222af572e` (variant `allpacks`, subset
  `clr+libs+packs`, `run_consumer_e2e=false`) **succeeded**; OpenSSL 3.5.10 LTS static
  build, arm64 bootstrap build, package validation and runtime-feed upload all passed.
  (An initial run `52185340029` built and validated packages successfully but failed in
  the optional consumer-E2E restore because the local feed did not contain
  `Microsoft.AspNetCore.App.Runtime.openharmony-arm64` (NU1101), unrelated to the
  ILLink change; the validation rerun skipped that consumer E2E step.)
- Downloaded artifact `ohos-nativeaot-runtime-feed-allpacks` from run `52188447643`:
  `Microsoft.NETCore.App.Runtime.openharmony-arm64.12.0.0-dev.nupkg` (18,118,176 B,
  sha256 `964e91c82a1b17247fac6a6c13818d9015711f3ab1801101c353c3e111ba333d`);
  its `runtimes/openharmony-arm64/lib/net12.0/System.Net.Http.dll` (579,584 B, sha256
  `d2429330fb2ad683e05eda0a726bd1342b2a17c257a79163e9416d8c8c70cdf2`) **contains
  `System.Net.Http.HttpConnectionPool.TrySendUsingHttp3Async`** (IL dump verified),
  whereas the prior arm64 12.0.0-dev feasibility pack DLL (`a64a9c72...85623b6`) had the
  HTTP/3 client path trimmed. Arm64 runtime device execution remains part of the existing
  arm64 release gates; this closes the build/pack IL regression check.

- **Arm64 12.0 device regression (2026-12-28)**: built a temporary arm64 WebFull probe HAP
  targeting `net12.0-openharmony26.0` (`bundle demo.example.com`, signed with the device
  debug profile) embedding the fixed arm64 runtime pack (`System.Net.Http.dll` sha256
  `d2429330...`), arm64 `libmsquic.so` (`d0eca6f0...`, ELF AArch64) and the Sdk 1.0.10 demo
  UI shell (650,348 B, sha256 `d5d4dc984469c93090fb2ad4bcbfbd158906bf5381f4d609b40645dc61fe369b`);
  signed HAP 122,604,739 B sha256
  `5af31bf0a66aa6b6068839f0691c19bca2aaaad8cd8f8acd68908d1b1e2e298c`. On the
  HAD-W32/HAD-W24 device (`HarmonyOS 7.0.0.136(SP7C00E100R13P5)`,
  `OpenHarmony-7.0.0.130`, API 26, aarch64, 2in1; hdc `127.0.0.1:44041`), clean install and
  `aa start` succeeded; WebFull run1 returned
  `X64_HAP_WEB_FULL_RESULT ok passed=23 failed=0 ... dp-persist=ok(ok(new)) ...
  https-h3=ok(ok(http/3)); quic-loopback=ok(ok(loopback)); quic-kestrel=ok(ok(alpn=h3));
  diagnostics=ok(ok(quic=true,allowHttp3=true,isLinux=true,isOpenHarmony=true))
  framework=.NET 12.0.0-dev` (result sha256
  `34d415dda0f5f360971983f5f60f49128584b31823f6431b46c39ae51ea6337e`); force-stop and restart
  without uninstall returned `passed=23 failed=0` with `dp-persist=ok(ok(reused))` (sha256
  `e2cf52b59290099e90bcd11a33df35b65cc59b915a055bd5d26b4ba5aba733fd`). The test app was
  uninstalled afterwards. (The temporary harness exposed the final result via a loopback
  `/probe-result` endpoint and held the process briefly for host collection; the 23 checks
  were unchanged.)
- **Runtime-pack CI guards (2026-12-28)**: commit `eedbd978aca` on feasibility (mirrored as
  `6de59b5d3b8` on `feature/openharmony`) adds
  `scripts/check-openharmony-http3-il.cs` and `scripts/check-openharmony-http3-pack.sh`
  verifying that `System.Net.Http.dll` keeps `TrySendUsingHttp3Async`, calls it from
  `HttpConnectionPool` methods, and references `QuicConnection.get_IsSupported`. Wired into
  `ohos-x64-feasibility.yml` after the x64 build and `ohos-nativeaot-gate-probe.yml` after
  package validation. Local positive/negative checks pass/fail as expected (fixed x64
  `6bfdb4d6...` and arm64 `d2429330...` pass; old trimmed x64 `ccaabffb...` and arm64
  `a64a9c72...` fail). CI runs `52261863951` (x64 feasibility, all jobs + guard step
  success) and `52261869584` (arm64 allpacks, guard step success) are both green.

- **Local x64 MAUI workload pack (2026-12-28)**: added local packaging/maintenance under
  `ohos-workload/scripts/make-maui-x64-workload-pack.py` producing the unpublished
  `maui-openharmony` 12.0.0-dev workload bundle (SDK + 9 library packs from `maui-ohos`
  net12.0-openharmony23.0 artifacts + `.buildtasks` + workload SDK/manifest sources). Local
  install into `sdk12-x64-test2` and `UseMaui=true` x64 probe publish succeeded with no
  `X64_MAUI_LIBS` or direct assembly references (unsigned HAP 106,515,318 B sha256
  `65ec8cee0e533413c7ad3800aede89d93112f5fa13e46d07dd1210bf6c733a27`, fixed runtime DLL
  `6bfdb4d6...`, shell `32e40841...`; signed HAP 108,626,097 B sha256
  `943189bb468dff1c7ba4dc9b12eff7f1da1a93fec865d046dc488f0a0c2fafff`). Local feasibility
  only (no templates/other TFMs, no official pack publish/tag). Local QEMU TCG boot41
  (disposable test image) ran the workload-built signed HAP to
  `X64_HAP_MAUI_RESULT state=drawn draws=1 events=surface:state=Created,frame:first,run:starting-host,window-built,window-created,app-started,window-activated,drawn:rect=420x140`
  with status `application handler attached`/`window created`/`canvas 857x499
  ready/presented`/`accessibility provider status=1`; result file sha256
  `aa26f0f9721aa5b2bc8d4c843ebf277cb120dc57ff364186fee74c84a0de3bff`. D1–D4/API board
  remains pending.
- **Local x64 MAUI workload pack maintenance refresh (2026-12-29)**: added
  `ohos-workload/scripts/build-maui-x64-slice.sh` to build the six slice projects and six
  netstandard2.0 build-task projects from source (`_MauiBuildTasksLocation` staging,
  `BuildTaskOnlyBuild=true`, atomic `.buildtasks` replacement, 85 files) and extended
  `make-maui-x64-workload-pack.py` provenance with `SOURCE.txt` (maui commit
  `f61ccb1d5e...`, dirty=false, artifact/`.buildtasks`/feed SHA256s). Clean uninstall/reinstall
  into `sdk12-x64-test2` used the refreshed 10-package bundle; the workload-built unsigned
  probe HAP is 106,520,438 B sha256
  `aa0f56a29d0e66b5aaeefe0d37e972879387b479564c39462f9cd5fa84d936c6` (signed SDK test release
  profile: 108,630,704 B sha256
  `c3c287eed496c59975f7596c3dd280638512a773b9cd20ffdd4c6a6354bcd1ff`, `verify-app` success)
  with fresh `Microsoft.Maui.dll`/`Microsoft.Maui.Controls.dll` (`44e552df...`/`895e443f...`),
  fixed runtime DLL `6bfdb4d6...`, shell `32e40841...`; `selftest-maui-x64-workload.sh` is
  25/25.
- **Local x64 MAUI workload pack full probe (boot44, 2026-12-29)**: on the disposable QEMU TCG
  test image the signed refreshed workload HAP returned
  `X64_HAP_MAUI_RESULT state=drawn draws=611 events=surface:state=Created,frame:first,run:starting-host,window-built,window-created,app-started,window-activated,drawn:rect=420x140,settled,a11y:nodes=9;roles=button=1+group=5+text=2+textInput=1;button=82,390;entry=66,340;display=1280x800@1.00;announce=True,pixels:ok(fill=FF6B35FF,bg=FFFFFFFF),touch-down:381/183,tapped,touch-up:381/183,touch-down:241/83,tapped,touch-up:241/83,touch-down:400/250,tapped,touch-up:400/250,touch-down:650/450,swiped:Left,touch-up:150/450,touch-down:82/390,button-clicked,tapped,touch-up:82/390,touch-down:66/340,tapped,touch-up:66/340,touch-down:66/340,tapped,touch-up:66/340,entry-text:x64probe,entry-text:x64probet,entry-text:x64probetype,entry-text:x64probetyped,subwindow-open:requested,subwindow-open:returned,subwindow:Failed:surface=:id=0:bounds=0x0:code=801 last_extra=Failed:surface=:id=0:bounds=0x0:code=801 framework=.NET 12.0.0-dev pid=4398`;
  status recorded `application handler attached`, `window created (Window), content=ContentPage`,
  `canvas 857x499 ready`/`presented`, `accessibility provider status=1`, per-window action
  listener, `OpenWindow requested subwindow surface 'sub-1' from the shell` and `subwindow
  Failed ... code=801` with no crash. Result sha256 `f63ef7b4...578b52e`, status sha256
  `6a7d9f4d...ff00527c`, log sha256 `3ffa49cf...aac192`; this aligns with the existing
  `X64_MAUI_LIBS`/stock MAUI probe expectations (9-node a11y roles, pixel fill, tap/swipe/button/
  entry input, primary window lifecycle, honest subwindow guard) and remains local feasibility
  only. Evidence: `ohos-workload/dist/maui-x64-workload-evidence-20261229/`.
- **Local 12.0 dev repack refresh (2026-12-28)**: `ohos-workload` tracked runtime pack metadata
  was updated from the fixed packs (x64 repository commit `d838dbe27cd...`, `System.Net.Http.dll`
  sha256 `6bfdb4d6...`; arm64 repository commit `ba222af5...`, `System.Net.Http.dll` sha256
  `d2429330...`; payloads remain git-ignored) and the local unpublished bundle
  `dist/openharmony-workload-1.0.24.tar.gz` (93,646,325 B, sha256
  `c8c75f8e9e51a2efe7fdb143bde79897e734cc6b41be9be131fc634b689668c6`) was built and
  installed offline into a minimal-SDK copy (`openharmony 1.0.24/12.0.100`, Sdk pack 1.0.11
  active, fixed DLL hashes preserved); no publish, tag, or CI pin change. x64 MAUI has a local
  experimental `maui-openharmony` 12.0.0-dev workload pack (see bullets above) and passes
  `UseMaui=true` full probe build/run, but remains without an official Microsoft workload pack;
  existing x64 kit probes still use `X64_MAUI_LIBS`.

### 2.9 2026-12-28 public-network capability track (separate from offline baseline)

- The explicit public-network capability request is advanced as a separate track documented in
  `2026-12-28-ohos-public-network-capability.md`; it is not mixed into the stock offline/loopback
  acceptance baseline and does not modify system trust stores, release assets, or frozen lines.
- Probe: `ohos-workload/test/public-net-probe/` with read-only allowlisted checks (GET only,
  `UseProxy = false`, no credentials): DNS and system-trust TLS 1.2/1.3 to `api.github.com` and
  `cloudflare-quic.com`, HTTP/2 GET `https://api.github.com/` (with `User-Agent`), HTTP/3 GET
  `https://cloudflare-quic.com/` via `System.Net.Quic` + bundled OHOS `libmsquic.so`,
  allowlisted negative `expired/self-signed/wrong.host/untrusted-root.badssl.com` TLS
  endpoints (expected rejection), plus a diagnostic-only online revocation chain build.
  Contract selftest `ohos-workload/scripts/selftest-public-net-probe.sh` is 33/33.
- Arm64 real device (HAD-W32/HAD-W24 API 26, `demo.example.com`, fixed arm64 runtime pack):
  unsigned HAP 97,653,283 B sha256
  `bd0fa83c6c3401daa66a7b3456c987a069f0aef690859052901afca425c54173`; signed HAP 99,555,446 B
  sha256 `565c390ff8306f580a0bda5d9cda29c2f52d6ce43d01076630ee905a2061e6b4`; result
  `PUBLICNET_RESULT ok passed=5 failed=0` with `Tls13` on both hosts, `http2-api-github=ok(http/2
  status=200)`, `http3-cloudflare-quic=ok(http/3 status=200)`; diagnostic
  `revocation-api-github ok=True status=[]` (not proof of CRL/OCSP fetching or revoked-leaf
  handling). Device hilog dump sha256
  `1aa2834beccaef770d29385eb08929e3064bfe5a2b532b8f870cbddddbf5c035`.
- x64 follow-up: an x64 public-net HAP (release test profile, bundle
  `mauidemo.dotnet.springmin.com`) was built with the fixed x64 runtime pack
  (`System.Net.Http.dll` sha256 `6bfdb4d6...`) and x86_64 `libmsquic.so` (`ff9d6417...`); signed
  HAP 106,165,996 B sha256
  `914c2dc598cc674f2226f9725e0c02ff9feff287b3b409d3b4dd3f760620c10b`. Local QEMU TCG boot38
  (disposable stage-2 test image, not stock baseline) returned
  `PUBLICNET_RESULT ok passed=5 failed=0` with `Tls13` on both hosts, HTTP/2 200, HTTP/3 200
  and diagnostic revocation `ok=True status=[]` (result file sha256
  `e0eded2b2a6f0dbefa147160a4c0c78de1f2451b08198e91561e95b3418637d8`). Earlier boot36/37
  failed only the first cold TLS attempt (15 s timeout / 39 s EOF) while HTTP/2 to the same
  host succeeded; the probe now widens timeouts and retries transient TLS failures up to 3
  attempts (arm64 rerun 5/5). After explicit user approval of specific third-party test
  sites, the probe added allowlisted `expired/self-signed/wrong.host/untrusted-root.badssl.com`
  negative checks; local QEMU TCG boot40 with the rebuilt x64 HAP passed 9/9
  (`PUBLICNET_RESULT ok passed=9 failed=0`, all four rejected via `AuthenticationException`,
  result file sha256 `5465875d...6ca159b`) and after manual device unlock the clean arm64
  9-check run also passed 9/9 (HAP hashes unsigned `85777ddc...12b36d` / signed
  `717ea35e...15c2ee2`; hilog sha256 `e37041e5...f7f52`). Extended controlled revocation
  fixtures cover missing CRL 404, stalled CRL 5 s timeout, OCSP AIA request attempt
  (unavailable responder rejects), and the positive OCSP fixture validated on 2026-12-29 in
  both modes (`chain revoc_ocsp_good ok=True status=[]`, `case revoc_ocsp_good ok=True`,
  `ocsp_good_requests=1`). Stock x64 public-network validation completed on 2026-12-29 on
  stock KaihongOS 6.1.2.00 x86_64/API 23 using signed HAP
  `x64hap-publicnet.hap` from prerelease `x64-kaihongos-publicnet-probe-20261229`:
  `PUBLICNET_RESULT ok passed=9 failed=0` (tarball sha256
  `aef5480a0cd5fd6c5c6674ccc12c7ed7e0a0b5187445e21ef2e07842b849d97c`); first-run
  `tls-expired-badssl` was `ok(rejected:transport:...)`. A 2026-12-29 strict rerun obtained
  `ok(rejected:Authentication failed, see inner exception.)` with full 9/9 (tarball sha256
  `e7d44fe75cdd3afe6b1eb6e0e1f160ce9ae56e623e24ea1b682b17fd282f2fa5`); rerun
  self-signed/untrusted-root were transport rejections, so across the two runs each badssl
  endpoint has at least one strict `AuthenticationException` (no single run all four strict;
  both contract PASS). See runbooks
  `ohos-workload/docs/openharmony-x64-vmware-public-network-9check.md` §8 and
  `ohos-workload/docs/openharmony-x64-vmware-public-network-expired-badssl-rerun.md` §6;
  evidence `dist/public-net-evidence-20261229-stock-vmware/` and
  `dist/expired-badssl-rerun-evidence-20261229/`; no x64 release/GA claim.

### 2.10 2027-01-01 synced 1.0.11 handoff V0–V7 validation

- The synced 12.0 / `1.0.24` / Sdk `1.0.11` candidate was validated end-to-end with handoff
  `x64-regression-handoff-20270101.zip` (SHA256 `ca8ae44d...`; exact bundle `f8c5b334...`,
  Sdk nupkg `23eef502...`, 27 MAUI x64 slice DLLs, `libmsquic.so ff9d6417...`, probe source
  with documented 15-minute soak-wait patch). x86 build rebuilt release-profile-signed
  webfull/tlsdiag/maui HAPs and `verify-x64-haps.py`/`verify-x64-kit.sh` passed; V0 PASS:
  x64 host `466297ea...`, arm64 host `44020cab...`, UI abc `0a72c956...`, headless abc
  `51ebc414...`, `INTERNET`+`GET_NETWORK_INFO`, webfull `libmsquic`, tlsdiag tzdata
  (`UTC`/`Etc/UTC`/`Europe/Berlin`), 27 MAUI DLLs with 7 core exact hashes.
- V1–V6 PASS: tlsdiag `cultures=860`, custom TLS1.3 pass, self/expired/wrong_host reject,
  stock system `PartialChain`/`AuthenticationException` expected negative, CRL good/revoked,
  `zones=419`, Berlin offsets, `CREATEDUMP exit=255`, `PROCBLOCK dumpable_before=0`;
  webfull twice `passed=23 failed=0` with `dp-persist` new→reused and HTTP/3/QUIC;
  MAUI `state=drawn`, `nodes=9`, roles, `announce=True`, pixels, root tap/left swipe/button/
  exact `entry-text:x64probe`, final `draws=16942`; a11y provider status=1 + per-window
  action listener; subwindow guard `subwindow:Failed:surface=:id=0:bounds=0x0:code=801`;
  600 s post-input soak (601 s, PID `19092` alive, `draws` 2→16942) with 6751-line hilog and
  zero fatal/crash/ANR markers; capture JPEG/PNG 1280x800, layout (`x64hap-maui`, XComponent
  `[211,146][1068,645]`, TextInput `x64probe`) and result tar complete.
- V7 PASS (optional supplemental probe): self-built release-profile-signed
  `x64hap-webview.hap` (SHA256
  `95a52c6ad97e16caecf3ac458d92f8afa630ba8280fd0f8ae998130128d44cb0`, same exact candidate
  stack) passed offline `HtmlWebViewSource` (`V7-HTML-OK`/`V7_offline_HtmlWebViewSource`,
  `result=Success`) and HTTPS `https://example.com/` (`Example_Domain`, `result=Success`,
  `final offline=ok;https=ok`); offline/online screenshots 1280x800, `online-layout.json`
  shows the `Web [227,259][1052,645]` content, `dotnet-status.txt` a11y status=1,
  `bm-dump.txt` has `INTERNET`+`GET_NETWORK_INFO`, `hilog-v7.txt` 6709 lines with zero
  fatal/crash/ANR markers (pre-existing platform `Ace SegmentButton
  getAccessibilityDescription` TypeError noise only).
- Evidence: updated report SHA256
  `fb95f363b512f320c16c3e13b35b37ab4c4f73b07db50723922501fc03aeb7e8`; V0–V6 result
  `x64-kit-results-20270101-175318.tar.gz` SHA256 `81b9b9ef...`; V7 result
  `x64-v7-results-20270101.tar.gz` SHA256 `f5d5b049...`; persistent archive
  `/storage/Users/currentUser/ohos-evidence/openharmony-workload-1.0.24-1.0.11-20270101/evidence/x64-handoff-20270101.tar.gz`
  SHA256 `fa917e927bfee0ffd0f33244900b3614708e7aa36db76eb6d571ddeb9c8d0a1a`.
- Caveats/scope: external tar lacked build-side provenance/HAP binaries (HAP hashes from
  report/build validation; V7 result tar includes DOM/screenshots/layout/status/hilog/bm-dump);
  V7 accessed `https://example.com/` via VM NAT, outside the V0–V6 offline baseline; target
  `tr` missing caused non-fatal origin autodetect warning and fallback `(211,146)` confirmed
  by saved layout, all inputs hit. Bounded x64 feasibility only; no x64 release/GA claim;
  official 11.0.2 packs remain awaited (expected 2027-01-12) and frozen branches untouched.

### 2.11 2027-01-01 x64 support preparation (API23 contract / asset set 2 / merge set)

- **API 23+ contract enforced:** active Sdk pack 1.0.12 (manifest 1.0.25; historical 1.0.11
  restored unchanged) `OpenHarmony.MinApi.targets` now fails closed during
  restore/build/design-time for x64 (`RuntimeIdentifier=openharmony-x64`, `RuntimeIdentifiers`
  containing it, or `OpenHarmonyAbi=x86_64`) with `TargetPlatformVersion < 23`; actual SDK
  build checks on an installed 1.0.25/1.0.12 test SDK passed x64 API22 fail (API23 error) and
  x64 API23 pass (0 warnings/errors); standalone MSBuild check also covered x64 API20 fail and
  arm64 API20/22 pass. Rebuilt local candidate bundle
  `openharmony-workload-1.0.25.tar.gz` (93,648,308 B, sha256 `cc04d93d...`) / Sdk 1.0.12 nupkg
  (47,877,616 B, sha256 `eb250114...`) archived at
  `/storage/Users/currentUser/ohos-workload-candidates/1.0.25-20270101-minapi/`;
  `verify-x64-workload-bundle.sh --require-x64` PASS; upgrade from 1.0.24/1.0.11 replaced Sdk
  1.0.11 with 1.0.12. `OpenHarmony.Icu.targets` retains the second x64 ICU 74.2/API23 guard.
  Capability matrix and createdump/multi-window decisions:
  `ohos-workload/docs/openharmony-x64-support-matrix.md`.
- **x64 asset set 2 / clean-checkout CI:** `scripts/pack-x64-workload-assets.sh` deterministically
  packs the synced 1.0.11 host (`466297ea...`) + HTTP/3-fixed BCL nupkg (`2d187142...`) into
  `ohos-x64-workload-assets-2.tar.gz` (18,153,454 B, sha256 `60fbd610...`); local copy under
  `/storage/Users/currentUser/ohos-x64-assets/x64-workload-assets-2/`, published 2027-01-01
  as prerelease `springmin/runtime-ohos@ci-x64-workload-assets-2` (asset digest
  `sha256:60fbd610...`, `SHA256SUMS` also uploaded). `fetch-x64-workload-assets.sh` pins set 2 with `file://`/host+nupkg override
  support; `prepare-packs.sh` stages/verifies `X64_HOST_SO`; `verify-x64-workload-bundle.sh`
  validates complete x64 bundles (host/ICU/runtime/BCL/ASP.NET/Internal.Assets, HTTP/3 marker,
  OpenSSL 3.5.10, ELF64 x86_64); `ohos-workload-bundle.yml` accepts `sdk_band` and x64
  host/nupkg URL+SHA inputs and runs the verifier. Selftest `selftest-x64-workload-bundle.sh`
  40/40.
- **durable V7 WebView probe:** `test/x64-probes/webview/` + `build-probes.sh --with-webview`
  + kit `webview` mode (offline HtmlWebViewSource + HTTPS `https://example.com/` public-network
  smoke kept out of offline `all`); compiled against sdk12-x64-test2 workload (0 warnings/
  0 errors); `selftest-x64-probes.sh` 137/137. Local MAUI x64 pack generator now deterministic
  (`SOURCE_DATE_EPOCH`/fixed ZIP timestamps), emits `SHA256SUMS` and base-template SHA
  provenance; synthetic fixture selftest 34/34. `selftest-12-workload.sh` 63/63.
- **focused merge set:** `2027-01-01-ohos-x64-focused-merge-set.md` records that
  runtime-ohos `feature/openharmony` already has all x64 code file deltas, with local
  `prep/x64-focus-merge-20270101` @ `34287c3d404` = feature + r9 workflow pin cherry-pick
  `3c40df260f8`; sdk-ohos has no x64 source delta; ohos-workload prep lives on
  `feature/openharmony-12` @ `8957b0c` (prep `ce8e9a6`, bump `4cdc54d`). Frozen/prep/cleanup branches
  unchanged; no release,
  tag, upstream PR/comment, or push action.

### 2.12 2027-01-02 1.0.25 / Sdk 1.0.12 stock VM regression (V0–V7 PASS)

- Rebuilt candidate bundle `openharmony-workload-1.0.25.tar.gz` (`cc04d93d...`, 93,648,308 B)
  / Sdk 1.0.12 nupkg (`eb250114...`, 47,877,616 B) was validated through handoff
  `x64-regression-handoff-1.0.25.zip` (sha256 `9ff21909...`) on stock KaihongOS
  6.1.2.00 x86_64/API 23 VMware VM (`OpenHarmony-6.1.0.35`, kernel 6.6.101): **V0–V7 PASS**.
  Report `x64-1.0.25-regression-report.md` sha256 `a7565859...`; result tar
  `x64-kit-results-20270102-064427.tar.gz` sha256 `14e5a361...`; complete submission ZIP
  `x64-1.0.25-regression-20270102.zip` sha256 `07e64d0b...` (399,349,062 B, 96 entries) adds
  V7 screenshot `23ef4ab6...` (1280x800, viewed actual example.com page),
  `regression-1.0.25-run.log` and complete `build/`; evidence
  `.../openharmony-workload-1.0.25-1.0.12-20270101/evidence/x64-1.0.25-regression-20270102/`
  (full `VERIFICATION.md`, full ZIP/extraction and SHA256SUMS; earlier partial tar
  `d0072554...` retained).
- Build-side checks: Sdk nupkg host/abc recomputed match; API22 log exact MinApi guard
  failure / API23 Build succeeded 0 warning 0 error; 4 signed HAP hashes match report/
  provenance/kit SHA256SUMS, kit tar matches dir, kit scripts/docs match handoff,
  signed-HAP verify-x64-haps.py PASS; build log 4 `verify-app success`; target 4 installs
  succeeded and bm-dumps `appProvisionType=release`/`os_integration`.
- Raw result checks: V1 TLS/TZDIR `zones=419`/CRL/createdump exit 255 & dumpable 0;
  V2 webfull twice 23/23 (`dp-persist` new→reused, HTTP/3 + direct QUIC);
  V3 MAUI drawn/a11y nodes=9/pixels/input exact `entry-text:x64probe`, final draws 14235;
  V4 a11y status=1; V5 subwindow guard `code=801`; V6 601 s soak (PID 28622 alive),
  hilog 6906 lines 0 fatal, three 1280x800 capture artifacts + layout; V7 durable WebView
  offline `V7-HTML-OK` + HTTPS `https://example.com/` `offline=ok;https=ok`.
- Deviations/limits: x86 build-script API contract fixture hit NU1102 on stock SDK runtime
  pack metadata, successful rerun log supplied (first failed log not supplied) with
  `DirectoryBuildTargetsPath` alignment (candidate materials unchanged; future script
  should embed alignment); root-tap uiInput retried once; webfull console has QUIC teardown
  debug stacks while result remains 23/23; local ARM64 `hap-sign-tool` 26.0.0.38
  `verify-app` returns -106 extensionNum/merkleTreeExtension (tool compatibility; build log
  verify-app success + target install/release bm-dumps + signed-HAP verify-x64-haps.py
  cross-evidence); V7 screenshot and build provenance/HAP/API logs now independently
  verified from full submission. Bounded feasibility only; no x64 release/GA claim.

### 2.13 2027-01-02 KVM (WSL2 nested + Docker QEMU) attempt

- Received `x64-kvm-baremetal-kvm-20270102.zip` (sha256 `fdcb5455...`, 29,320,736 B,
  internal SHA256SUMS 213 entries pass); archived with `VERIFICATION.md` under
  `.../evidence/x64-kvm-6.1.2.00-20270102/`.
- Environment: WSL2 x86_64 (i7-12700H, `/dev/kvm`, nested KVM, vmx 40), QEMU 10.0.13 in
  Debian 13 Docker, `-enable-kvm -machine q35 -cpu host -smp 4 -m 8192`, OVMF, virtio,
  1280x800; official KaihongOS 6.1.2.00 ISO (`cffc8420...`) fresh install; 6.1.1.17 old ISO
  `033d9fc7...` pre-trial (OTA failed). KVM not TCG, but not native Linux KVM host nor
  bare-metal.
- Main 6.1.2.00: V0/V1/V2/V4/V5/V6/V7 PASS; V3 strict FAIL (`entry-text:3x64probe`
  reproducible in both KVM rounds; layout text confirms; `uitest.log` No Error; root cause
  TBD). V6 601 s soak/PID 4723 alive/draws 15337/hilog 6178 fatal 0/capture 1280x800; V7
  HTTPS PASS and screenshot `f379f13d...` viewed.
- Timing: VMware baseline 766 s; KVM 6.1.2.00 809 s (+5.6%), 6.1.1.17 820 s (+7.0%);
  includes ~45 s entry wait; background Lean/arm64-run 100% CPU, WSL2 nested/Docker and
  single run invalidate strict performance conclusions. Gate 1 remains OPEN; bare-metal
  still pending; need quiet native KVM/bare-metal rerun and `3x64probe` investigation.
  Docs: `ohos-workload/docs/openharmony-x64-kvm-6.1.2.00-validation.md`.

### 2.14 2027-01-02 KVM V3 entry diagnostic result

- Received `x64-v3-entry-diag-kvm-20270102.zip` (sha256 `28e92458...`, 6,849,412 B;
  internal SHA256SUMS 61 entries pass), archived with `VERIFICATION.md` under
  `.../evidence/x64-v3-entry-diagnostic-20270102/`.
- Same KVM 6.1.2.00/WSL2+Docker QEMU, uitest 6.0.2.3, input devices unchanged; default
  diagnostic window origin 211,146 -> Entry (277,486): A `inputtext` and B `text` both
  exact `entry-text:x64probe` with layout TextInput `x64probe`; hilog first key keyCode=2040
  (x), no leading 3. Raw `focus-keyboard.png`/annotated image viewed: soft keyboard key 3
  bbox ~x=263..383, y=488..519; regression coordinate (277,509) inside key 3; diagnostic
  (277,486) above keys.
- Root cause confirmed: regression window 23 px lower caused `uitest inputText <x> <y>`
  coordinate click to hit soft keyboard key 3 (test-input pollution), not MAUI product
  logic/ISO/IME/QEMU input-device regression. Residual: exact 23 px window-shift trigger not
  reproduced in diagnostic; original KVM V3 strict FAIL kept. Need safe input path
  (`uiInput text x64probe` after focus) full V0–V7 rerun on quiet native KVM/bare-metal;
  gate 1 remains OPEN (performance/bare-metal too). Docs `ohos-workload` @ `8f190e6`.

### 2.15 2027-01-02 KVM safe-input full V0–V7 rerun

- Received `x64-kvm-safe-input-1.0.25-20270102.zip` (sha256 `d2b01539...`, 2,644,239 B;
  internal SHA256SUMS 70 entries pass), archived with `VERIFICATION.md` under
  `.../evidence/x64-kvm-safe-input-20270102/`; result tar sha `26c86295...`, log sha
  `4190cccc...`; overlay run script sha `54d36cf5...` matches handoff; old HAPs/kit sums
  unchanged.
- Same WSL2 nested + Docker QEMU KVM, official 6.1.2.00 ISO `cffc8420...`, origin
  211,146/Entry 277,486: **V0–V7 all PASS**; V3 exact `entry-text:x64probe` via
  `uiInput text x64probe`, layout TextInput `x64probe`, uitest No Error; V6 602 s soak/PID
  4189 alive/draws 16671/hilog 6159 fatal 0/capture 1280x800; V7 offline+HTTPS PASS.
- Timing 749 s vs VMware 766 s (-17 s/-2.2%, within <=5%) but WSL2 nested+Docker, host
  Lean `arm64-run` ~83% single core before run, after-run load 26.77, single run, no
  during-run sample, no bare-metal. Gate 1: KVM functional/long-soak PASS; final
  performance/timing + bare-metal still OPEN. Original KVM V3 strict FAIL record retained.
  Docs `ohos-workload` @ `cf1775c`; runtime release-gates/schedule §5n/ledger.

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
