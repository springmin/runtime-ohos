#!/bin/sh
# Build and sign the static-3.6.5 NativeAOT HAP baseline.
#
# Requires the direct-call crypto archive + static libssl.a/libcrypto.a staged
# by runtime-ohos scripts/build-ohos-aot-static-openssl.sh for OpenSSL 3.6.5:
#   sh build-aot-static-hap.sh <static-openssl-dir>
set -eu
HERE="$(cd "$(dirname "$0")" && pwd)"
DOTNET="${DOTNET:-dotnet}"
OHOS_WORKLOAD_DIR="${OHOS_WORKLOAD_DIR:-/storage/Users/currentUser/springsources/ohos-workload}"
AOT_FEED="${AOT_FEED:-/data/storage/el2/base/tmp/opencode/aot-assets-11}"
STATIC_DIR="${1:-${STATIC_DIR:-/data/storage/el2/base/tmp/opencode/ohos-aot-static-openssl-3.6.5}}"
HDC="${HDC:-hdc}"
UDID="${UDID:-}"
OUT="${OUT:-$HERE/out}"
BUNDLE="${BUNDLE:-mauidemo.dotnet.springmin.com}"
HOSTING="$OHOS_WORKLOAD_DIR/src/Microsoft.OpenHarmony.Hosting/bin/Release/net11.0/Microsoft.OpenHarmony.Hosting.dll"
GRAPHICS="$OHOS_WORKLOAD_DIR/src/Microsoft.OpenHarmony.Maui.Graphics/bin/Release/net11.0/Microsoft.OpenHarmony.Maui.Graphics.dll"
[ -x "$DOTNET" ] || { echo "ERROR: DOTNET is not executable: $DOTNET" >&2; exit 1; }
[ -f "$STATIC_DIR/libSystem.Security.Cryptography.Native.OpenSsl.a" ] || { echo "ERROR: direct crypto archive missing in $STATIC_DIR" >&2; exit 1; }
[ -f "$STATIC_DIR/libssl.a" ] && [ -f "$STATIC_DIR/libcrypto.a" ] || { echo "ERROR: static OpenSSL archives missing in $STATIC_DIR" >&2; exit 1; }
[ -f "$HOSTING" ] && [ -f "$GRAPHICS" ] || { echo "ERROR: hosting/graphics assemblies missing" >&2; exit 1; }
mkdir -p "$OUT/aot-feed"
cp -f "$AOT_FEED"/*.nupkg "$OUT/aot-feed/"

echo "== publish the static-OpenSSL NativeAOT HAP =="
rm -rf "$HERE/hap/bin" "$HERE/hap/obj"
"$DOTNET" publish "$HERE/hap/DynamicHapProbe.csproj" -c Release -r openharmony-arm64 -m:1 \
    -p:PublishAot=true -p:PublishAotUsingRuntimePack=true -p:NativeLib=Shared \
    -p:CompressSymbols=false -p:CopyOutputSymbolsToPublishDirectory=false \
    -p:InvariantGlobalization=true -p:RunAnalyzers=false -p:TreatWarningsAsErrors=false \
    -p:OpenHarmonyHapPackage=true -p:OpenHarmonyHapSigning=false \
    -p:OpenHarmonyBundleName="$BUNDLE" \
    -p:OpenHarmonyUIPage=pages/Index \
    -p:OpenHarmonyRuntimeMode=aot \
    -p:OpenHarmonyFeatures=network \
    -p:OpenHarmonyStaticOpenSsl=true -p:OpenHarmonyStaticOpenSslDir="$STATIC_DIR" \
    -p:OpenHarmonyHostingPath="$HOSTING" \
    -p:OpenHarmonyMauiGraphicsPath="$GRAPHICS" \
    --source "$OUT/aot-feed" -v:m

HAP="$(find "$HERE/hap/bin" -name '*-unsigned.hap' -print 2>/dev/null | head -1)"
[ -n "$HAP" ] || { echo "ERROR: publish did not produce an unsigned HAP" >&2; exit 1; }
echo "unsigned HAP: $HAP"
python3 - "$HAP" <<'PY'
import sys, zipfile
z = zipfile.ZipFile(sys.argv[1])
names = set(z.namelist())
for n in ('libs/arm64-v8a/libssl.so.3', 'libs/arm64-v8a/libcrypto.so.3',
          'libs/arm64-v8a/libSystem.Security.Cryptography.Native.OpenSsl.so'):
    assert n not in names, f'static AOT HAP unexpectedly contains {n}'
print('static AOT HAP shape OK (no shared OpenSSL/crypto shim)')
PY

[ -n "$UDID" ] || { echo "ERROR: UDID is required for sign-for-device.sh" >&2; exit 1; }
SIGNED="$OUT/aot-static.hap"
echo "== sign for the device =="
( cd "$OHOS_WORKLOAD_DIR" && sh scripts/sign-for-device.sh "$UDID" \
    --bundle "$BUNDLE" --unsigned "$HAP" --out "$SIGNED" )
echo "signed HAP: $SIGNED ($(stat -c '%s' "$SIGNED") B)"
