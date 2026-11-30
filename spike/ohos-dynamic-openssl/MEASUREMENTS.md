# Dynamic app-local OpenSSL: size and cold-start comparison

Status: **frozen** (2026-11-30). Final seven-run matrix on OpenHarmony
`HAD-W24` (local `hdc` target `127.0.0.1`); all four variants pass RSA/TLS. The
probe is the same `hap/DynamicHapProbe.csproj` in every row, so the only
difference is the crypto packaging and runtime mode. The decision record is
`docs/plans/2026-11-30-ohos-dynamic-openssl-decision.md` (feature/openharmony).
Archive: `dynamic-openssl-spike-2026-11-30.tar.gz`, sha256
`6ee34b0166125808ae9e9d44a0886a4705347b90c0c58da64f65a1ab3c25aa52`.

## Variants

| Label | Runtime | Crypto packaging |
|---|---|---|
| `static-jit` | JIT | runtime-pack static OpenSSL 3.6.5 shim (`5,285,880 B`) |
| `dynamic-jit` | JIT | RUNPATH `$ORIGIN` dynamic shim (`288,417 B`) + app-local `libssl.so.3` (`1,021,408 B`) / `libcrypto.so.3` (`5,719,376 B`) |
| `dynamic-aot` | NativeAOT | runtime-pack dlopen-shim archive linked into `libDynamicHapProbe.so` + app-local `libssl.so.3` / `libcrypto.so.3` |
| `static-aot` | NativeAOT | direct-call crypto archive + static `libssl.a`/`libcrypto.a` linked into the app ELF (OpenSSL 3.6.5) |

The static-AOT 3.6.5 baseline was built from `feature/openharmony` with ICU
headers and the 3.6.5 static libraries
(`evidence/static-aot-2026-11-30.txt`). The earlier one-run smoke is
superseded by the seven-run matrix below.

## Method

1. Build and sign each HAP (scripts below).
2. Install, `bm clean -n <bundle> -d/-c`, `aa force-stop`, then `aa start`.
3. Measure the host monotonic time from `aa start` until the **new application
   PID** appears, then require the `dynamic-hap-probe managed start` line for
   that PID. Filtering by the new PID avoids stale hilog lines from the
   previous run (the hilog ring buffer cannot always be cleared from the hdc
   shell). Each run retries up to three times if the process or its RSA/TLS
   lines do not appear.
4. Wait for `rsa=PASS` and `tls=PASS` for the same PID; a row only counts if
   both pass in every run. The TLS probe keeps default chain validation and
   logs the certificate subject/issuer (for example `CN=example.com`,
   Cloudflare ECC CA).
5. HAP size is the signed file size; `libs` is the uncompressed sum of
   `libs/**` entries in the HAP zip.

`RUNS=7`; the table reports the minimum, median, and maximum process-start
time. The values are a spawn-time proxy, not a managed-runtime benchmark.

## Results

| Label | HAP bytes | libs uncompressed | start min / median / max (ms) | RSA | TLS |
|---|---:|---:|---|---|---|
| `static-jit` | 124,505,570 | 93,383,346 | 757 / **771** / 830 | PASS 7/7 | PASS 7/7 |
| `dynamic-jit` | 123,126,006 | 95,847,563 | 715 / **755** / 806 | PASS 7/7 | PASS 7/7 |
| `dynamic-aot` | 12,760,274 | 15,133,122 | 736 / **767** / 790 | PASS 7/7 | PASS 7/7 |
| `static-aot` | 14,693,155 | 13,217,426 | 714 / **775** / 788 | PASS 7/7 | PASS 7/7 |

Notes:

- The HAP sizes are signed files from the same probe and bundle. The dynamic
  JIT HAP is **1.38 MB smaller** than the static 3.6.5 JIT HAP even though its
  uncompressed `libs/**` is 2.46 MB larger; the static shim compresses poorly
  once signed.
- The seven-run medians are within **~20 ms** of each other (755-775 ms). The
  matrix does not show a meaningful startup win for dynamic OpenSSL, and it
  does not show an AOT penalty either. The earlier single-run figures
  (~0.6-0.7 s JIT, ~1.7 s AOT) used a different method and are superseded.
- The static-AOT HAP is 1.93 MB larger than the dynamic-AOT HAP; its
  uncompressed libraries are 1.92 MB smaller (static libssl/libcrypto are
  linked into the app ELF, while the dynamic route ships them separately).
- Two `dynamic-jit` runs needed one retry because the first attempt did not
  produce a matching managed-start line; the retry passed. All reported runs
  passed RSA/TLS.
- The plain bridge NativeAOT HAP reaches `Program.Run` and self-verifies:
  `managed start`, `RSA: PASS (2048 bits)`, `TLS: PASS (577 bytes)`. The
  earlier failure was a bare `LinkerArg` in the probe project replacing the
  SDK's native-library link arguments; removing it links `libSystem.Native.a`
  and lets the host `dlopen` the app library. The gate asserts no undefined
  `SystemNative_*` and the `openharmony_app_main` export.
- The TLS endpoint is `https://example.com` with default chain validation; the
  probe logs `cert_errors=None` and the certificate subject/issuer. Example:
  `subject="CN=example.com"`, `issuer="CN=Cloudflare TLS Issuing ECC CA 3,
  O=SSL Corporation, C=US"`.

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

RUNS=7 sh measure-hap.sh \
  static-jit=out/static-jit.hap \
  dynamic-jit=out/probe.hap \
  dynamic-aot=out/aot-probe.hap \
  static-aot=out/aot-static.hap
```

## Decision

**No-go for changing the GA default.** Keep the static 3.6.5 shim.

- The final seven-run matrix shows no startup advantage for the dynamic route;
  the dynamic JIT HAP is only 1.38 MB smaller, and that gain is a
  zip-compression artifact rather than a memory/startup win.
- The dynamic route has to ship and service three signed ELFs instead of one
  SDK-owned shim. App-local AOT works on the plain bridge, but it is a second
  packaging path (NativeAOT app library + app-local libs) and relies on the
  explicit `SystemNative_*`/`openharmony_app_main` regression checks.
- Dynamic app-local remains a useful **opt-in servicing/portability** mode
  (pin/update OpenSSL independently of the SDK) and stays fork-only; do not
  submit it upstream.
- The static 3.6.5 shim is already validated by the r3 SDK/workload gate and
  keeps the app HAP/runtime simple.
