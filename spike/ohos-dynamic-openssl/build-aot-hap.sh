#!/bin/sh
# Build, inject, sign and start the NativeAOT app-local OpenSSL HAP probe.
#
# The JIT probe ships the runtime pack's static crypto shim. A NativeAOT app
# links the runtime pack's dlopen-shim archive into lib<stem>.so, so this probe
# only adds the app-local libssl.so.3/libcrypto.so.3. The shim is patched with
# RUNPATH=$ORIGIN (out/) so the app-local libraries resolve no matter which
# directory the host extracts the payload to.
#
# Required:
#   DOTNET               SDK with the OpenHarmony workload installed
#   OHOS_WORKLOAD_DIR    checkout with scripts/sign-for-device.sh and the
#                        built Microsoft.OpenHarmony.Hosting*.dll
# Optional:
#   AOT_FEED             directory with the NativeAOT nupkgs
#   OPENSSL_LIB_DIR      directory with libssl.so.3/libcrypto.so.3
#   DYNAMIC_SHIM         RUNPATH=$ORIGIN shim (default: out/...so)
#   HDC / UDID           device install/start
#   OUT / BUNDLE
set -eu

HERE="$(cd "$(dirname "$0")" && pwd)"
DOTNET="${DOTNET:-dotnet}"
OHOS_WORKLOAD_DIR="${OHOS_WORKLOAD_DIR:-/storage/Users/currentUser/springsources/ohos-workload}"
AOT_FEED="${AOT_FEED:-/data/storage/el2/base/tmp/opencode/aot-assets-11}"
OPENSSL_LIB_DIR="${OPENSSL_LIB_DIR:-/data/storage/el2/base/tmp/opencode/dynamic-hap-unsigned-libs}"
DYNAMIC_SHIM="${DYNAMIC_SHIM:-$HERE/out/libSystem.Security.Cryptography.Native.OpenSsl.so}"
HDC="${HDC:-hdc}"
UDID="${UDID:-}"
OUT="${OUT:-$HERE/out}"
HAP_DIR="${HAP_DIR:-$HERE/hap}"
REQUIRE_RSA_TLS="${REQUIRE_RSA_TLS:-1}"
BUNDLE="${BUNDLE:-mauidemo.dotnet.springmin.com}"

[ -x "$DOTNET" ] || { echo "ERROR: DOTNET is not executable: $DOTNET" >&2; exit 1; }
[ -d "$AOT_FEED" ] || { echo "ERROR: AOT feed not found: $AOT_FEED" >&2; exit 1; }
[ -f "$OPENSSL_LIB_DIR/libssl.so.3" ] && [ -f "$OPENSSL_LIB_DIR/libcrypto.so.3" ] \
    || { echo "ERROR: libssl.so.3/libcrypto.so.3 not found in $OPENSSL_LIB_DIR" >&2; exit 1; }
[ -f "$DYNAMIC_SHIM" ] || { echo "ERROR: dynamic shim not found: $DYNAMIC_SHIM" >&2; exit 1; }
HOSTING="$OHOS_WORKLOAD_DIR/src/Microsoft.OpenHarmony.Hosting/bin/Release/net11.0/Microsoft.OpenHarmony.Hosting.dll"
GRAPHICS="$OHOS_WORKLOAD_DIR/src/Microsoft.OpenHarmony.Maui.Graphics/bin/Release/net11.0/Microsoft.OpenHarmony.Maui.Graphics.dll"
[ -f "$HOSTING" ] || { echo "ERROR: hosting assembly not found: $HOSTING" >&2; exit 1; }
[ -f "$GRAPHICS" ] || { echo "ERROR: Maui.Graphics assembly not found: $GRAPHICS" >&2; exit 1; }

mkdir -p "$OUT/aot-feed"
cp -f "$AOT_FEED"/*.nupkg "$OUT/aot-feed/"

echo "== publish the NativeAOT HAP =="
rm -rf "$HAP_DIR/bin" "$HAP_DIR/obj"
"$DOTNET" publish "$HAP_DIR/DynamicHapProbe.csproj" -c Release -r openharmony-arm64 -m:1 \
    -p:PublishAot=true -p:PublishAotUsingRuntimePack=true -p:NativeLib=Shared \
    -p:CompressSymbols=false -p:CopyOutputSymbolsToPublishDirectory=false \
    -p:InvariantGlobalization=true -p:RunAnalyzers=false -p:TreatWarningsAsErrors=false \
    -p:OpenHarmonyHapPackage=true \
    -p:OpenHarmonyHapSigning=false \
    -p:OpenHarmonyBundleName="$BUNDLE" \
    -p:OpenHarmonyUIPage=pages/Index \
    -p:OpenHarmonyRuntimeMode=aot \
    -p:OpenHarmonyFeatures=network \
    -p:OpenHarmonyHostingPath="$HOSTING" \
    -p:OpenHarmonyMauiGraphicsPath="$GRAPHICS" \
    --source "$OUT/aot-feed" \
    -v:m

HAP="$(find "$HAP_DIR/bin" -name '*-unsigned.hap' -print 2>/dev/null | head -1)"
[ -n "$HAP" ] || { echo "ERROR: publish did not produce an unsigned HAP" >&2; exit 1; }
APP_LIB="$(find "$HAP_DIR/bin" -path '*/publish/libDynamicHapProbe.so' -print 2>/dev/null | head -1)"
[ -n "$APP_LIB" ] || { echo "ERROR: NativeAOT app library libDynamicHapProbe.so missing" >&2; exit 1; }
echo "unsigned HAP: $HAP"
echo "AOT app lib:  $(stat -c '%s' "$APP_LIB") B"
# A bare LinkerArg item replaces the SDK's own native-library link arguments on
# this SDK, leaving SystemNative_* undefined; the host then cannot dlopen the
# app library and silently falls back to JIT. Fail closed instead.
if command -v llvm-nm >/dev/null 2>&1; then
    _nm=llvm-nm
else
    _nm=nm
fi
if "$_nm" -D -u "$APP_LIB" 2>/dev/null | grep -q 'SystemNative_'; then
    echo "ERROR: AOT app library has undefined SystemNative_* symbols;" >&2
    echo "       do not add a bare LinkerArg item to the app project (use ExtraLinkerArg)." >&2
    exit 1
fi
"$_nm" -D --defined-only "$APP_LIB" 2>/dev/null | grep -q 'openharmony_app_main' \
    || { echo "ERROR: AOT app library has no openharmony_app_main export" >&2; exit 1; }

echo "== check the AOT HAP shape (dlopen shim archive, no shared crypto shim) =="
python3 - "$HAP" <<'PY'
import sys, zipfile
z = zipfile.ZipFile(sys.argv[1])
names = set(z.namelist())
assert 'libs/arm64-v8a/libDynamicHapProbe.so' in names, 'AOT app library missing from HAP'
assert 'libs/arm64-v8a/libSystem.Security.Cryptography.Native.OpenSsl.so' not in names, \
    'AOT HAP unexpectedly contains the JIT crypto shim'
assert z.read('libs/arm64-v8a/runtime-mode.txt').strip() == b'aot', 'runtime-mode marker is not aot'
print('AOT HAP shape OK (app .so + runtime-mode=aot, no JIT shim)')
PY

echo "== add the app-local OpenSSL =="
python3 - "$HAP" "$OUT/aot-probe-unsigned.hap" "$OPENSSL_LIB_DIR" <<'PY'
import os, sys, zipfile
src, out, libdir = sys.argv[1:4]
add = {name: open(os.path.join(libdir, name), 'rb').read()
       for name in ('libssl.so.3', 'libcrypto.so.3')}
with zipfile.ZipFile(src) as zin, zipfile.ZipFile(out, 'w', zipfile.ZIP_DEFLATED) as zout:
    for item in zin.infolist():
        zout.writestr(item, zin.read(item.filename))
    for name, body in add.items():
        zout.writestr('libs/arm64-v8a/' + name, body)
print('added:', ', '.join(sorted(add)))
PY

[ -n "$UDID" ] || { echo "ERROR: UDID is required for sign-for-device.sh" >&2; exit 1; }
SIGNED="$OUT/aot-probe.hap"
echo "== sign for the device =="
( cd "$OHOS_WORKLOAD_DIR" && sh scripts/sign-for-device.sh "$UDID" \
    --bundle "$BUNDLE" --unsigned "$OUT/aot-probe-unsigned.hap" --out "$SIGNED" )
echo "signed HAP: $SIGNED ($(stat -c '%s' "$SIGNED") B)"

echo "== install and start =="
"$HDC" shell bm clean -n "$BUNDLE" -d >/dev/null 2>&1 || true
"$HDC" shell bm clean -n "$BUNDLE" -c >/dev/null 2>&1 || true
"$HDC" shell aa force-stop "$BUNDLE" >/dev/null 2>&1 || true
"$HDC" install -r "$SIGNED"
"$HDC" shell hilog -r >/dev/null 2>&1 || true
T0="$(date +%s%N)"
"$HDC" shell aa start -a EntryAbility -b "$BUNDLE" >/dev/null 2>&1 || true

i=0
START_MS=""
while [ "$i" -lt 300 ]; do
    if "$HDC" shell hilog -x 2>/dev/null | grep -q 'dynamic-hap-probe managed start'; then
        T1="$(date +%s%N)"
        START_MS=$(( (T1 - T0) / 1000000 ))
        break
    fi
    i=$((i + 1))
    sleep 0.2
done
if [ -z "$START_MS" ]; then
    if [ "$REQUIRE_RSA_TLS" = 1 ]; then
        echo "ERROR: AOT HAP did not start the managed host" >&2
        exit 1
    fi
    echo "WARN: the plain bridge AOT HAP started but did not reach Program.Run;"
    echo "      this is expected until the AOT route is driven through the MAUI host."
    echo "      Set REQUIRE_RSA_TLS=1 to make this fatal."
    exit 0
fi
PID="$("$HDC" shell pidof "$BUNDLE" 2>/dev/null | tr -d '\r' | head -1)"
[ -n "$PID" ] || { echo "ERROR: $BUNDLE did not start" >&2; exit 1; }
echo "managed start: ${START_MS} ms (pid=$PID)"

# Wait for the RSA/TLS worker and capture the evidence.
i=0
while [ "$i" -lt 150 ]; do
    LOG="$("$HDC" shell hilog -x 2>/dev/null | grep -E 'dynamic-hap-probe (rsa|tls)=' || true)"
    if printf '%s\n' "$LOG" | grep -q 'rsa=PASS' && printf '%s\n' "$LOG" | grep -q 'tls=PASS'; then
        printf '%s\n' "$LOG" | tail -4
        break
    fi
    i=$((i + 1))
    sleep 0.4
done
printf '%s\n' "$LOG" | grep -q 'rsa=PASS' || { echo "ERROR: AOT RSA probe failed" >&2; exit 1; }
printf '%s\n' "$LOG" | grep -q 'tls=PASS' || { echo "ERROR: AOT TLS probe failed" >&2; exit 1; }
echo "AOT app-local OpenSSL: RSA/TLS PASS"
"$HDC" shell "snapshot_display -f /data/local/tmp/aot-probe.jpeg" 2>&1 | tail -1 || true
"$HDC" file recv /data/local/tmp/aot-probe.jpeg "$HERE/aot-probe.jpeg" 2>&1 | tail -1 || true
