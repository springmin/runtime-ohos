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

## Method

1. Build and sign each HAP (scripts below).
2. `bm clean -n <bundle> -d/-c`, `aa force-stop`, then install.
3. `hilog -r`, start, and measure the host wall-clock time until
   `dynamic-hap-probe managed start` appears in `hilog -x` (200 ms poll
   granularity; report the median of three cold starts).
4. Wait for `rsa=PASS` and `tls=PASS` in the same run; a row only counts if both
   pass.
5. HAP size is the signed file size; `libs` is the uncompressed sum of
   `libs/**` entries in the HAP zip.

## Results

| Label | HAP bytes | libs uncompressed | managed start (ms, median) | RSA | TLS |
|---|---:|---:|---:|---|---|
| `static-jit` | TBD | TBD | TBD | TBD | TBD |
| `dynamic-jit` | TBD | TBD | TBD | TBD | TBD |
| `dynamic-aot` | TBD | TBD | TBD | TBD | TBD |
| `static-aot` | TBD | TBD | TBD | TBD | TBD |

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

TBD after the measurements. The decision rule is:

- keep the static 3.6.5 shim as the GA default unless the dynamic HAP is no
  larger **and** no slower;
- treat dynamic app-local as an opt-in servicing/portability mode (the app can
  update or pin OpenSSL independently of the SDK);
- do not submit the spike upstream.
