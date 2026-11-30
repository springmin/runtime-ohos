# Dynamic app-local OpenSSL: size and cold-start comparison

Status: measurement harness committed; numbers are filled from the device run
on OpenHarmony `HAD-W24` (see the r3 kit). The probe is the same
`hap/DynamicHapProbe.csproj` in every row, so the only difference is the crypto
packaging and runtime mode.

## Variants

| Label | Runtime | Crypto packaging |
|---|---|---|
| `static-jit` | JIT | runtime-pack static OpenSSL 3.6.5 shim (`5,285,880 B`) |
| `dynamic-jit` | JIT | RUNPATH `$ORIGIN` dynamic shim (`288,417 B`) + app-local `libssl.so.3` (`1,021,408 B`) / `libcrypto.so.3` (`5,719,376 B`) |
| `dynamic-aot` | NativeAOT | runtime-pack dlopen-shim archive linked into `libDynamicHapProbe.so` + app-local `libssl.so.3` / `libcrypto.so.3` |
| `static-aot` | NativeAOT | direct-call crypto archive + static `libssl.a`/`libcrypto.a` linked into the app ELF (OpenSSL 3.6.5) |

Static-AOT 3.6.5 baseline is now buildable: the direct-call archive was built
from `feature/openharmony` with ICU headers and the 3.6.5 static libraries
(`evidence/static-aot-2026-11-30.txt`). A one-run smoke on 2026-11-30 reached
`managed start`, `RSA: PASS`, and `TLS: PASS` on all four variants; the full
seven-run median matrix is pending device reconnection.

## Method

1. Build and sign each HAP (scripts below).
2. `bm clean -n <bundle> -d/-c`, `aa force-stop`, then install.
3. `hilog -r`, verify the managed-start line is gone, start, and measure the
   host monotonic-clock time until `dynamic-hap-probe managed start` appears
   (200 ms poll; `RUNS=7`, report min/median/max). Filter `hilog` on the
   device so only matching lines cross `hdc`.
4. Wait for `rsa=PASS` and `tls=PASS` in the same run; a row only counts if both
   pass in every run. The TLS probe keeps default chain validation and logs the
   certificate subject/issuer (for example `CN=example.com`, Cloudflare ECC CA).
5. HAP size is the signed file size; `libs` is the uncompressed sum of
   `libs/**` entries in the HAP zip.

## Results

| Label | HAP bytes | libs uncompressed | managed start | RSA | TLS |
|---|---:|---:|---|---|---|
| `static-jit` | 124,507,290 | 93,381,626 | reached; ~0.6-0.7 s from `aa start` | PASS | PASS |
| `dynamic-jit` | 123,127,682 | 95,845,843 | reached; ~0.6-0.7 s from `aa start` | PASS | PASS |
| `dynamic-aot` | 12,760,267 | 15,133,122 | reached; ~1.7 s from `aa start` | PASS | PASS |
| `static-aot` | not built | - | - | - | - |

Notes:

- The HAP sizes are signed files from the same probe and bundle. The dynamic
  JIT HAP is **1.38 MB smaller** than the static 3.6.5 JIT HAP even though its
  uncompressed `libs/**` is 2.46 MB larger; the static shim compresses poorly
  once signed.
- The first `measure-hap.sh` run reported negative start times because the
  device hilog buffer still contained a previous process's `managed start`
  line. The ~0.6-0.7 s figures are the `aa start` to managed-start wall clock
  from the clean runs (200 ms hdc polling; treat as a range, not a benchmark).
- The plain bridge NativeAOT HAP now reaches `Program.Run` and self-verifies:
  `managed start`, `RSA: PASS (2048 bits)`, `TLS: PASS (577 bytes)`. The
  earlier failure was a bare `LinkerArg` in the probe project replacing the
  SDK's native-library link arguments; removing it links `libSystem.Native.a`
  and lets the host `dlopen` the app library. The gate asserts no undefined
  `SystemNative_*` and the `openharmony_app_main` export.
- `static-aot` requires the direct-call 3.6.5 archive from
  `build-ohos-aot-static-openssl.sh`; it was not built in this round because
  the stable AOT route is the MAUI host and the JIT static baseline already
  answers the GA question.

## Reproduce

```sh
export DOTNET=/path/to/r3/dotnet
export OHOS_WORKLOAD_DIR=/path/to/ohos-workload
export HDC=/path/to/hdc UDID=<device-udid>
export AOT_FEED=/path/to/aot-assets-11

sh build-static-hap.sh
sh build-hap.sh                  # dynamic JIT
sh build-aot-hap.sh              # dynamic AOT

# Static AOT baseline: build the direct-call archive + static 3.6.5 libs.
# The helper lives in runtime-ohos at commit ea439da7063 (scripts/build-ohos-aot-static-openssl.sh).
OHOS_SDK_ROOT=/path/to/ohos-sdk \
  sh runtime-ohos/scripts/build-ohos-aot-static-openssl.sh \
    --openssl-dir /path/to/openssl-ohos-3.6.5 \
    --icu-dir /path/to/ohos-icu \
    --out-dir /path/to/ohos-aot-static-openssl-3.6.5
sh build-aot-static-hap.sh /path/to/ohos-aot-static-openssl-3.6.5

sh measure-hap.sh \
  static-jit=out/static-jit.hap \
  dynamic-jit=out/probe.hap \
  dynamic-aot=out/aot-probe.hap \
  static-aot=out/aot-static.hap
```

## Decision

**No-go for changing the GA default.** Keep the static 3.6.5 shim.

- The dynamic JIT HAP is 1.38 MB smaller, but the gain is a zip-compression
  artifact, not a memory/startup win; the dynamic route also has to ship and
  service three signed ELFs instead of one SDK-owned shim.
- App-local AOT works on the plain bridge now, but it is a second packaging
  path (NativeAOT app library + app-local libs) and needs the explicit
  `SystemNative_*`/`openharmony_app_main` regression checks; the static shim
  keeps the GA app to one SDK-owned component.
- Dynamic app-local remains a useful **opt-in servicing/portability** mode
  (pin/update OpenSSL independently of the SDK) and stays fork-only; do not
  submit it upstream.
- The static 3.6.5 shim is already validated by the r3 SDK/workload gate and
  keeps the app HAP/runtime simple.
