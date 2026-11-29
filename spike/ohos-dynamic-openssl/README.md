# Dynamic app-local OpenSSL spike

This branch is deliberately separate from `feature/openharmony`; it prototypes
the opt-in packaging model where a HAP ships its own signed
`libssl.so.3`/`libcrypto.so.3` and the standard distro-agnostic shim dlopens
them.

## Scope

- Console probe: parallel `hashpar` / `x509par`, RSA, and HTTPS/TLS.
- Dynamic shim + app-local OpenSSL library directory.
- Does **not** replace the static 3.6.5 GA shim.
- HAP JIT packaging, NativeAOT packaging, and the `$ORIGIN` launcher scheme are
  implemented in `build-hap.sh`, `build-aot-hap.sh`, and the JIT/Maui scripts.
- Size/startup comparison and the go/no-go record: `MEASUREMENTS.md`.

## Run

```sh
sh spike/ohos-dynamic-openssl/run.sh hashpar
sh spike/ohos-dynamic-openssl/run.sh x509par
sh spike/ohos-dynamic-openssl/run.sh https
```

Environment:

- `DOTNET_ROOT` — SDK root (default `~/.dotnet.11.0.100`).
- `DYNAMIC_SHIM` — dynamic shim (default
  `/data/storage/el2/base/tmp/opencode/dynamic-shim-signed.so`).
- `OPENSSL_LIB_DIR` — directory containing `libssl.so.3`/`libcrypto.so.3`
  (default `/data/storage/el2/base/tmp/opencode/libshim`).

The script backs up and restores the SDK runtime shim. Do not run it while a
gate is using the same SDK.

## HAP app-local packaging

`build-hap.sh` builds a HAP with the current SDK, replaces the runtime pack's
static crypto shim in `libs/arm64-v8a/` with the dynamic shim, adds the
app-local `libssl.so.3`/`libcrypto.so.3`, signs the result and installs it.

```sh
DOTNET=/path/to/dotnet \
OHOS_WORKLOAD_DIR=/path/to/ohos-workload \
DYNAMIC_SHIM=/path/to/dynamic-shim.so \
OPENSSL_LIB_DIR=/path/to/app-local-openssl \
HDC=/path/to/hdc UDID=<device-udid> \
sh spike/ohos-dynamic-openssl/build-hap.sh
```

The `hap/` project has its own `global.json` and empty `Directory.Build.*` so
the runtime repository's SDK pin and build props do not leak into the app.

Verified on device (2026-11-29):

- the HAP contains the dynamic shim and app-local OpenSSL in `libs/arm64-v8a/`;
- the signed HAP installs and the managed app starts (`OHOS_DOTNET` log);
- the probe writes `dotnet-status.txt` inside the app sandbox. `hdc shell`
  cannot read `/data/app` on this image, so the in-HAP RSA/TLS result is not
  captured yet; the console probe remains the functional evidence.

Next: surface the probe result in the canvas (or add a status reader) so the
HAP run is self-verifying.

## In-HAP visibility attempt (2026-11-29)

The HAP probe now also calls `OH_LOG_Print` from managed code via P/Invoke
(`libhilog_ndk.z.so`) in addition to `Console.WriteLine` and the sandbox status
file. The HAP builds with the source-built r3 SDK, installs and starts, but no
`dynamic-hap-probe` lines are visible in `hilog -x` on this image; the managed
probe's status file remains inside the app sandbox and `hdc shell` cannot read
`/data/app`. The next step is to draw the RSA/TLS result on the canvas (or add a
native host log channel) so the HAP run is self-verifying.

## Canvas + native hilog (2026-11-29)

Both self-verification paths are now in the HAP probe:

- **Canvas**: `Program.cs` draws the RSA/TLS status on the XComponent surface
  using the `Microsoft.OpenHarmony.Maui.Graphics` backend.
- **Native log**: the probe calls the non-variadic `OH_LOG_PrintMsg` hilog API
  through `libhilog_ndk.z.so` (the earlier variadic `OH_LOG_Print` P/Invoke
  produced no lines).

With the source-built r3 SDK the HAP builds, signs, installs and starts, but
the managed `Main` never runs: there is no `OHOS_DOTNET`/`dynamic-hap-probe`
hilog line and the screenshot shows a blank surface with a blue square. This is
a host-level managed-start blocker, not a logging/API issue. The console probe
remains the functional evidence for the dynamic shim + app-local OpenSSL.

Next: reproduce the HAP with the r2 SDK to isolate an r3 HAP-target regression,
or use the MAUI `OpenHarmonyMauiAppHost` pattern instead of the raw bridge app.

## MAUI-host self-verification (2026-11-29)

The plain bridge probe (`hap/`) does not start its managed `Main` with the
source-built r3 HAP target; the r2 SDK does start it and logs:

```
dynamic-hap-probe managed start
dynamic-hap-probe rsa=PASS keysize=2048
dynamic-hap-probe tls=PASS bytes=577
```

The MAUI-host probe (`maui-hap/`, `build-maui-hap.sh`) uses
`OpenHarmonyMauiAppHost`, the platform `ets/modules.abc` shell and
`module.json`. On the source-built r3 SDK it builds, installs, starts and
shows both evidence paths:

- Canvas: `Dynamic OpenSSL HAP`, `RSA: PASS (2048 bits)`,
  `TLS: PASS (577 bytes)`.
- Hilog: the same `managed start` / `rsa=PASS` / `tls=PASS` lines.

Local screenshot: `evidence/maui-probe2.jpeg`.

The `ets/modules.abc` + `module.json` shell is what makes the host attach the
MAUI content; the plain bridge probe lacks it. The r3 plain-HAP target/host
regression is tracked separately; the dynamic OpenSSL spike now has both a
device screenshot and hilog self-verification.

## r3 plain bridge fix (2026-11-29)

Root cause: the r3 source-built HAP target's generated default module/UI page
does not start the managed host. The r2 SDK's default did. Giving the plain
bridge HAP the platform shell fixes it:

- `hap/ets/modules.abc`
- `hap/module.json`
- `hap/resources/base/**`
- `-p:OpenHarmonyUIPage=pages/Index`

With that, the plain probe starts its managed `Main` on r3 and produces both
self-verification paths:

- hilog: `OHOS_DOTNET ...`, `dynamic-hap-probe context=True`, `rsa=PASS
  keysize=2048`, `frame drawn 2090x1324`, `tls=PASS bytes=577`;
- canvas: `Dynamic OpenSSL HAP`, `RSA: PASS (2048 bits)`,
  `TLS: PASS (577 bytes)` (local screenshot `evidence/plain-shell.jpeg`).

The MAUI-host probe remains available as a second working pattern.

## NativeAOT dynamic app-local (2026-11-29)

`build-aot-hap.sh` publishes the same probe with
`PublishAot=true/PublishAotUsingRuntimePack=true/NativeLib=Shared` and
`OpenHarmonyRuntimeMode=aot`. The NativeAOT app links the runtime pack's
dlopen-shim crypto archive into `libDynamicHapProbe.so`, so the HAP carries
only the app ELF plus the app-local `libssl.so.3`/`libcrypto.so.3`; it must not
contain the JIT `libSystem.Security.Cryptography.Native.OpenSsl.so`. The
script asserts that shape, the HAP's `runtime-mode=aot` marker, and that the
app library has no undefined `SystemNative_*` symbols and exports
`openharmony_app_main`. It signs, installs, and requires `rsa=PASS` and
`tls=PASS` from the new process. On device the plain bridge AOT HAP reaches
`Program.Run` and self-verifies (`managed start`, `RSA/TLS PASS`).

The earlier AOT failure was a probe-project bug: a bare `LinkerArg` item
replaced the SDK's native-library link arguments, so `libSystem.Native.a` was
not linked and the host could not `dlopen` the app library. Do not add bare
`LinkerArg` items to app projects; use `ExtraLinkerArg` or a post-link patch.
The gate now checks the AOT app library for undefined `SystemNative_*` and the
`openharmony_app_main` export.

The AOT app ELF gets `RUNPATH=$ORIGIN` from a `LinkerArg`, so the linked shim's
`dlopen("libssl.so.3")` resolves the app-local libraries from the app's own
directory. This is the AOT half of the launcher scheme; the JIT half is the
patched dynamic shim (`patchelf --set-rpath '$ORIGIN'`).

## Launcher / `$ORIGIN` scheme (2026-11-29)

No device-side launcher or `LD_LIBRARY_PATH` wrapper is required:

- JIT: `build-hap.sh` uses a dynamic shim with `RUNPATH=$ORIGIN`; when it
  dlopens `libssl.so.3`, the loader searches the HAP's `libs/arm64-v8a`
  directory next to the shim.
- NativeAOT: the app ELF and app-local libraries are staged in the same
  HAP `libs/arm64-v8a` directory; the dlopen shim resolves them from the
  app's native library directory. Do **not** add a bare `LinkerArg` for a
  custom runpath (it replaces the SDK's native-library link arguments); use
  `ExtraLinkerArg` if one is required.
- `measure-hap.sh` runs each variant without any environment override, which is
  the regression check that the scheme actually holds on device.

Local AOT screenshot: `evidence/aot-probe.jpeg` (plain bridge, RSA/TLS PASS).
