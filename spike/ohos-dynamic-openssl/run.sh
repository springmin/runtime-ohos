#!/bin/sh
set -eu
HERE="$(cd "$(dirname "$0")" && pwd)"
SDK="${DOTNET_ROOT:-/storage/Users/currentUser/.dotnet.11.0.100}"
SHIM="${DYNAMIC_SHIM:-/data/storage/el2/base/tmp/opencode/dynamic-shim-signed.so}"
OPENSSL_DIR="${OPENSSL_LIB_DIR:-/data/storage/el2/base/tmp/opencode/libshim}"
MODE="${1:-all}"
RUNTIME="$SDK/shared/Microsoft.NETCore.App/11.0.0"
TARGET="$RUNTIME/libSystem.Security.Cryptography.Native.OpenSsl.so"
[ -x "$SDK/dotnet" ] || { echo "ERROR: dotnet not found: $SDK/dotnet" >&2; exit 1; }
[ -f "$SHIM" ] || { echo "ERROR: dynamic shim not found: $SHIM" >&2; exit 1; }
[ -f "$OPENSSL_DIR/libssl.so.3" ] || { echo "ERROR: libssl.so.3 not found in $OPENSSL_DIR" >&2; exit 1; }

"$SDK/dotnet" build "$HERE/ohos-dynamic-openssl.csproj" -c Release -v:m
REPO_ROOT="$(cd "$HERE/../.." && pwd)"
DLL="$REPO_ROOT/artifacts/bin/ohos-dynamic-openssl/Release/net11.0/ohos-dynamic-openssl.dll"
[ -f "$DLL" ] || DLL="$HERE/bin/Release/net11.0/ohos-dynamic-openssl.dll"
[ -f "$DLL" ] || { echo "ERROR: probe assembly not found under $REPO_ROOT/artifacts/bin or $HERE/bin" >&2; exit 1; }
BACKUP="$TARGET.dynamic-spike.bak"
cp -f "$TARGET" "$BACKUP"
restore() { cp -f "$BACKUP" "$TARGET" 2>/dev/null || true; rm -f "$BACKUP"; }
trap restore EXIT INT TERM
cp -f "$SHIM" "$TARGET"
chmod 755 "$TARGET"
if [ -x "$SDK/selfsign" ]; then "$SDK/selfsign" "$TARGET" --force >/dev/null 2>&1 || true; fi
echo "dynamic shim installed: $SHIM"
echo "app-local OpenSSL: $OPENSSL_DIR"
LD_LIBRARY_PATH="$OPENSSL_DIR:${LD_LIBRARY_PATH:-}" \
  "$SDK/dotnet" "$DLL" "$MODE"
