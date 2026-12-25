#!/usr/bin/env bash
# Build static OpenSSL libraries for openharmony-{arm64,x64}.
#
# The OpenHarmony runtime/NativeAOT crypto path needs libssl.a and libcrypto.a
# built for aarch64-linux-ohos or x86_64-linux-ohos with -fPIC. Feed the
# resulting directory to scripts/build-ohos-aot-static-openssl.sh --openssl-dir
# <dir>.
#
# Usage:
#   build-ohos-openssl-static.sh \
#     --version 3.5.10 \
#     --out-dir /path/to/openssl-static \
#     [--arch arm64|x64] \
#     [--source-tarball openssl-3.5.10.tar.gz] \
#     [--ndk /path/to/ohos-sdk] [--jobs N]
#
# The source is downloaded from the upstream OpenSSL release when
# --source-tarball is omitted. --ndk defaults to OHOS_NDK_HOME / OHOS_SDK_ROOT.
# --arch defaults to arm64 for existing callers.
set -euo pipefail

VERSION=3.5.10
OUT_DIR=""
SOURCE_TARBALL=""
NDK="${OHOS_NDK_HOME:-${OHOS_SDK_ROOT:-}}"
JOBS=""
ARCH=arm64

usage() {
    sed -n '2,23p' "$0" | sed 's/^# \{0,1\}//'
}

while [ $# -gt 0 ]; do
    case "$1" in
        --version) VERSION="$2"; shift 2 ;;
        --out-dir) OUT_DIR="$2"; shift 2 ;;
        --arch) ARCH="$2"; shift 2 ;;
        --source-tarball) SOURCE_TARBALL="$2"; shift 2 ;;
        --ndk) NDK="$2"; shift 2 ;;
        --jobs) JOBS="$2"; shift 2 ;;
        -h|--help) usage; exit 0 ;;
        *) echo "unknown argument: $1" >&2; usage >&2; exit 2 ;;
    esac
done

[ -n "$OUT_DIR" ] || { echo "error: --out-dir is required" >&2; usage >&2; exit 2; }
[ -n "$NDK" ] || { echo "error: set --ndk or OHOS_NDK_HOME/OHOS_SDK_ROOT" >&2; exit 2; }
[ -d "$NDK/native/llvm/bin" ] || {
    echo "error: $NDK does not contain native/llvm/bin (pass the OHOS SDK root)" >&2
    exit 2
}

case "$ARCH" in
    arm64)
        TRIP=aarch64-unknown-linux-ohos
        OPENSSL_TARGET=linux-aarch64
        ;;
    x64)
        TRIP=x86_64-unknown-linux-ohos
        OPENSSL_TARGET=linux-x86_64
        ;;
    *)
        echo "error: --arch must be arm64 or x64 (got '$ARCH')" >&2
        exit 2
        ;;
esac
LLVM="$NDK/native/llvm/bin"
for tool in "$LLVM/$TRIP-clang" "$LLVM/$TRIP-clang++" "$LLVM/llvm-ar" "$LLVM/llvm-ranlib" "$LLVM/llvm-nm"; do
    [ -x "$tool" ] || { echo "error: missing $tool" >&2; exit 2; }
done

if [ -z "$JOBS" ]; then
    JOBS="$(getconf _NPROCESSORS_ONLN 2>/dev/null || echo 4)"
fi

WORK="$(mktemp -d "${TMPDIR:-/tmp}/ohos-openssl.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT HUP INT TERM

SRC="$WORK/src/openssl-$VERSION"
TARBALL="$SOURCE_TARBALL"
if [ -z "$TARBALL" ]; then
    TARBALL="$WORK/openssl-$VERSION.tar.gz"
    URL="https://github.com/openssl/openssl/releases/download/openssl-$VERSION/openssl-$VERSION.tar.gz"
    echo "== downloading $URL"
    curl -fsSL --retry 3 "$URL" -o "$TARBALL"
fi
[ -f "$TARBALL" ] || { echo "error: source tarball not found: $TARBALL" >&2; exit 1; }

case "$VERSION" in
    3.5.10) EXPECTED="809c73022dfbda5dc7c6c6908cb838d59cbbace61c02f4e6b5cbf0b3c456ca03" ;;
    3.6.5)  EXPECTED="a2157c2830efdec3788939b00c9b0638306d3f0bbb76dc4832ee503bb397df98" ;;
    *)      EXPECTED="" ;;
esac
if [ -n "$EXPECTED" ]; then
    GOT="$(sha256sum "$TARBALL" | cut -d' ' -f1)"
    [ "$GOT" = "$EXPECTED" ] || {
        echo "error: OpenSSL $VERSION sha256 mismatch: $GOT (expected $EXPECTED)" >&2
        exit 1
    }
    echo "== source sha256 OK"
else
    echo "WARN: no pinned sha256 for OpenSSL $VERSION; set --source-tarball and verify it" >&2
fi

echo "== extracting $TARBALL"
mkdir -p "$WORK/src"
tar xzf "$TARBALL" -C "$WORK/src"
[ -f "$SRC/Configure" ] || { echo "error: $SRC/Configure missing" >&2; exit 1; }

mkdir -p "$WORK/wrap" "$OUT_DIR"
ln -sf "$LLVM/$TRIP-clang"   "$WORK/wrap/$TRIP-gcc"
ln -sf "$LLVM/$TRIP-clang++" "$WORK/wrap/$TRIP-g++"
ln -sf "$LLVM/llvm-ar"       "$WORK/wrap/$TRIP-ar"
ln -sf "$LLVM/llvm-ranlib"   "$WORK/wrap/$TRIP-ranlib"
ln -sf "$LLVM/llvm-nm"       "$WORK/wrap/$TRIP-nm"

echo "== configuring OpenSSL $VERSION for $TRIP"
(
    cd "$SRC"
    # OpenSSL only defines OPENSSL_PIC for a shared build. Without it the
    # static libcrypto linked into the shim corrupts the heap under parallel
    # RSA keygen/export; build shared and install the static archives.
    PATH="$WORK/wrap:$LLVM:$PATH" perl Configure "$OPENSSL_TARGET" \
        shared no-tests -fPIC \
        --prefix="$OUT_DIR" --libdir=lib --cross-compile-prefix="$TRIP-"
    echo "== building with $JOBS jobs"
    PATH="$WORK/wrap:$LLVM:$PATH" make -j"$JOBS"
    PATH="$WORK/wrap:$LLVM:$PATH" make install_sw
)

[ -f "$OUT_DIR/lib/libssl.a" ] && [ -f "$OUT_DIR/lib/libcrypto.a" ] || {
    echo "error: OpenSSL static archives were not installed under $OUT_DIR/lib" >&2
    exit 1
}

{
    echo "OpenSSL $VERSION"
    echo "arch: $ARCH"
    echo "target: $TRIP"
    echo "ndk: $NDK"
    echo "built: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
} > "$OUT_DIR/build-info.txt"
( cd "$OUT_DIR" && find . -type f ! -name SHA256SUMS -print0 | sort -z | xargs -0 -r sha256sum > SHA256SUMS )

echo "== staged $OUT_DIR"
echo "   libssl.a / libcrypto.a / include/ / SHA256SUMS"
echo "   next: scripts/build-ohos-aot-static-openssl.sh --openssl-dir $OUT_DIR"
