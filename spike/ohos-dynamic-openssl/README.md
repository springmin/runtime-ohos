# Dynamic app-local OpenSSL spike

This branch is deliberately separate from `feature/openharmony`; it prototypes
the opt-in packaging model where a HAP ships its own signed
`libssl.so.3`/`libcrypto.so.3` and the standard distro-agnostic shim dlopens
them.

## Scope

- Console probe: parallel `hashpar` / `x509par`, RSA, and HTTPS/TLS.
- Dynamic shim + app-local OpenSSL library directory.
- Does **not** replace the static 3.6.5 GA shim.
- HAP/NativeAOT packaging and shell launcher are follow-ups.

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
