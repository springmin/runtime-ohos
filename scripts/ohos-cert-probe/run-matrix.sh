#!/usr/bin/env bash
# X.509 backend matrix: OpenSSL vs the opt-in OpenHarmony NDK backend.
#
# Usage:
#   run-matrix.sh [--dotnet-root DIR]
#
# Requires: a .NET root whose crypto shim contains the openharmony_x509 backend, the
# SDK (for `dotnet run`), and the openssl CLI. The script fails if the shim
# lacks the backend, so it cannot silently pass on an older release.
set -euo pipefail

ROOT="${DOTNET_ROOT:-/storage/Users/currentUser/dotnet-11.0.101-r8}"
SDK_ROOT="$ROOT"
HERE="$(cd "$(dirname "$0")" && pwd -P)"

while [ $# -gt 0 ]; do
    case "$1" in
        --dotnet-root) ROOT="$2"; shift 2 ;;
        --sdk-root) SDK_ROOT="$2"; shift 2 ;;
        *) echo "unknown argument: $1" >&2; exit 2 ;;
    esac
done

export DOTNET_ROOT="$SDK_ROOT"
export PATH="$SDK_ROOT:$PATH"
export DOTNET_SYSTEM_GLOBALIZATION_INVARIANT=1
export DOTNET_CLI_TELEMETRY_OPTOUT=1
export DOTNET_NOLOGO=1

SHIM="$(find "$ROOT/shared/Microsoft.NETCore.App" -name libSystem.Security.Cryptography.Native.OpenSsl.so 2>/dev/null | sort -V | tail -1)"
[ -n "$SHIM" ] || { echo "ERROR: crypto shim not found under $ROOT" >&2; exit 1; }
if [ "$(strings "$SHIM" | grep -c "openharmony_x509:")" -eq 0 ]; then
    echo "ERROR: $SHIM does not contain the openharmony_x509 backend" >&2
    echo "       build/install a 12.0 shim first" >&2
    exit 1
fi

WORK="$(mktemp -d "${TMPDIR:-/tmp}/openharmony-x509-matrix.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT HUP INT TERM
cd "$WORK"

say() { printf '%s\n' "$*"; }
fail() { echo "FAIL: $*" >&2; exit 1; }

# ---- certificates -----------------------------------------------------------
openssl req -x509 -newkey rsa:2048 -nodes -keyout self.key -out self.pem -days 2 \
    -subj "/CN=self.matrix" -addext "basicConstraints=critical,CA:TRUE" \
    -addext "subjectAltName=DNS:self.matrix" >/dev/null 2>&1

openssl req -x509 -newkey rsa:2048 -nodes -keyout ca.key -out ca.pem -days 2 \
    -subj "/CN=Matrix CA" -addext "basicConstraints=critical,CA:TRUE" \
    -addext "keyUsage=critical,keyCertSign,cRLSign" >/dev/null 2>&1

openssl req -x509 -newkey rsa:2048 -nodes -keyout other.key -out other.pem -days 2 \
    -subj "/CN=Other CA" -addext "basicConstraints=critical,CA:TRUE" \
    -addext "keyUsage=critical,keyCertSign,cRLSign" >/dev/null 2>&1

openssl req -newkey rsa:2048 -nodes -keyout leaf.key -out leaf.csr \
    -subj "/CN=leaf.matrix" >/dev/null 2>&1
printf '%s\n' "subjectAltName=DNS:leaf.matrix" "basicConstraints=CA:FALSE" \
    "keyUsage=digitalSignature,keyEncipherment" "extendedKeyUsage=serverAuth" > leaf.ext
openssl x509 -req -in leaf.csr -CA ca.pem -CAkey ca.key -CAcreateserial \
    -out leaf.pem -days 2 -extfile leaf.ext >/dev/null 2>&1
openssl x509 -req -in leaf.csr -CA ca.pem -CAkey ca.key -CAcreateserial \
    -out expired.pem -not_before 20200101000000Z -not_after 20210101000000Z \
    -extfile leaf.ext >/dev/null 2>&1
openssl x509 -req -in leaf.csr -CA ca.pem -CAkey ca.key -CAcreateserial \
    -out future.pem -not_before 20300101000000Z -not_after 20310101000000Z \
    -extfile leaf.ext >/dev/null 2>&1

# Three-level chain: root -> intermediate -> leaf.
openssl req -x509 -newkey rsa:2048 -nodes -keyout root.key -out root.pem -days 2 \
    -subj "/CN=Matrix Root" -addext "basicConstraints=critical,CA:TRUE" \
    -addext "keyUsage=critical,keyCertSign,cRLSign" >/dev/null 2>&1
openssl req -newkey rsa:2048 -nodes -keyout inter.key -out inter.csr \
    -subj "/CN=Matrix Intermediate" >/dev/null 2>&1
printf '%s\n' "basicConstraints=critical,CA:TRUE,pathlen:0" \
    "keyUsage=critical,keyCertSign,cRLSign" > inter.ext
openssl x509 -req -in inter.csr -CA root.pem -CAkey root.key -CAcreateserial \
    -out inter.pem -days 2 -extfile inter.ext >/dev/null 2>&1
openssl req -newkey rsa:2048 -nodes -keyout deep.key -out deep.csr \
    -subj "/CN=deep.matrix" >/dev/null 2>&1
printf '%s\n' "subjectAltName=DNS:deep.matrix" "basicConstraints=CA:FALSE" \
    "keyUsage=digitalSignature,keyEncipherment" "extendedKeyUsage=serverAuth" > deep.ext
openssl x509 -req -in deep.csr -CA inter.pem -CAkey inter.key -CAcreateserial \
    -out deep.pem -days 1 -extfile deep.ext >/dev/null 2>&1

say "certificates: OK"

# ---- cases ------------------------------------------------------------------
# name | leaf | ca | extra | expected ok
CASES='self|self.pem|self.pem||True
direct|leaf.pem|ca.pem||True
untrusted|leaf.pem|other.pem||False
expired|expired.pem|ca.pem||False
future|future.pem|ca.pem||False
multilevel|deep.pem|root.pem|inter.pem|True'

run_case() {
    backend="$1"; leaf="$2"; ca="$3"; extra="$4"
    if [ -n "$extra" ]; then
        DOTNET_ROOT="$ROOT" DOTNET_OPENHARMONY_X509_BACKEND="$backend" \
            "$DOTNET" "$PROBE" managed "$leaf" "$ca" "$extra" 2>&1
    else
        DOTNET_ROOT="$ROOT" DOTNET_OPENHARMONY_X509_BACKEND="$backend" \
            "$DOTNET" "$PROBE" managed "$leaf" "$ca" 2>&1
    fi
}

dotnet build "$HERE/ohos-cert-probe.csproj" -c Release >/dev/null
PROBE="$HERE/bin/Release/net11.0/ohos-cert-probe.dll"
[ -f "$PROBE" ] || { echo "ERROR: probe build output not found: $PROBE" >&2; exit 1; }
DOTNET="$ROOT/dotnet"
[ -x "$DOTNET" ] || DOTNET="$(command -v dotnet)"

failed=0
while IFS='|' read -r name leaf ca extra expected; do
    [ -n "$name" ] || continue
    say "== $name (expected ok=$expected)"

    openssl_out="$(run_case openssl "$leaf" "$ca" "$extra" || true)"
    openharmony_out="$(run_case openharmony "$leaf" "$ca" "$extra" || true)"
    printf '  %s\n' "$openssl_out"
    printf '  %s\n' "$openharmony_out"

    openssl_ok="$(printf '%s' "$openssl_out" | sed -n 's/.* ok=\([^ ]*\).*/\1/p' | tail -1)"
    openharmony_ok="$(printf '%s' "$openharmony_out" | sed -n 's/.* ok=\([^ ]*\).*/\1/p' | tail -1)"
    [ "$openssl_ok" = "$expected" ] || { echo "FAIL: openssl $name ok=$openssl_ok expected=$expected" >&2; exit 1; }
    [ "$openharmony_ok" = "$expected" ] || { echo "FAIL: openharmony $name ok=$openharmony_ok expected=$expected" >&2; exit 1; }

    openssl_status="$(printf '%s' "$openssl_out" | sed -n 's/.* status=\[\(.*\)\].*/\1/p' | tail -1)"
    openharmony_status="$(printf '%s' "$openharmony_out" | sed -n 's/.* status=\[\(.*\)\].*/\1/p' | tail -1)"
    [ "$openssl_status" = "$openharmony_status" ] || {
        echo "FAIL: $name status differs: openssl=[$openssl_status] openharmony=[$openharmony_status]" >&2
        exit 1
    }
done < <(printf '%s\n' "$CASES")

say "== TLS"
DOTNET_ROOT="$ROOT" DOTNET_OPENHARMONY_X509_BACKEND=openharmony \
    "$DOTNET" "$PROBE" tls api.github.com \
    | sed 's/^/  /' || failed=1

if [ "$failed" -ne 0 ]; then
    say "X.509 matrix: FAILED"
    exit 1
fi
say "X.509 matrix: PASSED"
