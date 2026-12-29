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

## Extended probes (boot17-boot19: ASP.NET Core, TLS/SslStream, createdump, MAUI/x64 UI)

The same QEMU TCG VM and disposable test images were used. Each probe HAP was clean-installed
after `bm uninstall` (`rc=0`), installed with the 300 s `bm install` timeout (`rc=0`),
confirmed with `bm dump`, and started with `aa start` (`start ability successfully.`, attempt 1).
All results below are from the guest data image after the run.

### ASP.NET Core (boot17)

Signed HAP `x64hap-web-release.hap` (116,529,450 B, sha256
`d37fae4dce6b3268c38160dd8dd98329d4e12f043fdfabeac100cbb5cfd54cd0`; `hap-sign-tool
verify-app` success): a minimal `Microsoft.NET.Sdk.Web` Kestrel app bound to
`IPAddress.Loopback` port 0, serving `GET /ping` -> `pong`, `GET /sha` ->
SHA-256 of `openharmony-x64`, and `POST /echo` -> body echo; the app calls itself over
loopback with `HttpClient` and writes a result file. Result:

`X64_HAP_ASPNET_RESULT ok url=http://127.0.0.1:37625 ping=pong echo=echo-ok
sha=b5b36be420f09d78b9f09e7d7ed85540cb99a58ed3a5ac04df8101bde218aa08 framework=.NET 12.0.0-dev`

Host status showed `run_app exited: 0` and the ArkUI surface frame drawn (`857x499`). This
validates the ASP.NET Core runtime pack plus a real Kestrel listener/HttpClient loopback
request in the x64 HAP; it is not the full `hello-web` suite (Razor/SignalR/cookie auth/
DataProtection/h2c/HTTPS/QUIC were not run on x64), and no inbound external network was used.

### Real TLS/SslStream handshake and trust (boot17 and boot19)

The combined diagnostic HAP (`x64hap-tlsdiag-release3.hap`, 99,684,880 B, sha256
`a81810cec26b9e12eaa167768c4ec1b7d047cc223fe21ddd57b6176ee086b1`; signed, `verify-app`
success; built with tzdata 2026.6, `OpenHarmonyTrustMode=both` and
`OpenHarmonyCaBundle=certs/custom-root.pem`) ran local loopback TLS servers/clients using
.NET `SslStream` with the generated X.509 fixtures, in addition to chain, TZDIR and
`createdump` probes. Result fields:

- `TRUSTPROBE env cert_file=/data/storage/el1/bundle/entry/libs/x86_64/trust-ca.pem
  cert_dir=/system/etc/security/certificates`
- `TRUSTPROBE chain custom ok=True status=[]`
- `TRUSTPROBE chain system ok=True status=[]`
- `TRUSTPROBE chain self ok=False status=[UntrustedRoot]`
- `TRUSTPROBE chain expired ok=False status=[NotTimeValid]`
- `TRUSTPROBE tls custom ok=True detail=Tls13`
- `TRUSTPROBE tls system ok=True detail=Tls13`
- `TRUSTPROBE tls self ok=False detail=AuthenticationException:...`
- `TRUSTPROBE tls expired ok=False detail=AuthenticationException:...`
- `TRUSTPROBE tls wrong_host ok=False detail=AuthenticationException:...`
- `TZPROBE tzdir=/data/storage/el2/base/haps/entry/files/tzdata tzid=Europe/Berlin
  tzoffset=jan=01:00:00,jul=02:00:00 zones=419`

Host status showed `trust: mode=both ca=.../trust-ca.pem ... app=1 system=1`,
`TZDIR=.../files/tzdata`, `runtime-mode=jit`, `globalization: invariant=0 icu=1 data=app`,
and `run_app exited: 0`. An earlier build (boot17, `x64hap-tlsdiag-release.hap`, 99,668,830 B,
sha256 `b4304901e31ddb5a50e17201b69ba51a3ab8b322f57c4e22d8069e8a078ace56`) produced the same
TLS/trust/TZ results; a default-trust rebuild (boot18, `x64hap-tlsdiag-release2.hap`,
99,351,651 B, sha256 `917a8da569a0f0ffaa0e08d9a447b90cdf4edd0970d28605a577eb38a2f5bc18`)
also passed the system-certificate `tls system ok=True detail=Tls13` handshake. All TLS
sockets were local loopback fixtures; no public network or external host was contacted.

### Diagnostics / `createdump` (boot19)

The signed HAP stages the diagnostic ELF as `libs/x86_64/createdump.so` (mode 0755,
`RUNPATH=$ORIGIN`, `libmscordaccore.so`/`libmscordbi.so` next to it), as expected by the
enforcing-image device-compat rewrite. An initial probe build looked for `createdump` only in
`AppContext.BaseDirectory` and reported `createdump missing` (boot17); the corrected probe
searches `Assembly.Location` as well and launches `createdump -d -n -f <temp>x64hap-tlsdiag.dmp`.
The tool now starts and dumps its diagnostics, but cannot create a dump in the KaihongOS app
sandbox:

- `PROCDIAG pid=3809 ppid=418 self_mem=exists=True open=False
  UnauthorizedAccessException hr=0x80070005 ... parent_mem=exists=False`
- `PROCDIAG proc_mount=proc /proc proc rw,relatime,gid=3009,hidepid=invisible 0 0`
- `PROCDIAG status=... Pid: 3809 | PPid: 418 | Uid: 20020058 ... | CapEff: 0 ...`
- a child `/system/bin/sh` also saw `/proc/3809/mem` and `/proc/3809/status` as
  `No such file or directory` while `/proc/self/mem` existed for the child;
- `CREATEDUMP exit=255 exists=False size=0 ... stdout=[... Target process is alive]
  stderr=[Invalid process id: open(/proc/3809/mem) FAILED No such file or directory (2)
  Failure took 4ms]`

This is a platform procfs visibility restriction (`hidepid=invisible`, `gid=3009`) rather than
a missing tool or launch failure: the app/child process cannot see the parent's `/proc/<pid>/`
directory and `/proc/self/mem` is denied, so `createdump`'s required `open("/proc/<target>/mem")`
fails before memory/thread capture. No dump artifact was produced. Automatic crash dump or
dump reading/analysis was not validated; this needs a platform/privileged-context check or a
device image whose procfs exposes the app process to its child. Recorded as a scoped
limitation, not a pass.

### MAUI/x64 graphics/UI (boot18 and boot19)

A signed x64 MAUI probe HAP `x64hap-maui-release2.hap` (107,685,978 B, sha256
`09231a2161cf40eb76be382698fca94ac78592908c9542c780872e64798059dc`; `verify-app` success)
was built with the `net12.0-openharmony23.0` x64 SDK flow from a minimal project referencing
the net12 `net12.0-openharmony23.0` MAUI slice assemblies prebuilt in the proposal checkout
(`Microsoft.Maui`, `Microsoft.Maui.Controls`, `Microsoft.Maui.Graphics`,
`Microsoft.Maui.Essentials`, `Microsoft.Maui.Controls.Xaml`,
`Microsoft.AspNetCore.Components.WebView.Maui`) and `Microsoft.OpenHarmony.Hosting`/
`Microsoft.OpenHarmony.Maui.Graphics` from the x64 runtime pack. The app uses
`MauiApp.CreateBuilder().UseOpenHarmony().UseMauiApp<App>()` and
`OpenHarmonyMauiAppHost.Run`, with a `ContentPage` containing labels, a custom
`GraphicsView`/`IDrawable` (draws an orange-red rectangle and text), a `BoxView` and a
`Button`; `resources/rawfile/app.json` points at `x64hap-maui.dll`. This is feasibility using
prebuilt slice artifacts, not an official MAUI workload pack or a product change.

Both clean-install boots rendered and stayed alive. Result (boot18; boot19 repeated the same
events with `pid=4668`):

`X64_HAP_MAUI_RESULT state=drawn draws=2
events=surface:state=Created,frame:first,run:starting-host,window-built,window-created,app-started,window-activated,drawn:rect=420x140,settled,lifecycle:Background,lifecycle:Foreground
last_extra=Foreground framework=.NET 12.0.0-dev pid=4523`

Host status contained `[openharmony-host] window 'main' registered (xcomponent
'ohos_dotnet_surface' primary=1) windows=1`, `surface state=0 ... 857x499`,
`[maui] openharmony build 12.0.0-dev abi=x64 provider=1`,
`[maui] application handler attached`, `[maui] window created (Window), content=ContentPage`,
`[openharmony-host] canvas 857x499 ready`, `[openharmony-host] canvas presented (857x499)`,
`[x64-maui] drawn rect=420x140`, `[maui] accessibility provider status=1` and foreground/
background lifecycle notifications. Thus the managed MAUI host, Controls window creation,
custom `GraphicsView` drawing, canvas present, accessibility-provider attachment and
foreground/background lifecycle all executed on x64 under QEMU TCG. Non-fatal shell
capability gaps appeared in hilog (`[maui] bundle info read failed: ... getBundleInfoForSelfSync
of undefined`, `window decor window unavailable: Capability not supported`, `set window title
failed: ... setWindowTitle`), but they did not prevent the window/canvas/draw. A
`snapshot_display -f /data/local/tmp/x64test9-maui.jpeg` attempt reached display 0 (1280x800)
but failed writing the JPEG (`snapshot_rc=255`), so no screenshot/pixel-readback artifact was
captured; rendering evidence is the drawable callback and host canvas-present telemetry.

### x64 SDK shell context gap: fixed and verified (boot20)

Source inspection of the installed Sdk pack
(`packs/Microsoft.OpenHarmony.Sdk/1.0.9/templates/ets/pages/Index.ets`) showed
`resolvePayloadDir` probed only `arm64-v8a` and `arm64` under `libs`, not `x86_64`. On the
custom-CA/TZ probes (boot17 and boot19) the app observed
`BaseDirectory=/data/storage/el2/base/haps/entry/files/dotnet` while
`AssemblyLocation=/data/storage/el1/bundle/entry/libs/x86_64/x64hap-tlsdiag.dll`; on the
default probe (boot18) `BaseDirectory` was the bundle `libs/x86_64` directory. The gap was
fixed in `ohos-workload` active Sdk pack `1.0.9`:
`Index.ets` `resolvePayloadDir` now includes `x86_64` alongside `arm64-v8a`/`arm64`;
`modules.ui.abc` was rebuilt with the official hvigor toolchain (650,452 B, sha256
`c846762b6984ace947ac6bf2a99e852bbb783cfa0cee638d78a8176b3c2dcc96`) and
`abc-provenance.json` refreshed for the new `Index.ets` hash (headless `modules.abc`
unchanged). `selftest-12-workload.sh` now pins the active-pack abc digest, `Index.ets`
provenance and `x86_64` probe (50/50 pass).

Boot20 re-verified the fix on the same QEMU TCG VM with signed
`x64hap-tlsdiag-release4.hap` (99,684,875 B, sha256
`0dcfc17a73b043e0aee8bd77364162c2f0aa1d30ef29adc4106dc07367c14add`; embedded
`ets/modules.abc` sha256 `c846762b...dcc96`; clean uninstall/install/start
`rc=0`): TLS custom/system TLS 1.3, self/expired/wrong-host rejection and TZDIR results
were unchanged, and the result now shows
`BaseDirectory=/data/storage/el1/bundle/entry/libs/x86_64` plus
`AssemblyLocation=/data/storage/el1/bundle/entry/libs/x86_64/x64hap-tlsdiag.dll`. Host
status shows `[openharmony-host] set_app_context: unchanged snapshot, replay skipped`
instead of the boot19 fallback context refresh. The source fix was originally made in the
active dev Sdk pack 1.0.9; it was then carried into the 1.0.10 pack bump (see below).
Historical 1.0.7/1.0.8/1.0.9 packs and the published r8 bundle were not rewritten.

### Sdk 1.0.10 repack, release r9 and expanded application coverage (boot21-boot24)

- **Pack bump / release r9**: `ohos-workload` copied the fixed Sdk pack 1.0.9 ->
  `1.0.10`, bumped manifest/WorkloadDependencies to `1.0.23`, regenerated
  `OpenHarmony.BundledVersions.targets`, and published fork prerelease
  `ci-openharmony-workload-12-r9` with bundle
  `openharmony-workload-1.0.23.tar.gz` (93,586,518 B, sha256
  `3c29d3d0e7586805687e6d2e59c0ac00b54547261b2954ec431fc18e5a43052b`) and `SHA256SUMS`.
  The bundle also carries `Microsoft.AspNetCore.App.Internal.Assets.12.0.0-dev.nupkg`
  in `feed/` for offline Razor/Blazor static-web-assets restore on the minimal 12.0 SDK:
  `scripts/fetch-aspnetcore-internal-assets.sh` downloads pinned public dotnet12 build
  `12.0.0-alpha.1.26624.101` (source sha256
  `fe7e374747dff93824fcebced93e9b2f8d8cc3ddced2db2038b7a7bce1b9ccff`), rewrites only the
  package version to `12.0.0-dev`, drops the invalidated signature, and pins derived
  649,829 B sha256 `3603ccdf3870cef2cdec7162964ea4f6a5d737eeb8afd159d74a6dc02b2f9dfe`;
  `pack-workload-bundle.sh` fails closed for 12.0 x64 bands without it. Installing the
  bundle into the minimal 12.0 x64 test SDK cleanly replaced Sdk pack 1.0.9 with `1.0.10`
  (`dotnet workload list`: `openharmony 1.0.23/12.0.100`). Offline gates passed:
  `selftest-12-workload.sh` 52/52 at r9 publication (53/53 on the 1.0.24/1.0.11 dev repack),
  `selftest-x64-probes.sh` 91/91 at the gate (now 105/105 after libmsquic/QUIC/HTTPS-proxy coverage; wired into the
  `ohos-workload-selftest` workflow), `selftest-build-arkts-shell.sh` 220/0,
  `selftest-host-trust.sh` 9/9, `lint-packs.sh` 147 files/21 packs OK,
  `generate-bundled-versions.sh --check` OK and `check-no-absolute-paths.sh` OK. Release
  r9 keeps historical r8/1.0.22 untouched; workflow defaults in `ohos-workload` and
  `sdk-ohos` point at 1.0.23/r9.
- **MAUI/x64 regression + touch (boot21/boot23)**: signed `x64hap-maui-release3.hap`
  (107,685,323 B, sha256
  `61b9f8e021325f95b3f22c319e5a681f84caca2cae3318125c1302ba9e63a382`, built with the
  1.0.10 shell, embedded abc sha256 `c846...dcc96`) clean-installed/started and returned
  `state=drawn draws=2 ... drawn:rect=420x140,settled` plus host canvas `857x499 ready` and
  `canvas presented (857x499)`, `window created (Window), content=ContentPage`,
  `accessibility provider status=1` + per-window action listener registered, and
  `set_app_context: unchanged snapshot, replay skipped`. Five `uitest uiInput click`
  injections (all `No Error`) produced `tapped` from the root `TapGestureRecognizer`.
  Pixel readback remains unavailable: guest `snapshot_display -f ...jpeg` exits 255 with
  JPEG write failure, QEMU monitor `screendump` returns 640x480 "Guest has not initialized
  the display (yet)" (the ArkUI surface is not attached to the VGA console), and
  `uitest dumpLayout` timed out (rc=124).
- **Expanded ASP.NET Core local-loopback suite (boot24)**: signed
  `x64hap-webfull-release4.hap` (122,295,578 B, sha256
  `7eaba6bb11e51b725dd5a65aed9d62bb2a31576b95bb3e53816ae59f21b215df`, built with the
  1.0.10 shell and offline Internal.Assets package) was launched twice with
  `aa force-stop` between runs and no reinstall. Both runs returned
  `X64_HAP_WEB_FULL_RESULT ok passed=18 failed=0` with host `run_app exited: 0`:
  `health`, `root`, `mvc-api`, `sha1`, `razor-view`, `razor-page`,
  `static-web-assets=ok(len=250527)` (`_framework/blazor.web.js` from the package via
  `MapStaticAssets`), `blazor-render`, `blazor-negotiate`, `signalr-negotiate` JSON hub
  invoke over WebSocket, `websocket-ws`, `cookie-auth`, `dataprotection`,
  `dp-persist=ok(new)` on run 1 then `dp-persist=ok(reused)` on run 2 (key ring
  `files/dp-keys/key-*.xml` and `files/dp-token.txt` persisted), `h2c=ok(http/2)`,
  `https-h1=ok(tls)`, `https-h2=ok(tls-http/2)`, `diagnostics=ok(quic=false)`. All traffic
  was local loopback, no public network; QUIC/HTTP3 is absent without x64 libmsquic.
  Two HAP-sandbox requirements were fixed in the probe: `WebApplication.CreateBuilder` must
  set `ContentRootPath=AppContext.BaseDirectory` and `WebRootPath=wwwroot` or
  `MapStaticAssets` returns 404 (host cwd is not the payload dir), and DataProtection uses
  explicit `HOME/files/dp-keys` because `SpecialFolder.LocalApplicationData` is empty.
  Earlier boot21/22 release2 probe (15/15) had used `RequiresAspNetWebAssets=false`
  before the Internal.Assets package was staged; boot24 supersedes that with default
  static assets and persistence enabled.
- **Durable probe suite and CI build gate**: the three probes live in
  `ohos-workload/test/x64-probes/` (`web-full`, `tls-diag`, `maui-graphics`, offline cert/CRL
  fixtures and `build-probes.sh`). `build-probes.sh` verified all three x64 HAP builds
  against local feed + installed workload 1.0.10, asserted `ets/modules.abc` equals the
  active pack shell `c846762b...dcc96` and `libs/x86_64/.dotnet-payload.json` is present.
  `selftest-x64-probes.sh` was 91 checks at this gate and is now 105 checks (wired into
  `ohos-workload-selftest`). The
  `ohos-dockerharmony-matrix.yml` workflow gained an `x64-probe-build` job: it downloads
  the pinned workload bundle and Linux x64 .NET 12 SDK
  (`12.0.100-alpha.1.26615.101`, sha256 `776828e6...3a5731`), installs workload 1.0.23,
  downloads the pinned OpenHarmony 7.0 public SDK (`26.0.0.38`, tar sha256
  `6bf6ae1e...317a4c42`), shims `ohos_packing_tool`/`hap-sign-tool` onto the public SDK's
  `app_packing_tool.jar`/`hap-sign-tool.jar` with JDK 17, builds `web-full` and `tls-diag`
  with `build-probes.sh`, and uploads `ohos-x64-probe-haps`. Runs `51901483510` (artifact
  id `17893952543`), `51903861961` (artifact id `17895485116`, 100,573,966 B) and the final
  probe-source run `51913767488` (artifact id `17899081147`, 100,573,795 B, digest
  `6ae272b4...7dc788`) succeeded;
  a physical/KVM runtime job remains future work.

### Offline proxy/CRL, MAUI input/a11y/pixels and subwindow attempt (boot25-boot29)

Additional signed x64 HAPs clean-installed/launched on the same QEMU TCG VM:
- **ASP.NET Core offline HTTP proxy** (`x64hap-webfull-release5.hap`, 122,306,553 B,
  sha256 `bc4dfa76bb962a288c83f3d1836365ae63277e8a89e31824ce2560d2d42fc689`, boot25):
  `X64_HAP_WEB_FULL_RESULT ok passed=19 failed=0` with all boot24 checks plus
  `http-proxy=ok(hits=1)` (explicit `SocketsHttpHandler` + `WebProxy`, absolute-form request
  through a one-shot local proxy to Kestrel), `static-web-assets=ok(len=250527)`,
  `dp-persist=ok(new)`, `h2c=ok(http/2)`, `https-h1=ok(tls)`, `https-h2=ok(tls-http/2)`,
  `diagnostics=ok(quic=false)`; loopback-only.
- **Offline CRL revocation** (`x64hap-tlsdiag-release6.hap`, 99,716,137 B, sha256
  `34ad5071e214501ebe2da958f982a01cbe5c664e315cc283e91a3a7ac27b5b8f`, boot26):
  `REVOCATION ok=True chain_good=True status_good=[] tls_good=True:Tls13
  chain_revoked=False status_revoked=[Revoked] tls_revoked=False:AuthenticationException...
  crl_requests=good=1,revoked=1`. A loopback HTTP CRL server on 127.0.0.1:58080 serves
  `/revocation-good.crl` and `/revocation-revoked.crl` with distinct CDP URLs per leaf;
  `X509ChainPolicy` with `CustomRootTrust` + `X509RevocationMode.Online` is used for chain
  build and `SslStream`. Boot25's first build reused one CDP URL and showed CRL reuse
  (`crl_requests=good=1`, revoked chain still True), fixing the fixture to distinct URLs
  made the revoked chain `[Revoked]` and TLS fail as required. Existing TLS/trust/TZDIR/
  createdump results unchanged.
- **MAUI/x64 input, accessibility, app-side pixels and subwindow attempt**
  (`x64hap-maui-release6/7.hap`, 107,711,726/107,711,727 B, sha256
  `41a9c59a...d70e86` / `938445a9...54e9d`, boots26-29):
  - accessibility shadow nodes: `nodes=9;roles=button=1+group=5+text=2+textInput=1;button=82,390;entry=66,340;display=1280x800@1.00;announce=True`;
    host status `accessibility provider status=1` and `per-window action listener registered`;
  - app-side drawing pixel readback (`PixelProbe` 32x16 RGBA_8888 bitmap via
    `OH_Drawing_BitmapGetPixels`): `pixels:ok(fill=FF6B35FF,bg=FFFFFFFF)`;
  - calibrated `uitest` input: root tap `tapped` (`touch-down:400/250,tapped,touch-up:400/250`),
    left swipe `swiped:Left` (`touch-down:650/450,swiped:Left,touch-up:150/450`), Button
    click `button-clicked` + `tapped` (`touch-down:82/390,button-clicked,tapped,touch-up:82/390`),
    Entry click + `uiInput inputText` -> `entry-text:x64probe`; `uiInput text` appends
    character-by-character (`x64typedx64probe` when complete on boot26; `tyx64probe` before
    the 30 s TCG timeout on boot29). Coordinates were calibrated from
    `OpenHarmonyBridge.Touch`; the window appeared at `[211,132,857,536]` (content offset
    `211,169`) on boot26 and `[259,180,857,536]` (content offset `259,217`) on boot29 after
    desktop settle. Boots27/28 showed launching before desktop/bootstrap settles leaves
    `bootstrap0` focused over the app (`Focus window: 9`) and input has no effect; boot29
    waited for `Focus window == com0 WinId` (`Focus window: 21` / WinId 21) before input;
  - `Application.Current.OpenWindow` requested shell subwindow `sub-1`, but the boot25-29
    shell failed (later attributed to `Index.ets` `createSubWindow`; `SubWindow.ets` was an
    earlier attribution): `[maui] subwindow create failed: code=undefined message=Cannot
    read property getWindowProperties of undefined`, emitting
    `subwindow:Failed:surface=:id=0:bounds=0x0:code=-1`; primary window stayed responsive.
  - capture paths still unavailable: `uitest dumpLayout -p ... -b ...` fails (broadcast
    reply timeout; hilog accessibility UI-test ability permission check failure),
    `uitest screenCap -p ...` fails (`Failed to get display pixelMap`), `snapshot_display -f
    ...` exits 255 (`write ... as jpeg failed`) even with developer mode true, and QEMU
    monitor `screendump` shows the uninitialized VGA console. App-side pixel readback is the
    working pixel assertion; presented-surface screenshot was open at boot25-29 and
    recovered in boot30 with the test-service permissions below.
  - non-fatal shell chrome warnings: `getBundleInfoForSelfSync of undefined`, `window decor
    window unavailable: Capability not supported`, `set window title failed: ...
    setWindowTitle` capability; managed fallbacks preserve window/draw/input.

### HTTPS proxy, capture, subwindow limit, libmsquic/HTTP/3 and createdump boundary (boot30-boot34)

Same QEMU TCG VM and test-image-only timing accommodations:
- **Offline HTTPS CONNECT proxy** (`x64hap-webfull-release6.hap`, 122,324,143 B, sha256
  `b7a17cb80f789b82efcf02982618b2d8845920ce50ce745594fbe59c5232a79c`, boot30):
  `X64_HAP_WEB_FULL_RESULT ok passed=21 failed=0` with all release5 checks plus
  `https-proxy=ok(connect=1)` (local loopback `CONNECT 127.0.0.1:5443` tunnel to Kestrel
  HTTPS, probe accepts self-signed cert), `https-h3=ok(skipped:quic-unsupported)` and
  `diagnostics=ok(quic=false)` (this HAP omitted libmsquic). Loopback only.
- **x64 libmsquic and HTTP/3**: x86_64 `libmsquic.so` built from MsQuic v2.6.4 + static
  OpenSSL 3.5.10 (6,715,968 B, sha256
  `ff9d6417768f63650fcfff2cc5bb9009041661981ee5fdbc650365fa90f3b885`, `NEEDED=libc.so`,
  cached at `/storage/Users/currentUser/ohos-x64-assets/msquic/lib/libmsquic.so`).
  Boot31 `x64hap-webfull-release7.hap` (129,098,572 B, sha256
  `97d5d19364f8ca45602ca5fab358ca84176663466c116325fae91897426e1570`) reported
  `diagnostics=ok(quic=true)` but `https-h3=fail(... unable to establish HTTP/3 connection)`.
  Boot32 `x64hap-webfull-release8.hap` (129,110,435 B, sha256
  `b752f5852e8861ddd9bb46bfecfe93f07f1ad877d558dbef6681d44353191b67`, probe enabled
  `System.Net.SocketsHttpHandler.Http3Support=true` and added direct `quic-loopback`)
  returned `diagnostics=ok(quic=true)` with
  `quic-loopback=fail(AuthenticationException:Authentication failed because the remote party
  sent a TLS alert: 'UserCanceled'.)` and `https-h3=fail(... unable to establish HTTP/3
  connection)`; the probe server options omitted the mandatory
  `DefaultCloseErrorCode`/`DefaultStreamErrorCode` (default -1 fails validation), fixed in
  release9. Boot33 `x64hap-webfull-release9.hap` (129,116,095 B, sha256
  `969eb0e726c04127a49f8448edf1be06f063176a582a3e2639996494e92b418a`) returned
  `passed=21 failed=1` with `quic-loopback=ok(ok(loopback))` and
  `diagnostics=ok(ok(quic=true,allowHttp3=true,isLinux=true,isOpenHarmony=true))`; only
  Kestrel `https-h3` failed (`HttpRequestException:Requesting HTTP version 3.0 with version
  policy RequestVersionExact while unable to establish HTTP/3 connection.`, no inner
  exception; console log 17,971 B). The `isLinux=true` diagnostic disproved the earlier
  predicate hypothesis: `TargetsLinux` includes `openharmony`, so
  `OperatingSystem.IsLinux()` is true, `GlobalHttpSettings.AllowHttp3` already defaults true
  and `msquic.cs` already selects Linux constants; no runtime predicate fix is needed or
  staged. Boot34 `x64hap-webfull-release10.hap` (129,120,701 B, sha256
  `a92a3b6c4453212fbfbb5c2e1c02444c8e232553bd92f1689d5be68f6ffc91bd`) removed the forced
  AppContext switch, added a direct `quic-kestrel` h3 handshake and System.Net.Http/Quic
  EventSource + Kestrel Debug/Trace logging: result `passed=22 failed=1` with
  `quic-loopback=ok(ok(loopback))`, `quic-kestrel=ok(ok(alpn=h3))`,
  `diagnostics=ok(ok(quic=true,allowHttp3=true,isLinux=true,isOpenHarmony=true))`, and only
  `https-h3` failed. The 163,988 B console log shows the Kestrel QUIC listener starting on
  `127.0.0.1:5443` and the direct h3 handshake connecting, but HttpClient makes no HTTP/3
  QUIC attempt before `ThrowGetVersionException`. IL inspection of the runtime-pack
  `System.Net.Http.dll` shows the HTTP/3 client path was trimmed at build time:
  `HttpConnectionPool.SendWithVersionDetectionAndRetryAsync` has no call to
  `TrySendUsingHttp3Async` (method absent) and treats `QuicConnection.IsSupported` as
  constant false (`ldc.i4.0`), clearing `_http3Enabled`, although `System.Net.Quic.dll`
  works (direct QUIC tests pass). The arm64 12.0.0-dev feasibility `System.Net.Http.dll`
  (sha256 `a64a9c72...85623b6`) has the same trimmed path, consistent with library-build
  ILLink resolving a PlatformNotSupported `System.Net.Quic` flavor
  (`IsSupported => false`). This is a runtime-pack build/trimming blocker requiring a
  runtime pack rebuild, not a KaihongOS limitation or probe-switch issue; no runtime source
  changes are staged.
- **Presented-surface capture on the test image**: after adding test-service-only permissions
  `ohos.permission.ACCESSIBILITY_EXTENSION_ABILITY` and
  `ohos.permission.CAPTURE_SCREEN` to the disposable root test service (not product
  changes), boot30 `uitest dumpLayout -p ... -b mauidemo.dotnet.springmin.com` saved 14,654 B
  JSON with 23 nodes (window `[211,132][1068,668]`, `DecorBar`, title `x64hap-maui`,
  `XComponent` `[211,169][1068,668]`, `A11Y` button, system buttons) and `uitest screenCap`
  saved a valid 1280x800 8-bit RGBA PNG (267,777 B, sha256
  `37a9f17bbdb5e22a53bdf64d9b263993beafa527770e5bd2e205ffa7c83c0ae8`; both `.png` and
  `.jpeg` outputs are PNG) whose decoded pixels match the MAUI palette and geometry:
  `#FF6B35` GraphicsView `[219,177]-[622,300]`, `#FF4500` BoxView
  `[227,403]-[526,482]`, `#4169E1` Button `[227,535]-[359,582]`. `snapshot_display` remains
  unusable: `.png` rejected (`suffix must be .jpeg`), `.jpeg` fails with DMS
  `GetScreenSnapshot: Failed to get pixelmap from RS, return nullptr!`.
- **Subwindow platform limit** (`x64hap-maui-release8.hap`, 107,717,900 B, sha256
  `061198feeaf21ea9feb7a192e1c3021880f955f7b64083b0cf91316c55566d8a`, boot30, embedded
  shell guard abc sha256
  `32e4084104f982626a07683543b5d88fe8ebfa15df20d19d5a298110b7980979`): a11y/pixels
  unchanged; `OpenWindow` now yields `window.findWindow(ohos_dotnet_subwindow__sub-1.g1)
  failed: ... The window is not created or destroyed.` (1300002) and
  `subwindow:Failed:...code=801`. KaihongOS 6.1 x86 `createSubWindowWithOptions` resolves
  `undefined` and creates no child, so x64 multi-window is recorded unsupported on this
  image (the guard is staged in unpublished Sdk pack 1.0.11 / manifest 1.0.24 so future
  runtimes fail honestly; published r9 1.0.23/1.0.10 is untouched).
- **createdump boundary** (`x64hap-tlsdiag-release8.hap`, 99,408,916 B, sha256
  `7b722dbf1e013bb0dd2fb5cdaba0f4ba903bef2d1b2747c6742dfbeb1b598a72`, boot31/boot32; built
  without tzdata so `TZPROBE tzdir=<unset> zones=1`): TLS/trust/revocation unchanged;
  `PROCDIAG proc_mount=proc /proc proc rw,relatime,gid=3009,hidepid=invisible`,
  `dumpable_before=0`, child shell `/proc/<pid>/mem` and status ENOENT, and
  `CREATEDUMP exit=255 ... open(/proc/4762/mem) FAILED No such file or directory (2) ...
  Failure took 3ms`. After the attempt: `PROCBLOCK ... gid=20020058 dumpable_before=0
  prctl_set_rc=0 ... dumpable_after=1 restore_rc=0 self_mem_after=exists=True open=True
  parent_mem_after=exists=False self_maps=ok(...) core_pattern=core ptrace_scope=<absent>`.
  Boot30 calling `PR_SET_DUMPABLE=1` before createdump made the app stop producing a result
  for the 900 s poll (createdump enters ptrace-attach/suspend). A privileged root test
  service in gid `readproc` can read the app's `/proc/<pid>/mem` and maps (4637 lines,
  boot31), but stock `createdump` has no target-PID option (`options->Pid=getppid()`;
  boot32 root invocation rejected `4796` as `Unrecognized argument`), so a privileged
  helper cannot target the app with this binary. Unprivileged app-sandbox auto-createdump
  remains unsupported/unsafe pending a platform procfs/dump policy decision.

### HTTP/3 client ILLink trim fix and boot35 validation (P0, 2026-12-26)

- **Root cause**: OpenHarmony has no `-openharmony` managed TFM; managed libraries compile in
  the `linux`/`unix` TFM group. Cross-targeting ILLink implementation-reference resolution in
  `eng/illink.targets` used `GetProjectWithBestTargetFrameworks` with a `net12.0` candidate
  (`net12.0-openharmony` via the portable RID graph), which mapped to the platform-agnostic
  `net12.0` `System.Net.Quic` flavor (`IsSupported => false`, PNSE). ILLink therefore folded
  `QuicConnection.IsSupported` to false and trimmed `HttpConnectionPool.TrySendUsingHttp3Async`
  out of runtime-pack `System.Net.Http.dll` (both x64 and arm64 12.0.0-dev feasibility packs).
  Runtime predicates were already correct (`isLinux=true`, `allowHttp3=true`).
- **Fix**: fork-local commit `d838dbe27cd` (`eng/illink.targets`) adds
  `_GetOpenHarmonyProjectWithBestTargetFrameworksForILLink` and selects it when
  `TargetsOpenHarmony=true`; it resolves ILLink implementation references with the `-linux`
  candidate (`net12.0-linux` -> `net12.0-unix`), leaving `PortableRuntimeIdentifierGraph.json`
  (`openharmony` `#import: ["any"]`) untouched.
- **Rebuild**: `ohos-x64-feasibility.yml` run `51952951541` (`build-x64` success) produced
  `ohos-x64-feasibility-packs` with
  `Microsoft.NETCore.App.Runtime.openharmony-x64.12.0.0-dev.nupkg` (18,186,814 B, sha256
  `b781c612a2449f35ce0d478c0ae3ef44e38ed0fa2c6b86e880030ff47eb0057a`); rebuilt
  `System.Net.Http.dll` (sha256
  `6bfdb4d6139a08c732481c4f7cc9e7db014a3aaba8796b2935c775200e62a6a0`) contains
  `TrySendUsingHttp3Async` (IL dump verified). The run's managed-probe job failed only
  because the workflow still downloaded r8 workload 1.0.22 whose Sdk pack lacks x86_64 ICU
  assets (`AssertionError: no x86_64 ICU 74 assets in Sdk pack`); the workflow pin was
  corrected to r9/1.0.23 in `3c40df260f8`, and rerun `51957945095` completed with all three
  jobs success (`build-x64` and `x64 DockerHarmony managed probe`).
- **Boot35** (same QEMU TCG test-image accommodations): clean-installed signed
  `x64hap-webfull.hap` (129,175,998 B, sha256
  `4e9da98757a923fd214fc38926570dd6e73af0fe935436c1c26fbf69de756283`; built with the fixed
  runtime pack and the 1.0.11 guard shell `ets/modules.abc` sha256
  `32e4084104f982626a07683543b5d88fe8ebfa15df20d19d5a298110b7980979`) with
  `bm install rc=0`, `aa start rc=0`, and returned
  `X64_HAP_WEB_FULL_RESULT ok passed=23 failed=0 ... https-h3=ok(ok(http/3));
  diagnostics=ok(ok(quic=true,allowHttp3=true,isLinux=true,isOpenHarmony=true))
  framework=.NET 12.0.0-dev` (result 705 B, sha256
  `34d415dda0f5f360971983f5f60f49128584b31823f6431b46c39ae51ea6337e`; console log
  189,771 B, sha256
  `07969f46311eb039f7299ad25e3381a5649045bef6620ed8b1a3563682766007`), status
  `run_app exited: 0`. The console log shows `InjectNewHttp3ConnectionAsync` and
  `HTTP/3 GET https://127.0.0.1:5443/health - 200` over loopback. Loopback only; no
  public-network HTTP/3/TLS claim.
- **Signed final JIT probe HAPs** rebuilt with the fixed runtime pack and 1.0.11 guard shell:
  `x64hap-console-jit.hap` 99,365,658 B sha256
  `83cb6359ab38c00bd8bf69e348daad9ec2cb0de31cfc1c91c0515bc1141de527`;
  `x64hap-tlsdiag.hap` 99,779,701 B sha256
  `7ee1503292ef2b249c1a6aad01e57e25ca1d15daacc6b4c762fad686902d9cd5`;
  `x64hap-webfull.hap` 129,175,998 B sha256
  `4e9da98757a923fd214fc38926570dd6e73af0fe935436c1c26fbf69de756283`;
  `x64hap-maui.hap` 107,773,197 B sha256
  `e9a6acb30e0bfa95c6782441bf9f59e647b450bba64711d467d6cbdcc2d93b60`. Each JIT HAP
  embeds `System.Net.Http.dll` sha256
  `6bfdb4d6139a08c732481c4f7cc9e7db014a3aaba8796b2935c775200e62a6a0` and shell abc sha256
  `32e4084104f982626a07683543b5d88fe8ebfa15df20d19d5a298110b7980979`; all
  `hap-sign-tool verify-app` succeeded. Existing validated `x64hap-console-aot.hap`
  (51,125,655 B, sha256
  `15ffcf4f1faa90318379e8d28bc67ef3fcaf1974ab864f02f9c88545e25ee7e5`) is reused for
  NativeAOT coverage only.
- **Physical/VMware test handoff (P2)**: `ohos-workload` committed the detailed Chinese
  manual `docs/openharmony-x64-kaihongos-vmware-physical-test-plan.md` and
  `test/x64-probes/kit/` scripts at `6b4cfbba122` (`feature/openharmony-12`; mirrored
  `970d5a5` on `feat/x64-icu-bundle`), and published prerelease
  `x64-kaihongos-test-kit-20261226` with `x64-kaihongos-test-kit.tar.gz` (216,242,983 B,
  sha256 `340282f5ad67a2998d9e1c1b939acfba013dea5742ad237af2da68833185966f`) and
  `.sha256`. Physical x86_64/VMware stock-image verification remains the release gate.

### Official stock KaihongOS 6.1.2.00 VMware validation (2026-12-28)

The published kit was run on an unmodified stock `KaihongOS 6.1.2.00` x86_64 VMware VM
(Windows 11 host, VMware Workstation Pro 17.6.4, UEFI, 8 vCPU/16 GB, 3D acceleration,
1280x800@1.00; no QEMU test-image timing patches, test root CA or test-service permissions).
Detailed artifacts and result hashes are recorded in the x64 assessment section 2.7.

- All HAP clean install/uninstall/start operations succeeded (`rc=0`).
- T2 JIT (`X64_HAP_RESULT ok ... cultures=860`, `BaseDirectory=.../libs/x86_64`, ICU 74.2,
  `run_app exited: 0`) and T3 NativeAOT (`X64_HAP_AOT_RESULT ok ... dynamicCode=False`,
  `aot=1`, `aot entry rc=0`, `run_app exited: 0`) passed.
- T5 WebFull passed twice: `passed=23 failed=0`, run1 `dp-persist=ok(new)`, run2
  `ok(reused)`, `https-h3=ok(http/3)`, QUIC loopback/Kestrel h3 and diagnostics ok,
  `run_app exited: 0`.
- T6/T7/T8 MAUI passed (`state=drawn`, `nodes=9`, `display=1280x800@1.00`,
  `pixels:ok`, tap/swipe/button/entry final `x64probe`, subwindow guard `code=801` with
  Suspended/Resumed and no crash).
- T9 capture: unlike the QEMU test image, the stock official VM succeeded for all three
  tools: `uitest dumpLayout` (23 nodes, 14,453 B JSON), `uitest screenCap` (1280x800 RGBA
  PNG, 103,342 B) and `snapshot_display` (1280x800 JPEG, 45,571 B). The QEMU
  `snapshot_display`/accessibility test-permission failures are therefore test-image
  limitations, not stock-image limitations.
- T4: custom chain/TLS (`Tls13`), negative self/expired/wrong_host, CRL good/revoked,
  TZDIR `zones=419` offsets and procfs diagnostics passed. `chain system`/`tls system`
  returned `PartialChain`/`AuthenticationException` **as expected on stock** because the
  probe-local `system-root.pem` is not installed in `/system/etc/security/certificates`;
  the QEMU test image had injected it. The manual was revised in `ohos-workload` `d0e68c5`
  / mirrored `34c9c9e` and the manual-only kit prerelease `x64-kaihongos-test-kit-20261228`
  (tarball sha256 `a580c5fe02aa97c8de0fe5670879646cb4dda62d8ebcb229464b1cd443025f28`,
  same HAP binaries) records stock vs injected expectations.
- `createdump` again failed with `open(/proc/25335/mem) ENOENT` under
  `hidepid=invisible`/`dumpable=0`, confirming the platform boundary is present on stock too.
- T10 stability: MAUI PID 25709 survived ~10m56s, `draws=32919`; hilog 6352 lines with no
  `THREAD_BLOCK`/`AppFreeze`/`LIFECYCLE_TIMEOUT`/fatal crash markers. Full archive sha256
  `6e966df9a26c0d41ebb044c4440706aacc99f8a68a9a3eb1ce9e7424a5b3b243`; clean archive
  `1cfa3437b97f76625e384e987efe4cb8b6d9ccf4e5d78f9e3a3e345cf0794865`.

### Public-network capability follow-up (boot36-boot38, 2026-12-28, separate track)

The separate public-network probe (`ohos-workload/test/public-net-probe/`; read-only allowlist
`api.github.com` TLS/HTTP2 + diagnostic revocation, `cloudflare-quic.com` TLS/HTTP3; no proxy,
no credentials, no trust-store change) was also exercised on the same disposable QEMU TCG test
image with an x64 HAP using the fixed x64 runtime pack (`System.Net.Http.dll` `6bfdb4d6...`),
x86_64 `libmsquic.so` (`ff9d6417...`) and the 1.0.11 guard shell (`32e40841...`), signed with
the release test profile (`mauidemo.dotnet.springmin.com`):

- boot36: `PUBLICNET_RESULT fail passed=4 failed=1`; first cold `tls-api-github` hit the 15 s
  timeout while the subsequent HTTP/2 request to the same host succeeded.
- boot37 (after widening timeouts to TLS 45 s / HTTP2 30 s / HTTP3 45 s / revocation 20 s):
  `fail passed=4 failed=1`; first cold `tls-api-github` direct `SslStream` got a transient
  ~39 s `IOException` EOF while `http2-api-github` again completed TLS + HTTP/2 200.
- boot38 (probe now retries transient TLS IO/timeout failures up to 3 attempts; arm64 device
  rerun 5/5): signed x64 HAP 106,165,996 B sha256
  `914c2dc598cc674f2226f9725e0c02ff9feff287b3b409d3b4dd3f760620c10b` returned
  `PUBLICNET_RESULT ok passed=5 failed=0` — both hosts `Tls13`, HTTP/2 200, HTTP/3 200,
  diagnostic `revocation-api-github ok=True status=[]`; result file sha256
  `e0eded2b2a6f0dbefa147160a4c0c78de1f2451b08198e91561e95b3418637d8`.

This is bounded local QEMU test-image evidence only; the stock VMware x64 public-network
follow-up remains open and the public track stays separate from the offline loopback baseline.
A later clean arm64 device rerun passed 9/9, and local QEMU TCG boot40 with the rebuilt 9-check
x64 HAP also passed `PUBLICNET_RESULT ok passed=9 failed=0` (result sha256
`5465875db784c032820dcc48ea96b1bd448e5730872ef4943fa57687e6ca159b`).
Full scope/hashes are in `2026-12-28-ohos-public-network-capability.md`.

### Local x64 MAUI workload pack full probe (2026-12-29)

The source-built local `maui-openharmony` workload pack (maui-ohos commit
`f61ccb1d5ef940cb177fd5bf138cea4645f08a09`, `maui_dirty=false`, 85 generated `.buildtasks`
files, 10 local nupkgs) was signed with the SDK OpenHarmony test release profile
(108,630,704 B sha256
`c3c287eed496c59975f7596c3dd280638512a773b9cd20ffdd4c6a6354bcd1ff`, `verify-app` success) and
run on the disposable QEMU TCG test image (boot44; not stock VMware):

```text
X64_HAP_MAUI_RESULT state=drawn draws=611 events=surface:state=Created,frame:first,run:starting-host,window-built,window-created,app-started,window-activated,drawn:rect=420x140,settled,a11y:nodes=9;roles=button=1+group=5+text=2+textInput=1;button=82,390;entry=66,340;display=1280x800@1.00;announce=True,pixels:ok(fill=FF6B35FF,bg=FFFFFFFF),touch-down:381/183,tapped,touch-up:381/183,touch-down:241/83,tapped,touch-up:241/83,touch-down:400/250,tapped,touch-up:400/250,touch-down:650/450,swiped:Left,touch-up:150/450,touch-down:82/390,button-clicked,tapped,touch-up:82/390,touch-down:66/340,tapped,touch-up:66/340,touch-down:66/340,tapped,touch-up:66/340,entry-text:x64probe,entry-text:x64probet,entry-text:x64probetype,entry-text:x64probetyped,subwindow-open:requested,subwindow-open:returned,subwindow:Failed:surface=:id=0:bounds=0x0:code=801 last_extra=Failed:surface=:id=0:bounds=0x0:code=801 framework=.NET 12.0.0-dev pid=4398
```

Status included application handler attach, primary window create, canvas `857x499`
ready/presented, accessibility provider status 1, per-window action listener, and
`OpenWindow requested subwindow surface 'sub-1' from the shell` followed by `subwindow
Failed ... code=801` without a crash. Result sha256
`f63ef7b4abee33a19d52871086bd2b536aeed6ba99e3ee500bde65b5b578b52e`, status sha256
`6a7d9f4d245bf33087b6d73fa915459289099564d1e55fa144ed42eeef00527c`, log sha256
`3ffa49cf7ccf7855103c89c306b61c025fbd453a5410e14cdc8cc22a14aac192`; local evidence is
under `ohos-workload/dist/maui-x64-workload-evidence-20261229/`. The earlier boot43 run with
the same HAP also completed `state=drawn`, a11y, pixels and input; boot42 rejected an unsigned
HAP (`code: 9568320 / no signature file`), so this test image requires signing. This aligns with
the existing `X64_MAUI_LIBS`/stock probe expectations and remains local feasibility only (no
templates, no official x64 MAUI workload pack, no publish/tag/CI pin; D1–D4 board pending).

## Remaining limits

- QEMU TCG plus an unmodified stock KaihongOS 6.1.2.00 x86_64 VMware VM have been validated;
  no KVM x86 host and no physical bare-metal x86_64 machine were used. Physical bare-metal
  and host timing/performance behavior remain unvalidated.
- Validated so far: signed JIT HAP and signed NativeAOT HAP install/launch; bundled ICU
  74.2 globalization; TZDIR bundle/timezone lookup/DST; local X.509 chain and real local
  `SslStream` TLS 1.3 handshakes (custom/system positive, self/expired/wrong-host
  negative) with trust mode `both`; expanded local-loopback ASP.NET Core
  (Kestrel/MVC/Razor Pages/Blazor/SignalR/WebSocket/cookie auth/DataProtection restart
  persistence/static web assets/h2c/HTTPS HTTP1+HTTP2/offline HTTP proxy/offline HTTPS
  CONNECT proxy), offline loopback CRL revocation for chain and `SslStream`, MAUI/x64 host
  window creation, custom `GraphicsView` draw, canvas present, lifecycle, accessibility
  provider status and shadow nodes, Button/Tap/Swipe/Entry input, app-side bitmap pixel
  readback, and presented-surface `uitest dumpLayout`/`screenCap` capture matching the MAUI
  palette/geometry (with test-image-only service permissions). Sdk pack 1.0.10 /
  manifest 1.0.23 and offline Internal.Assets feed flow are published as fork prerelease r9;
  verified dev repack 1.0.24 / Sdk 1.0.11 adds the subwindow guard (53/53, 105/105
  selftests). The x64 probe HAP build gate is green in CI (`x64-probe-build`). Still
  validated on both QEMU TCG and stock VMware. Still unvalidated or blocked: `createdump`
  dump output (app sandbox procfs `hidepid=invisible`, dumpable=0; stock `createdump` is
  pid-less and a privileged helper cannot target the app with it), automatic crash-dump
  path and dump analysis, stock-VMware x64 public-network validation (the separate public
  track passed arm64 device clean 9/9 and local QEMU x64 boot38 5/5 / boot40 9/9, and loopback
  `https-h3=ok(http/3)` passes on boot35 and the stock VMware VM; the runtime-pack HTTP/3 client
  trimming blocker was fixed in `d838dbe27cd`), shell subwindow/multi-window (KaihongOS 6.1.2.00
  stock x86 `createSubWindowWithOptions` resolves `undefined`, `findWindow` 1300002; recorded
  unsupported on this image, 1.0.11 guard reports 801), official x64 MAUI workload packs (the
  local experimental workload-built probe full pass is recorded above, but there are still no
  templates/official pack/tags), long-running/stress behavior, and physical bare-metal/KVM
  timing. `snapshot_display`,
  `uitest dumpLayout` and `uitest screenCap` all work on the stock official image; the QEMU
  capture limitations were test-image constraints.
- No x64 release/feed/GA decision, no release tags, no change to frozen `11.0.2`; arm64
  API 20/23/26 remains the primary release gate.
