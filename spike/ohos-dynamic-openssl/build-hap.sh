#!/bin/sh
# Build, inject, sign and start the app-local OpenSSL HAP probe.
#
# The published HAP carries the runtime pack's static crypto shim. This script
# replaces it in libs/arm64-v8a/ with the dynamic dlopen shim and adds the
# app-local libssl.so.3/libcrypto.so.3, then signs and installs the result.
#
# Required:
#   DOTNET               SDK with the OpenHarmony workload installed
#   OHOS_WORKLOAD_DIR    checkout that has scripts/sign-for-device.sh and the
#                        built Microsoft.OpenHarmony.Hosting.dll
# Optional:
#   DYNAMIC_SHIM         dynamic crypto shim (default: dynamic-hap-unsigned-libs)
#   OPENSSL_LIB_DIR      directory with libssl.so.3/libcrypto.so.3
#   HDC                  hdc wrapper (default: hdc)
#   UDID                 device UDID for sign-for-device.sh
#   OUT                  output directory (default: <script dir>/out)
#   BUNDLE               bundle name (default: mauidemo.dotnet.springmin.com)
set -eu

HERE="$(cd "$(dirname "$0")" && pwd)"
DOTNET="${DOTNET:-dotnet}"
OHOS_WORKLOAD_DIR="${OHOS_WORKLOAD_DIR:-/storage/Users/currentUser/springsources/ohos-workload}"
# The launcher scheme: the dynamic shim carries RUNPATH=$ORIGIN, so its
# dlopen("libssl.so.3") resolves the app-local libraries next to it without a
# device launcher, LD_LIBRARY_PATH or a host wrapper. Create it from the base
# shim once; override DYNAMIC_SHIM to supply another build.
BASE_SHIM="${BASE_SHIM:-/data/storage/el2/base/tmp/opencode/dynamic-hap-unsigned-libs/libSystem.Security.Cryptography.Native.OpenSsl.so}"
ORIGIN_SHIM="$HERE/out/libSystem.Security.Cryptography.Native.OpenSsl.so"
if [ ! -f "$ORIGIN_SHIM" ] && [ -f "$BASE_SHIM" ] && command -v patchelf >/dev/null 2>&1; then
    mkdir -p "$HERE/out"
    patchelf --set-rpath '$ORIGIN' --output "$ORIGIN_SHIM" "$BASE_SHIM"
fi
DYNAMIC_SHIM="${DYNAMIC_SHIM:-$ORIGIN_SHIM}"
OPENSSL_LIB_DIR="${OPENSSL_LIB_DIR:-/data/storage/el2/base/tmp/opencode/dynamic-hap-unsigned-libs}"
HDC="${HDC:-hdc}"
UDID="${UDID:-}"
OUT="${OUT:-$HERE/out}"
BUNDLE="${BUNDLE:-mauidemo.dotnet.springmin.com}"

[ -x "$DOTNET" ] || { echo "ERROR: DOTNET is not executable: $DOTNET" >&2; exit 1; }
[ -f "$DYNAMIC_SHIM" ] || { echo "ERROR: dynamic shim not found: $DYNAMIC_SHIM" >&2; exit 1; }
[ -f "$OPENSSL_LIB_DIR/libssl.so.3" ] || { echo "ERROR: libssl.so.3 not found in $OPENSSL_LIB_DIR" >&2; exit 1; }
[ -f "$OPENSSL_LIB_DIR/libcrypto.so.3" ] || { echo "ERROR: libcrypto.so.3 not found in $OPENSSL_LIB_DIR" >&2; exit 1; }
HOSTING="$OHOS_WORKLOAD_DIR/src/Microsoft.OpenHarmony.Hosting/bin/Release/net11.0/Microsoft.OpenHarmony.Hosting.dll"
[ -f "$HOSTING" ] || { echo "ERROR: hosting assembly not found: $HOSTING" >&2; exit 1; }

mkdir -p "$OUT"
echo "== publish the HAP with the current SDK =="
"$DOTNET" publish "$HERE/hap/DynamicHapProbe.csproj" -c Release -r openharmony-arm64 \
    -p:OpenHarmonyHapPackage=true \
    -p:OpenHarmonyHapSigning=false \
    -p:OpenHarmonyBundleName="$BUNDLE" \
    -p:OpenHarmonyUIPage=pages/Index \
    -p:OpenHarmonyRuntimeMode=jit \
    -p:OpenHarmonyFeatures=network \
    -p:OpenHarmonyHostingPath="$HOSTING" \
    -v:m

HAP="$(find "$HERE/hap/bin" -name '*-unsigned.hap' -print 2>/dev/null | head -1)"
[ -n "$HAP" ] || { echo "ERROR: publish did not produce an unsigned HAP" >&2; exit 1; }
echo "unsigned HAP: $HAP"

echo "== replace the static shim and add app-local OpenSSL =="
python3 - "$HAP" "$OUT/probe-unsigned.hap" "$DYNAMIC_SHIM" "$OPENSSL_LIB_DIR" <<'PY'
import os
import sys
import zipfile

src, out, shim, libdir = sys.argv[1:5]
replacements = {
    'libs/arm64-v8a/libSystem.Security.Cryptography.Native.OpenSsl.so': shim,
    'libs/arm64-v8a/libssl.so.3': os.path.join(libdir, 'libssl.so.3'),
    'libs/arm64-v8a/libcrypto.so.3': os.path.join(libdir, 'libcrypto.so.3'),
}
data = {name: open(path, 'rb').read() for name, path in replacements.items()}
seen = set()
with zipfile.ZipFile(src) as zin, zipfile.ZipFile(out, 'w', zipfile.ZIP_DEFLATED) as zout:
    for item in zin.infolist():
        body = zin.read(item.filename)
        if item.filename in data:
            body = data[item.filename]
            seen.add(item.filename)
        zout.writestr(item, body)
    for name, body in data.items():
        if name not in seen:
            zout.writestr(name, body)
print('replaced:', ', '.join(sorted(seen)) or '<none>')
print('added:   ', ', '.join(sorted(set(data) - seen)) or '<none>')
PY

[ -n "$UDID" ] || { echo "ERROR: UDID is required for sign-for-device.sh" >&2; exit 1; }
SIGNED="$OUT/probe.hap"
echo "== sign for the device =="
( cd "$OHOS_WORKLOAD_DIR" && sh scripts/sign-for-device.sh "$UDID" \
    --bundle "$BUNDLE" --unsigned "$OUT/probe-unsigned.hap" --out "$SIGNED" )
echo "signed HAP: $SIGNED"

echo "== install and start =="
"$HDC" shell bm clean -n "$BUNDLE" -d >/dev/null 2>&1 || true
"$HDC" shell bm clean -n "$BUNDLE" -c >/dev/null 2>&1 || true
"$HDC" shell aa force-stop "$BUNDLE" >/dev/null 2>&1 || true
"$HDC" install -r "$SIGNED"
"$HDC" shell hilog -r >/dev/null 2>&1 || true
"$HDC" shell aa start -a EntryAbility -b "$BUNDLE" >/dev/null 2>&1 || true
sleep 10
PID="$("$HDC" shell pidof "$BUNDLE" 2>/dev/null | tr -d '\r' | head -1)"
[ -n "$PID" ] || { echo "ERROR: $BUNDLE did not start" >&2; exit 1; }
echo "started pid=$PID"
echo "probe writes dotnet-status.txt inside the app sandbox; if hdc cannot read it,"
echo "check the app log with: $HDC shell hilog -x | grep dynamic-hap-probe"
