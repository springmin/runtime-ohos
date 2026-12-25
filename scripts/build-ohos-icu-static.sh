#!/usr/bin/env bash
# Build static ICU libraries for openharmony-{arm64,x64}.
#
# Mirrors the ICU asset recipe in eng/docker/openharmony/build-ohos-assets.sh:
# build host tools once, then cross-build static libicuuc/libicui18n/libicudata
# for the OpenHarmony target arch. The resulting prefix can be passed as
# -DCMAKE_ICU_DIR / -DICU_ROOT to runtime/native builds.
#
# Usage:
#   build-ohos-icu-static.sh \
#     --version 75.1 \
#     --out-dir /path/to/icu \
#     [--arch arm64|x64] \
#     [--source-tarball icu4c-75_1-src.tgz] \
#     [--ndk /path/to/ohos-sdk] [--jobs N]
#
# --ndk defaults to OHOS_NDK_HOME / OHOS_SDK_ROOT. --arch defaults to arm64.
set -euo pipefail

VERSION=75.1
OUT_DIR=""
SOURCE_TARBALL=""
NDK="${OHOS_NDK_HOME:-${OHOS_SDK_ROOT:-}}"
JOBS=""
ARCH=arm64

usage() {
    sed -n '2,22p' "$0" | sed 's/^# \{0,1\}//'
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
[ -n "$NDK" ] || { echo "error: set --ndk or OHOS_NDK_HOME/OHOS_SDK_ROOT" >&2; usage >&2; exit 2; }
[ -d "$NDK/native/llvm/bin" ] || {
    echo "error: $NDK does not contain native/llvm/bin (pass the OHOS SDK root)" >&2
    exit 2
}

case "$ARCH" in
    arm64)
        TRIP=aarch64-unknown-linux-ohos
        ICU_HOST=aarch64-linux-gnu
        ;;
    x64)
        TRIP=x86_64-unknown-linux-ohos
        # Canonicalize to a distinct tuple on x86_64 hosts so configure treats
        # this as a cross build (the target binary is OHOS musl, not host glibc).
        ICU_HOST=x86_64-linux-musl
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

WORK="$(mktemp -d "${TMPDIR:-/tmp}/ohos-icu.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT HUP INT TERM

TARBALL="$SOURCE_TARBALL"
if [ -z "$TARBALL" ]; then
    TARBALL="$WORK/icu4c.tar.gz"
    URL="https://github.com/unicode-org/icu/releases/download/release-${VERSION//./-}/icu4c-${VERSION//./_}-src.tgz"
    echo "== downloading $URL"
    curl -fsSL --retry 3 "$URL" -o "$TARBALL"
fi
[ -f "$TARBALL" ] || { echo "error: source tarball not found: $TARBALL" >&2; exit 1; }

case "$VERSION" in
    75.1) EXPECTED="cb968df3e4d2e87e8b11c49a5d01c787bd13b9545280fc6642f826527618caef" ;;
    *) EXPECTED="" ;;
esac
if [ -n "$EXPECTED" ]; then
    GOT="$(sha256sum "$TARBALL" | cut -d' ' -f1)"
    [ "$GOT" = "$EXPECTED" ] || {
        echo "error: ICU $VERSION sha256 mismatch: $GOT (expected $EXPECTED)" >&2
        exit 1
    }
    echo "== source sha256 OK"
else
    echo "WARN: no pinned sha256 for ICU $VERSION; verify the source tarball" >&2
fi

echo "== extracting ICU $VERSION"
mkdir -p "$WORK/src" "$WORK/host" "$WORK/target" "$OUT_DIR"
tar xzf "$TARBALL" -C "$WORK/src"
[ -f "$WORK/src/icu/source/configure" ] || { echo "error: ICU configure not found in tarball" >&2; exit 1; }

HOST_ARCH="$(uname -m 2>/dev/null || echo x86_64)"
case "$HOST_ARCH" in
    aarch64|arm64) HOST_BUILD=aarch64-linux-gnu ;;
    x86_64|amd64) HOST_BUILD=x86_64-linux-gnu ;;
    *) echo "error: unsupported host architecture '$HOST_ARCH' (set ICU_BUILD_TRIPLET)" >&2; exit 2 ;;
esac

echo "== building host ICU tools"
(
    cd "$WORK/host"
    CC="${HOST_CC:-cc}" CXX="${HOST_CXX:-c++}" "$WORK/src/icu/source/configure" \
        --build="$HOST_BUILD" \
        --disable-tests --disable-samples --disable-extras \
        --enable-static --disable-shared
    make -j"$JOBS"
)

echo "== building target ICU for $TRIP"
(
    cd "$WORK/target"
    CC="$LLVM/$TRIP-clang" CXX="$LLVM/$TRIP-clang++" \
    AR="$LLVM/llvm-ar" RANLIB="$LLVM/llvm-ranlib" NM="$LLVM/llvm-nm" \
    "$WORK/src/icu/source/configure" \
        --build="$HOST_BUILD" \
        --host="$ICU_HOST" \
        --with-cross-build="$WORK/host" \
        --disable-tests --disable-samples --disable-extras \
        --enable-static --disable-shared \
        --libdir="$OUT_DIR/lib" --prefix="$OUT_DIR"
    make -j"$JOBS"
    make install
)

for f in include/unicode/ucurr.h lib/libicuuc.a lib/libicui18n.a lib/libicudata.a; do
    [ -f "$OUT_DIR/$f" ] || { echo "error: ICU archive missing: $OUT_DIR/$f" >&2; exit 1; }
done

{
    echo "ICU $VERSION"
    echo "arch: $ARCH"
    echo "target: $TRIP"
    echo "host: $ICU_HOST"
    echo "ndk: $NDK"
    echo "built: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
} > "$OUT_DIR/build-info.txt"
( cd "$OUT_DIR" && find include lib -type f -print0 | sort -z | xargs -0 -r sha256sum > SHA256SUMS )

echo "== staged $OUT_DIR"
ls -lh "$OUT_DIR/lib"
