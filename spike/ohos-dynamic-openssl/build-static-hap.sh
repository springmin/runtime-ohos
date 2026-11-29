#!/bin/sh
# Build and sign the static-3.6.5 JIT baseline HAP.
#
# Same project as build-hap.sh, but no shim replacement and no app-local
# libssl/libcrypto: the runtime pack's 5.28 MB static OpenSSL 3.6.5 shim is the
# GA packaging. Used by measure-hap.sh for the size/startup comparison.
set -eu
HERE="$(cd "$(dirname "$0")" && pwd)"
DOTNET="${DOTNET:-dotnet}"
OHOS_WORKLOAD_DIR="${OHOS_WORKLOAD_DIR:-/storage/Users/currentUser/springsources/ohos-workload}"
HDC="${HDC:-hdc}"
UDID="${UDID:-}"
OUT="${OUT:-$HERE/out}"
BUNDLE="${BUNDLE:-mauidemo.dotnet.springmin.com}"
HOSTING="$OHOS_WORKLOAD_DIR/src/Microsoft.OpenHarmony.Hosting/bin/Release/net11.0/Microsoft.OpenHarmony.Hosting.dll"
GRAPHICS="$OHOS_WORKLOAD_DIR/src/Microsoft.OpenHarmony.Maui.Graphics/bin/Release/net11.0/Microsoft.OpenHarmony.Maui.Graphics.dll"
[ -x "$DOTNET" ] || { echo "ERROR: DOTNET is not executable: $DOTNET" >&2; exit 1; }
[ -f "$HOSTING" ] && [ -f "$GRAPHICS" ] || { echo "ERROR: hosting/graphics assemblies missing" >&2; exit 1; }
mkdir -p "$OUT"

echo "== publish the default (static 3.6.5 shim) JIT HAP =="
rm -rf "$HERE/hap/bin" "$HERE/hap/obj"
"$DOTNET" publish "$HERE/hap/DynamicHapProbe.csproj" -c Release -r openharmony-arm64 -m:1 \
    -p:OpenHarmonyHapPackage=true \
    -p:OpenHarmonyHapSigning=false \
    -p:OpenHarmonyBundleName="$BUNDLE" \
    -p:OpenHarmonyUIPage=pages/Index \
    -p:OpenHarmonyRuntimeMode=jit \
    -p:OpenHarmonyFeatures=network \
    -p:OpenHarmonyHostingPath="$HOSTING" \
    -p:OpenHarmonyMauiGraphicsPath="$GRAPHICS" \
    -v:m

HAP="$(find "$HERE/hap/bin" -name '*-unsigned.hap' -print 2>/dev/null | head -1)"
[ -n "$HAP" ] || { echo "ERROR: publish did not produce an unsigned HAP" >&2; exit 1; }
echo "unsigned HAP: $HAP"

[ -n "$UDID" ] || { echo "ERROR: UDID is required for sign-for-device.sh" >&2; exit 1; }
SIGNED="$OUT/static-jit.hap"
echo "== sign for the device =="
( cd "$OHOS_WORKLOAD_DIR" && sh scripts/sign-for-device.sh "$UDID" \
    --bundle "$BUNDLE" --unsigned "$HAP" --out "$SIGNED" )
echo "signed HAP: $SIGNED ($(stat -c '%s' "$SIGNED") B)"
