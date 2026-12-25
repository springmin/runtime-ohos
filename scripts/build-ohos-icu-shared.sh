#!/usr/bin/env bash
# Build OpenHarmony-style shared ICU libraries for openharmony-{arm64,x64}.
#
# Produces the device-style pair in <out>/openharmony:
#   libhmicuuc.z.so    (upstream libicuuc.so.74.2)
#   libhmicui18n.z.so  (upstream libicui18n.so.74.2)
# plus its runtime dependency libicudata.so.74 and libc++_shared.so.
# When patchelf is available the ELF SONAME/NEEDED entries are rewritten to
# match the OpenHarmony library names; otherwise compatibility symlinks are
# created so the unmodified NEEDED entries still resolve in the same directory.
#
# Data is built with --with-data-packaging=files so ICU_DATA/icudt74l.dat is used,
# matching OpenHarmony's external data asset. This is a feasibility helper for
# x64 userland probes; it does not replace the device-supplied ICU libraries.
set -euo pipefail

VERSION=74.2
OUT_DIR=""
SOURCE_TARBALL=""
NDK="${OHOS_NDK_HOME:-${OHOS_SDK_ROOT:-}}"
JOBS=""
ARCH=x64

usage() {
    sed -n '2,16p' "$0" | sed 's/^# \{0,1\}//'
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

[ -n "$OUT_DIR" ] || { echo "error: --out-dir is required" >&2; exit 2; }
[ -n "$NDK" ] || { echo "error: set --ndk or OHOS_NDK_HOME/OHOS_SDK_ROOT" >&2; exit 2; }
[ -d "$NDK/native/llvm/bin" ] || { echo "error: $NDK lacks native/llvm/bin" >&2; exit 2; }
case "$ARCH" in
    arm64) TRIP=aarch64-unknown-linux-ohos; ICU_HOST=aarch64-linux-gnu ;;
    x64) TRIP=x86_64-unknown-linux-ohos; ICU_HOST=x86_64-linux-musl ;;
    *) echo "error: --arch must be arm64 or x64" >&2; exit 2 ;;
esac
LLVM="$NDK/native/llvm/bin"
for tool in "$LLVM/$TRIP-clang" "$LLVM/$TRIP-clang++" "$LLVM/llvm-ar" "$LLVM/llvm-ranlib" "$LLVM/llvm-nm"; do
    [ -x "$tool" ] || { echo "error: missing $tool" >&2; exit 2; }
done
if [ -z "$JOBS" ]; then JOBS="$(getconf _NPROCESSORS_ONLN 2>/dev/null || echo 4)"; fi

WORK="$(mktemp -d "${TMPDIR:-/tmp}/ohos-icu-shared.XXXXXX")"
if [ -z "${OHOS_ICU_KEEP_WORK:-}" ]; then
    trap 'rm -rf "$WORK"' EXIT HUP INT TERM
else
    echo "== keeping work directory: $WORK"
fi
TARBALL="$SOURCE_TARBALL"
if [ -z "$TARBALL" ]; then
    TARBALL="$WORK/icu4c.tar.gz"
    URL="https://github.com/unicode-org/icu/releases/download/release-${VERSION//./-}/icu4c-${VERSION//./_}-src.tgz"
    curl -fsSL --retry 3 "$URL" -o "$TARBALL"
fi
[ -f "$TARBALL" ] || { echo "error: source tarball missing: $TARBALL" >&2; exit 1; }
case "$VERSION" in
    74.2) EXPECTED=68db082212a96d6f53e35d60f47d38b962e9f9d207a74cfac78029ae8ff5e08c ;;
    *) EXPECTED="" ;;
esac
if [ -n "$EXPECTED" ]; then
    GOT="$(sha256sum "$TARBALL" | cut -d' ' -f1)"
    [ "$GOT" = "$EXPECTED" ] || { echo "error: ICU $VERSION sha256 mismatch: $GOT" >&2; exit 1; }
fi
mkdir -p "$WORK/src" "$WORK/host" "$WORK/target" "$OUT_DIR"
[ -f "$WORK/src/icu/source/configure" ] || tar xzf "$TARBALL" -C "$WORK/src"
[ -f "$WORK/src/icu/source/configure" ] || { echo "error: ICU configure missing" >&2; exit 1; }

HOST_ARCH="$(uname -m 2>/dev/null || echo x86_64)"
case "$HOST_ARCH" in
    aarch64|arm64) HOST_BUILD=aarch64-linux-gnu ;;
    x86_64|amd64) HOST_BUILD=x86_64-linux-gnu ;;
    *) echo "error: unsupported host arch $HOST_ARCH" >&2; exit 2 ;;
esac

echo "== building host ICU tools"
(
    cd "$WORK/host"
    CC="${HOST_CC:-cc}" CXX="${HOST_CXX:-c++}" "$WORK/src/icu/source/configure" \
        --build="$HOST_BUILD" --disable-tests --disable-samples --disable-extras \
        --enable-static --disable-shared
    make -j"$JOBS"
)

echo "== building shared target ICU for $TRIP"
(
    cd "$WORK/target"
    CC="$LLVM/$TRIP-clang" CXX="$LLVM/$TRIP-clang++" \
    AR="$LLVM/llvm-ar" RANLIB="$LLVM/llvm-ranlib" NM="$LLVM/llvm-nm" \
    "$WORK/src/icu/source/configure" \
        --build="$HOST_BUILD" --host="$ICU_HOST" --with-cross-build="$WORK/host" \
        --disable-tests --disable-samples --disable-extras \
        --enable-shared --disable-static --with-data-packaging=files \
        --libdir="$OUT_DIR/lib" --prefix="$OUT_DIR"
    make -j"$JOBS"
)

LIBDIR=""
for candidate in "$WORK/target/lib" "$OUT_DIR/lib"; do
    if [ -f "$candidate/libicuuc.so.${VERSION}" ] || [ -f "$candidate/libicuuc.so.${VERSION%.*}" ]; then
        LIBDIR="$candidate"
        break
    fi
done
[ -n "$LIBDIR" ] || { echo "error: ICU shared libs not found in target build" >&2; exit 1; }
MAJOR="${VERSION%%.*}"
UC="$(ls "$LIBDIR"/libicuuc.so.${VERSION}* 2>/dev/null | head -1 || true)"
I18N="$(ls "$LIBDIR"/libicui18n.so.${VERSION}* 2>/dev/null | head -1 || true)"
[ -n "$UC" ] && [ -n "$I18N" ] || { echo "error: ICU shared libs missing under $LIBDIR" >&2; exit 1; }

OH="$OUT_DIR/openharmony"
rm -rf "$OH"; mkdir -p "$OH"
cp -f "$UC" "$OH/libhmicuuc.z.so"
cp -f "$I18N" "$OH/libhmicui18n.z.so"
DATA=""
for candidate in "$LIBDIR"/libicudata.so.${VERSION}* "$WORK/target/stubdata"/libicudata.so.${VERSION}*; do
    if [ -f "$candidate" ]; then DATA="$candidate"; break; fi
done
if [ -z "$DATA" ]; then
    DATA="$(find "$WORK/target" -maxdepth 3 -name "libicudata.so.${VERSION}*" -type f | head -1 || true)"
fi
[ -n "$DATA" ] || { echo "error: libicudata.so.${VERSION} stub not found under $WORK/target" >&2; exit 1; }
cp -fL "$DATA" "$OH/libicudata.so.${MAJOR}"
TRIPLE_DIR="${TRIP/-unknown-linux-ohos/-linux-ohos}"
CXX_SHARED=""
for candidate in \
    "$NDK/native/llvm/lib/$TRIPLE_DIR/libc++_shared.so" \
    "$NDK/native/llvm/lib/$TRIPLE_DIR/c++/libc++_shared.so"; do
    if [ -f "$candidate" ]; then CXX_SHARED="$candidate"; break; fi
done
if [ -z "$CXX_SHARED" ]; then
    CXX_SHARED="$(find "$NDK/native/llvm/lib" -maxdepth 3 -name libc++_shared.so | head -1 || true)"
fi
if [ -n "$CXX_SHARED" ] && [ -f "$CXX_SHARED" ]; then
    cp -fL "$CXX_SHARED" "$OH/libc++_shared.so"
else
    echo "WARN: libc++_shared.so not found under $NDK/native/llvm/lib" >&2
fi

if command -v patchelf >/dev/null 2>&1; then
    echo "== patching ELF SONAME/NEEDED with patchelf"
    patchelf --set-soname libhmicuuc.z.so "$OH/libhmicuuc.z.so"
    patchelf --set-soname libhmicui18n.z.so "$OH/libhmicui18n.z.so"
    patchelf --replace-needed "libicuuc.so.${MAJOR}" libhmicuuc.z.so "$OH/libhmicui18n.z.so"
    # The data library keeps its standard SONAME; expose it alongside the hmi pair.
    :
else
    echo "WARN: patchelf not found; keeping upstream SONAMEs with compatibility symlinks" >&2
    ln -sf libhmicuuc.z.so "$OH/libicuuc.so.${MAJOR}"
    ln -sf libhmicui18n.z.so "$OH/libicui18n.so.${MAJOR}"
fi

{
    echo "ICU $VERSION"
    echo "arch: $ARCH"
    echo "target: $TRIP"
    echo "host: $ICU_HOST"
    echo "data packaging: files"
    echo "patched: $(command -v patchelf >/dev/null 2>&1 && echo yes || echo no)"
    echo "built: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
} > "$OUT_DIR/build-info.txt"
( cd "$OH" && sha256sum * > SHA256SUMS )
echo "== staged $OH"
ls -lh "$OH"
