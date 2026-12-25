# 2026-12-26 OpenHarmony x64 / KaihongOS 6.1 x86 QEMU TCG Stage 2 validation

This note records emulated Stage 2 validation of the signed x64 HAP on the official
KaihongOS 6.1.2.00 x86 system image. The host is an arm64 HarmonyOS system without
`/dev/kvm`, so QEMU system emulation used TCG, not KVM. This is bounded feasibility
evidence, not an x64 release/GA claim. Arm64 API 20/23/26 remains the primary release gate
and `11.0.2` remains frozen.

## Inputs

- Official KaihongOS desktop x86 6.1.2.00 ISO
  `kaihong-installer-V6.1.2.00.iso` (4,416,864,256 B, sha256
  `cffc8420e6a0357ccb252349dd99e5f7f9af7479405500f691b37da3734507d2`), extracted to
  `/storage/Users/currentUser/kaihongos-6.1-x86/` (`OpenHarmony-6.1.0.35`,
  `x86_64_system`, API 23).
- Kernel/ramdisk: extracted `bzImage` (28,512,768 B) and `ramdisk.img` (2,840,269 B) from the
  official image (`/tmp/opencode/kaihong-boot/kh_calamares/images/`).
- Release-profile-signed x64 HAP built from the plain console probe project
  (`net12.0-openharmony23.0`, `RuntimeIdentifier=openharmony-x64`,
  `OpenHarmonyAbi=x86_64`, `OpenHarmonyRuntimeMode=jit`):
  `/tmp/opencode/x64-release-sign/x64hap-vm2-release.hap`, 99,304,201 B, sha256
  `b4a3fe23eeccdf41ed012ae637044aa1529252ab4a5c38ceb047522233d40e0c`.
  It carries the x64 native host/BCL/runtime natives, OpenHarmony ICU 74.2 libraries,
  `icudt74l.dat` rawfile and runtime-mode `jit`; `hap-sign-tool verify-app` passed.

## QEMU TCG setup

- QEMU 11.1.4 `qemu-system-x86_64`, `-machine q35 -m 4G -smp 8 -cpu max`, TCG only
  (no KVM). Boot args:
  `console=ttyS0,115200 loglevel=7 ignore_loglevel init=/bin/init default_boot_device=vda
  hardware=x86_64 rw rootwait enforcing=0 kaihong.gpu=auto ohos.boot.sn=1234567890` plus
  `ohos.required_mount.system/vendor/sys_prod/chip_prod` using `PARTLABEL=...@<mount>@ext4@...`.
- Custom GPT raw disk (9,862,905,856 B) containing the official extracted `system`,
  `vendor`, `sys_prod`, `chip_prod` images and a resized 4 GiB `data` image, attached as
  `-drive file=...,format=raw,if=virtio`, serial console on stdio.
- Host sleep workaround: the host screen turns off after 5 minutes and freezes the
  background QEMU process. Wake the host and override its screen-off timeout during long
  runs: `hdc shell power-shell wakeup` and
  `hdc shell power-shell timeout -o 7200000`. With this override the full boot-to-script
  run completed in about 5 minutes wall time.
- The official partition images are not modified in place; validation uses disposable
  copies under `/tmp/opencode/kaihong-work/`.

## Test-harness accommodations (test images only)

These changes exist only to make the TCG-emulated VM reach and run the app; they are not
product changes and must not be carried into release images or treated as upstream fixes.

1. **4 GiB `/data`**: the stock data partition is too small for the ~99 MB HAP
   (`bm install` returns `9568288 insufficient disk memory`). The test data image is
   resized to 4 GiB and carries the HAP at
   `/data/local/x64hap-vm2-release.hap`.
2. **Root test service in the vendor image**: `/vendor/etc/init/zz-x64test.cfg` (image path
   `/etc/init/zz-x64test.cfg`) starts a `once` service from the boot job that runs
   `/vendor/etc/init/x64test.sh`. The service copies the `hdcd` permission list
   (27 `permission` entries and 23 `permission_acls`, including
   `ohos.permission.INSTALL_BUNDLE`, `DUMP`, `GET_BUNDLE_INFO_PRIVILEGED`,
   `START_ABILITIES_FROM_BACKGROUND`) and runs with uid 0, gids
   `root,shell,log,readproc,file_manager`, `secon u:r:su:s0`. The script waits for
   `bootevent.bms.main.bundles.ready=true`, checks `bm dump` / installs the HAP, runs
   `aa start -a EntryAbility -b mauidemo.dotnet.springmin.com`, polls for
   `x64hap-result.txt`, and syncs the data partition.
3. **TCG timing**: `system/etc/param/appfwk.para` sets
   `persist.sys.abilityms.timeout_unit_time_ratio = 9` for slow TCG starts.
4. **App-freeze watchdog suppression**: `system/lib64/platformsdk/libappkit_native.z.so`
   has a one-byte patch at `Watchdog::ReportEvent` entry (`vaddr 0x17cb26`: `0x41`
   `push r15` -> `0xc3` `ret`; in-place file offset `0x17bb26`, physical block 740828 of the
   disposable system image). Without this, TCG's slow first-run copy of the 31,981,568-byte
   ICU rawfile tripped `AppDfr THREAD_BLOCK_3S/6S` on the main thread and the app was killed
   partway through the copy (observed temp file 31,330,304 / 31,981,568 bytes at kill).
   The boot14 log below therefore has no `THREAD_BLOCK_*` kill; stock-image freeze timing
   on real hardware remains a separate validation item.
5. **Image-editing gotchas**: after `debugfs` writes, run `e2fsck -fyD` on the modified
   ext4 image or init fails to read the vendor init directory. `bm install` takes >60 s
   under TCG: use a timeout of at least 300 s and do not issue overlapping install attempts.
   Starting `aa` while a queued install/update is in progress hits the BMS disposed rule
   (`10106105 The target application is under control`); wait for install completion (or
   use an already-installed data image) before starting the ability. `aa` may print an
   error while still exiting 0, so scripts must parse its output. App-sandbox writes to
   `/data/local/tmp` may be denied; the probe writes its result under its private `temp`
   directory.
6. **System trust positive fixture**: for the trust chain probe only, the disposable system
   image added the test fixture `system-root.pem` as
   `/system/etc/security/certificates/b2284457.0` (sha256 `e4375146...4b51b`). This is a
   test-image-only fixture; no system store change is part of the product.

## Results (boot14, reused data image with the HAP already installed)

Boot14 QEMU serial log (`/tmp/opencode/kaihong-qemu-boot14.log`) and guest data image
(`/tmp/opencode/kaihong-data-after14.img`) show:

- Test service started at guest kernel time 132.2 s; BMS ready at 210.4 s
  (`wait_i=29`); `bm dump` confirmed `mauidemo.dotnet.springmin.com` installed with
  `installed=1 attempts=1` (the clean-install run on boot13 completed in BMS at
  06:23:49 guest time; its CLI timed out at 60 s and retried with an overlapping update,
  which is why boot14 reuses the installed data image).
- `aa start` reported `start ability successfully.` at guest 06:40:20,
  `aa_start_rc=0`, `started=1 aa_attempts=1`. App process PID 3396, uid 20020058 launched.
- Result file found at guest 06:41:26 (poll p=6) under the app private temp dir:
  `/data/app/el2/100/base/mauidemo.dotnet.springmin.com/haps/entry/temp/x64hap-result.txt`
  (runtime path `/data/storage/el2/base/haps/entry/temp/x64hap-result.txt`, 742 B).
- Result content:
  `X64_HAP_RESULT ok culture=zh-Hans-CN cultures=860 framework=.NET 12.0.0-dev os=Linux 6.6.101 #1 SMP PREEMPT_DYNAMIC Thu Dec 17 12:03:06 UTC 2026`
  (the locale came from the device configuration `zh-Hans-CN`; 860 cultures requires the
  bundled ICU 74.2 data).
- Guest syslog (`/log/hilog/syslog.002.20261226-063824.gz`):
  - `OHOS_DOTNET: ICU data ready in /data/storage/el2/base/haps/entry/files/icu (1 file(s) updated)` at 06:40:55.924;
    the copied `files/icu/icudt74l.dat` is 31,981,568 B.
  - `OHOS_DOTNET: payload-in-libs: running from /data/storage/el1/bundle/entry/libs/x86_64 (dotnet.zip not unpacked)`;
    `managed app x64hap-vm2.dll started (UI shell)` at 06:40:56.047.
  - `OHOS_MAUI`/`dotnet-status.txt`: `globalization: invariant=0 icu=1 data=app
    icu_data=/data/storage/el2/base/haps/entry/files/icu/ caller=start_app source=preload`;
    `trust: mode=both ca= dir=/system/etc/security/certificates app=0 system=1`;
    `runtime-mode=jit`; `OHOS_DOTNET probe: 1=OK 2=OK 3=OK 4=OK`; ArkUI surface
    `857x499`, `surface: frame drawn (mode=0 857x499)`; `run_app exited: 0`.
  - Ability transition completed with EntryAbility in foreground; no `THREAD_BLOCK_*` or
    `LIFECYCLE_TIMEOUT` kills for the app in this run.

## Extended probes (boot15/boot16, clean uninstall/install with 300 s timeout)

Two additional signed x64 HAPs were built, installed from a clean uninstalled state
(`uninstall_rc=0`, `bm install` timeout 300 s, `*_install_rc=0`, `bm dump` rc 0, `aa start`
`start ability successfully.` on attempt 1), and launched on the same QEMU TCG VM. Both
wrote private-temp result files and host status files:

- **NativeAOT JIT-compiler-free HAP** (`x64hap-aot-release.hap`, 51,125,655 B, sha256
  `15ffcf4f1faa90318379e8d28bc67ef3fcaf1974ab864f02f9c88545e25ee7e5`; the unsigned HAP
  was 50,896,538 B, sha256 `1a555348...3f1`; `libx64hap-aot.so` 7,724,224 B exporting
  `openharmony_app_main`, `runtime-mode.txt=aot`; `hap-sign-tool verify-app` success):
  - result: `X64_HAP_AOT_RESULT ok culture=zh-Hans-CN cultures=860 framework=.NET
    12.0.0-dev os=Linux 6.6.101 #1 SMP PREEMPT_DYNAMIC Thu Dec 17 12:03:06 UTC 2026
    dynamicCode=False`
  - status: `OHOS_HOST mode ... runtime-mode=aot`; `OHOS_DOTNET jitfort: skipped
    runtime-mode=aot`; `OHOS_DOTNET globalization: invariant=0 icu=1 data=app
    icu_data=/data/storage/el2/base/haps/entry/files/icu/ ...`; `OHOS_HOST start_app aot
    dlopen now=ok .../libx64hap-aot.so`; `aot=1`; `OHOS_HOST start_app aot entry invoking`;
    `OHOS_HOST start_app aot entry rc=0`; `run_app exited: 0`; ArkUI frame drawn
    `857x499`; copied `icudt74l.dat` 31,981,568 B.
  - local cross-build note (arm64 host): the SDK's cached arm64 host ILCompiler
    `runtime.openharmony-arm64.Microsoft.DotNet.ILCompiler/12.0.0-dev` (repo commit
    `36d2e38`) failed scanning the x64 NativeAOT runtime pack from commit `6e54b2e0` with
    `RuntimeImportMethodNode` null-name errors. Running the matching x64 package
    `runtime.openharmony-x64.Microsoft.DotNet.ILCompiler/12.0.0-dev` `tools/ilc` under
    `qemu-x86_64` (`-L /tmp/opencode/hkroot`), with the runtime pack's `libclrjit.so`
    staged as `libclrjit_unix_x64_x64.so`, `-p:IlcToolsPath=<wrapper>/`,
    `OHOS_NDK_HOME=<OpenHarmony SDK>`, `StripSymbols=false` produced the AOT library/HAP.
    A matching host ILCompiler package from the same build should remove this local
    workaround; no workload/product change was made.
- **TZDIR + CA trust probe HAP** (`x64hap-tz-release2.hap`, 99,639,289 B, sha256
  `9e1e5c26e0c72dbe704255511ec05324105e9ddc97428d46413b627e7abcb484`;
  `hap-sign-tool verify-app` success; built with
  `OpenHarmonyTzDataDir=<tzdata 2026.6 zoneinfo>`, `OpenHarmonyTrustMode=both`,
  `OpenHarmonyCaBundle=custom-root.pem`; `resources/rawfile/tzdata.zip` 310,278 B /
  646 files; staged `trust.json` and `trust-ca.pem`):
  - result:
    `X64_HAP_TZ_TRUST_RESULT ok culture=zh-Hans-CN cultures=860 framework=.NET 12.0.0-dev
    os=Linux 6.6.101 ...`;
    `TRUSTPROBE env cert_file=/data/storage/el1/bundle/entry/libs/x86_64/trust-ca.pem
    cert_dir=/system/etc/security/certificates`;
    `TRUSTPROBE chain custom ok=True status=[]`;
    `TRUSTPROBE chain system ok=True status=[]`;
    `TRUSTPROBE chain self ok=False status=[UntrustedRoot]`;
    `TRUSTPROBE chain expired ok=False status=[NotTimeValid]`;
    `TZPROBE tzdir=/data/storage/el2/base/haps/entry/files/tzdata
    tzid=Europe/Berlin tzoffset=jan=01:00:00,jul=02:00:00 zones=419`.
  - status: `TZDIR=/data/storage/el2/base/haps/entry/files/tzdata`; extracted `tzdata`
    directory + `tzdata.marker` (18 B) present; `trust: mode=both
    ca=/data/storage/el1/bundle/entry/libs/x86_64/trust-ca.pem
    dir=/system/etc/security/certificates app=1 system=1`; `runtime-mode=jit`;
    `globalization: invariant=0 icu=1 data=app`; `run_app exited: 0`.
  - The trust probe used local X.509 chain fixtures only (no network/TLS socket and no
    external communication); an expired `tzoffset` formatting bug in the first probe build
    was fixed in release2 (boot16 result shown above).

## Remaining limits

- Emulated QEMU TCG only; no KVM x86 host and no physical x86_64 machine. Repeated/stock
  behavior without the test-image timing patches (ability timeout ratio, app-freeze
  watchdog, test root CA injection) still needs a KVM VM or physical KaihongOS x86_64
  target.
- Validated so far: signed JIT HAP and signed NativeAOT HAP install/launch; bundled ICU
  74.2 globalization; TZDIR bundle/timezone lookup/DST; local X.509 chain custom/system
  positive + self/expired negative with trust mode `both`. Still unvalidated: ASP.NET Core
  app, real TLS/SslStream handshake/public network trust, MAUI/x64 graphics/ArkUI rendering,
  diagnostics/`createdump`, long-running/stress behavior, and stock-image timing.
- No x64 release/feed/GA decision, no release tags, no change to frozen `11.0.2`; arm64
  API 20/23/26 remains the primary release gate.
