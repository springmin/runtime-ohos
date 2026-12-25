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

## Remaining limits

- Emulated QEMU TCG only; no KVM x86 host and no physical x86_64 machine. Repeated/stock
  behavior without the test-image timing patches (ability timeout ratio, app-freeze
  watchdog) still needs a KVM VM or physical KaihongOS x86_64 target.
- Only the signed JIT HAP's install/launch and managed globalization/host/trust-status probe
  ran. x64 NativeAOT HAP, ASP.NET Core app, TLS/trust handshake, TZDIR data, MAUI/x64
  graphics/ArkUI rendering, diagnostics/`createdump`, and long-running behavior remain
  unvalidated.
- No x64 release/feed/GA decision, no release tags, no change to frozen `11.0.2`; arm64
  API 20/23/26 remains the primary release gate.
