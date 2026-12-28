#!/bin/sh
# Verifies that one or more OpenHarmony runtime-pack nupkgs keep the
# System.Net.Http HTTP/3 client path (TrySendUsingHttp3Async + QuicConnection.get_IsSupported).
#
# Usage: check-openharmony-http3-pack.sh <openharmony-x64|openharmony-arm64> <runtime-pack.nupkg>...
set -eu

[ "$#" -ge 2 ] || {
    echo "usage: $0 <openharmony-x64|openharmony-arm64> <runtime-pack.nupkg>..." >&2
    exit 2
}
RID="$1"; shift
case "$RID" in
    openharmony-x64|openharmony-arm64) ;;
    *) echo "unsupported RID for HTTP/3 ILLink check: $RID" >&2; exit 2 ;;
esac

W="$(cd "$(dirname "$0")/.." && pwd)"
CHECKER="$W/scripts/check-openharmony-http3-il.cs"
DOTNET_BIN="${DOTNET:-}"
if [ -z "$DOTNET_BIN" ]; then
    if [ -x "$PWD/.dotnet/dotnet" ]; then
        DOTNET_BIN="$PWD/.dotnet/dotnet"
    elif [ -x "$W/.dotnet/dotnet" ]; then
        DOTNET_BIN="$W/.dotnet/dotnet"
    else
        DOTNET_BIN="$(command -v dotnet || true)"
    fi
fi
[ -n "$DOTNET_BIN" ] && [ -x "$DOTNET_BIN" ] || { echo "dotnet SDK not found for HTTP/3 ILLink check" >&2; exit 1; }
[ -f "$CHECKER" ] || { echo "checker not found: $CHECKER" >&2; exit 1; }

TMP="$(mktemp -d "${TMPDIR:-/tmp}/ohos-http3-check.XXXXXX")"
cleanup() { rm -rf "$TMP"; }
trap cleanup EXIT INT TERM

found=0
for pkg in "$@"; do
    [ -f "$pkg" ] || { echo "runtime pack not found: $pkg" >&2; exit 1; }
    out="$TMP/pack-$found"
    mkdir -p "$out"
    python3 - "$pkg" "$RID" "$out" <<'PY'
import sys, zipfile, os
pkg, rid, out = sys.argv[1:4]
prefix = f"runtimes/{rid}/lib/"
with zipfile.ZipFile(pkg) as z:
    matches = [n for n in z.namelist()
               if n.startswith(prefix) and n.endswith("/System.Net.Http.dll")]
    if len(matches) != 1:
        raise SystemExit(f"{pkg}: expected one {prefix}*/System.Net.Http.dll, found {matches}")
    rel = matches[0]
    dest = os.path.join(out, os.path.basename(rel))
    with open(dest, "wb") as f:
        f.write(z.read(rel))
    print(dest)
PY
    dll="$out/System.Net.Http.dll"
    [ -f "$dll" ] || { echo "System.Net.Http.dll extraction failed from $pkg" >&2; exit 1; }
    cp -f "$CHECKER" "$TMP/check-openharmony-http3-il.cs"
    (cd "$TMP" && env -u DOTNET_ROOT DOTNET_SYSTEM_GLOBALIZATION_INVARIANT=1 \
        "$DOTNET_BIN" run "$TMP/check-openharmony-http3-il.cs" -- "$dll")
    found=$((found + 1))
done

[ "$found" -gt 0 ] || { echo "no runtime packs checked" >&2; exit 1; }
echo "HTTP3_ILLINK_CHECK_OK_COUNT $RID packs=$found"
