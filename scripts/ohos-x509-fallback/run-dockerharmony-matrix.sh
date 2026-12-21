#!/usr/bin/env bash
# API 20/23/26 DockerHarmony X.509 fallback regression.
#
# Runs scripts/ohos-x509-fallback/container-cases.sh inside the arm64
# DockerHarmony images using the freshly built crypto shim and a test-only
# libnet_ssl.so exporting only the API 20 single-certificate symbol.
#
# Requires an arm64 Linux host with Docker (or podman), .NET 11 SDK, openssl,
# python3, curl and tar. Intended for the hosted ubuntu-24.04-arm job in
# shim-ohos-check.yml and for local reproduction.
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd -P)"
SHIM=""
FAKE_LIB=""
WORKLOAD_VERSION="${WORKLOAD_VERSION:-1.0.21}"
WORKLOAD_TAG="${WORKLOAD_TAG:-ci-openharmony-workload-12-r7}"
WORKLOAD_SHA256="${WORKLOAD_SHA256:-ebe45649905ff23240d157f0c763c5ab6ae483233523bd849eec4d6ed7334e06}"
MINIMAL_SDK_URL="${MINIMAL_SDK_URL:-https://github.com/springmin/runtime-ohos/releases/download/ci-minimal-sdk-12/dotnet-sdk-12.0.100-openharmony-arm64.tar.gz}"
MINIMAL_SDK_SHA256="${MINIMAL_SDK_SHA256:-}"
CONTAINER_RUNTIME="${CONTAINER_RUNTIME:-docker}"
DOTNET="${DOTNET:-dotnet}"
KEEP_WORK=0
WORK=""

usage() {
    sed -n '2,12p' "$0"
    echo "usage: $0 --shim <libSystem.Security.Cryptography.Native.OpenSsl.so> --fake-lib <libnet_ssl.so> [--keep-work]"
}

while [ $# -gt 0 ]; do
    case "$1" in
        --shim) SHIM="$2"; shift 2 ;;
        --fake-lib) FAKE_LIB="$2"; shift 2 ;;
        --keep-work) KEEP_WORK=1; shift ;;
        --workload-version) WORKLOAD_VERSION="$2"; shift 2 ;;
        --workload-tag) WORKLOAD_TAG="$2"; shift 2 ;;
        --workload-sha256) WORKLOAD_SHA256="$2"; shift 2 ;;
        --minimal-sdk-url) MINIMAL_SDK_URL="$2"; shift 2 ;;
        --minimal-sdk-sha256) MINIMAL_SDK_SHA256="$2"; shift 2 ;;
        -h|--help) usage; exit 0 ;;
        *) echo "unknown argument: $1" >&2; usage >&2; exit 2 ;;
    esac
done

[ -n "$SHIM" ] && [ -f "$SHIM" ] || { echo "ERROR: --shim is required" >&2; exit 2; }
[ -n "$FAKE_LIB" ] && [ -f "$FAKE_LIB" ] || { echo "ERROR: --fake-lib is required" >&2; exit 2; }
command -v "$CONTAINER_RUNTIME" >/dev/null || { echo "ERROR: container runtime '$CONTAINER_RUNTIME' not found" >&2; exit 1; }
command -v openssl >/dev/null || { echo "ERROR: openssl not found" >&2; exit 1; }
command -v python3 >/dev/null || { echo "ERROR: python3 not found" >&2; exit 1; }

# The tests only prove the opt-in backend is really compiled into the shim if
# its debug/error strings are present; fail early instead of passing through
# OpenSSL silently.
if ! grep -aq 'openharmony_x509:' "$SHIM"; then
    echo "ERROR: $SHIM does not contain the openharmony_x509 backend" >&2
    exit 1
fi

WORK="$(mktemp -d "${TMPDIR:-/tmp}/ohos-x509-fallback.XXXXXX")"
cleanup() {
    if [ "$KEEP_WORK" -eq 0 ] && [ -n "$WORK" ]; then rm -rf "$WORK"; fi
}
trap cleanup EXIT HUP INT TERM
mkdir -p "$WORK/probe-out" "$WORK/runtime" "$WORK/muxroot" "$WORK/fakenss"
export DOTNET_CLI_TELEMETRY_OPTOUT=1 DOTNET_NOLOGO=1

echo "== build managed probe"
# Run from the work directory so the runtime repo's global.json (SDK 12 preview)
# does not override the .NET 11 SDK used for this net11 probe.
( cd "$WORK" && "$DOTNET" publish "$HERE/probe/Probe.csproj" -c Release -o "$WORK/probe-out" --nologo >/dev/null )
cp "$WORK/probe-out/globprobe.dll" "$WORK/runtime/globprobe.dll"
cat > "$WORK/runtime/globprobe.runtimeconfig.json" <<'JSON'
{
  "runtimeOptions": {
    "tfm": "net12.0",
    "includedFrameworks": [
      { "name": "Microsoft.NETCore.App", "version": "12.0.0-dev" },
      { "name": "Microsoft.OpenHarmony", "version": "1.0.2" }
    ],
    "configProperties": {
      "System.GC.Concurrent": false,
      "System.GC.Server": false,
      "System.Reflection.Metadata.MetadataUpdater.IsSupported": false,
      "System.Runtime.Serialization.EnableUnsafeBinaryFormatterSerialization": false
    }
  }
}
JSON

echo "== generate certificate fixtures"
sh "$HERE/gen-certs.sh" "$WORK/certs"

echo "== download workload $WORKLOAD_VERSION/$WORKLOAD_TAG and minimal SDK"
curl -fsSL --retry 3 --connect-timeout 20 -o "$WORK/workload.tar.gz" \
    "https://github.com/springmin/ohos-workload/releases/download/${WORKLOAD_TAG}/openharmony-workload-${WORKLOAD_VERSION}.tar.gz"
echo "${WORKLOAD_SHA256}  $WORK/workload.tar.gz" | sha256sum -c -
tar -xzf "$WORK/workload.tar.gz" -C "$WORK"
curl -fsSL --retry 3 --connect-timeout 20 -o "$WORK/minimal-sdk.tar.gz" "$MINIMAL_SDK_URL"
if [ -n "$MINIMAL_SDK_SHA256" ]; then
    echo "${MINIMAL_SDK_SHA256}  $WORK/minimal-sdk.tar.gz" | sha256sum -c -
fi

echo "== extract runtime, ICU assets, muxer and fallback inputs"
python3 - "$WORK/openharmony-workload-${WORKLOAD_VERSION}" "$WORK" <<'PY'
import pathlib, sys, zipfile
bundle, base = map(pathlib.Path, sys.argv[1:3])
feed = bundle / 'feed'
def one(pat):
    matches = [p for p in feed.glob(pat) if not p.name.endswith('.symbols.nupkg')]
    assert len(matches) == 1, f'{pat}: {matches}'
    return matches[0]
sdk = one('Microsoft.OpenHarmony.Sdk.*.nupkg')
with zipfile.ZipFile(sdk) as z:
    names = z.namelist()
    for release, dest in [('OpenHarmony-v6.0.0.1-Release', 'icu72'), ('OpenHarmony-v6.1-Release', 'icu74')]:
        out = base / dest
        out.mkdir(parents=True, exist_ok=True)
        members = [n for n in names if n.startswith(f'icu/{release}/') and not n.endswith('/')]
        assert members, f'no ICU assets for {release}'
        for n in members:
            (out / pathlib.Path(n).name).write_bytes(z.read(n))
def extract(nupkg, *prefixes):
    with zipfile.ZipFile(nupkg) as z:
        for n in z.namelist():
            if n.endswith('/') or not any(n.startswith(p) for p in prefixes):
                continue
            (base / 'runtime' / pathlib.Path(n).name).write_bytes(z.read(n))
extract(one('Microsoft.NETCore.App.Runtime.openharmony-arm64.*.nupkg'),
        'runtimes/openharmony-arm64/lib/net12.0/',
        'runtimes/openharmony-arm64/native/')
extract(one('Microsoft.OpenHarmony.Runtime.26.0.openharmony-arm64.*.nupkg'),
        'runtimes/openharmony-arm64/lib/net12.0/')
PY
cp "$SHIM" "$WORK/runtime/libSystem.Security.Cryptography.Native.OpenSsl.so"
cp "$FAKE_LIB" "$WORK/fakenss/libnet_ssl.so"
tar -xzf "$WORK/minimal-sdk.tar.gz" -C "$WORK/muxroot"
muxer="$(find "$WORK/muxroot" -maxdepth 3 -type f -name dotnet | head -1)"
fxr="$(find "$WORK/muxroot" -type f -path '*/host/fxr/*/libhostfxr.so' | head -1)"
[ -n "$muxer" ] && [ -n "$fxr" ] || { echo "ERROR: minimal SDK muxer/hostfxr not found" >&2; exit 1; }
mkdir -p "$WORK/muxroot-clean/host/fxr/12.0.0-dev"
cp "$muxer" "$WORK/muxroot-clean/dotnet"
cp "$fxr" "$WORK/muxroot-clean/host/fxr/12.0.0-dev/libhostfxr.so"
chmod +x "$WORK/muxroot-clean/dotnet"

echo "== run API 20/23/26 DockerHarmony matrix"
while read -r api tag icu; do
    [ -n "$api" ] || continue
    echo "-- API $api (dockerharmony:$tag, $icu)"
    "$CONTAINER_RUNTIME" run --rm --network host --platform linux/arm64 \
        -v "$WORK/runtime:/work:ro" \
        -v "$WORK/certs:/certs:ro" \
        -v "$WORK/$icu:/icu:ro" \
        -v "$WORK/muxroot-clean:/muxroot:ro" \
        -v "$WORK/fakenss:/system/lib64/ndk:ro" \
        -v "$HERE/container-cases.sh:/container-cases.sh:ro" \
        "ghcr.io/hqzing/dockerharmony:${tag}" sh /container-cases.sh
    echo "-- API $api passed"
done <<'ROWS'
20 6.0 icu72
23 6.1 icu74
26 7.0 icu74
ROWS

echo "X.509 fallback matrix: PASSED"
