#!/bin/sh
# Measure HAP size and cold start for the static/dynamic JIT/AOT probes.
#
# Usage: sh measure-hap.sh label=path.hap [label=path.hap ...]
# Each HAP must be signed for the device and use the same bundle. Installs and
# starts each one, waits for the managed host and the RSA/TLS probe, and prints
# a CSV row: label,hap_bytes,libs_uncompressed,managed_start_ms,rsa,tls
set -eu
HDC="${HDC:-hdc}"
UDID="${UDID:-}"
BUNDLE="${BUNDLE:-mauidemo.dotnet.springmin.com}"
[ $# -gt 0 ] || { echo "usage: sh measure-hap.sh label=path.hap [...]" >&2; exit 2; }

echo "label,hap_bytes,libs_uncompressed,managed_start_ms,rsa,tls"
for pair in "$@"; do
    label="${pair%%=*}"
    hap="${pair#*=}"
    [ -f "$hap" ] || { echo "ERROR: missing $hap" >&2; exit 1; }
    size="$(stat -c '%s' "$hap")"
    libs="$(python3 - "$hap" <<'PY'
import sys, zipfile
z = zipfile.ZipFile(sys.argv[1])
print(sum(i.file_size for i in z.infolist() if i.filename.startswith('libs/')))
PY
)"
    "$HDC" shell bm clean -n "$BUNDLE" -d >/dev/null 2>&1 || true
    "$HDC" shell bm clean -n "$BUNDLE" -c >/dev/null 2>&1 || true
    "$HDC" shell aa force-stop "$BUNDLE" >/dev/null 2>&1 || true
    "$HDC" install -r "$hap" >/dev/null
    "$HDC" shell hilog -r >/dev/null 2>&1 || true
    t0="$(date +%s%N)"
    "$HDC" shell aa start -a EntryAbility -b "$BUNDLE" >/dev/null 2>&1 || true
    start_ms=""
    i=0
    while [ "$i" -lt 300 ]; do
        if "$HDC" shell hilog -x 2>/dev/null | grep -q 'dynamic-hap-probe managed start'; then
            t1="$(date +%s%N)"
            start_ms=$(( (t1 - t0) / 1000000 ))
            break
        fi
        i=$((i + 1))
        sleep 0.2
    done
    rsa=FAIL; tls=FAIL
    i=0
    while [ "$i" -lt 150 ]; do
        log="$("$HDC" shell hilog -x 2>/dev/null | grep -E 'dynamic-hap-probe (rsa|tls)=' || true)"
        printf '%s\n' "$log" | grep -q 'rsa=PASS' && rsa=PASS
        printf '%s\n' "$log" | grep -q 'tls=PASS' && tls=PASS
        [ "$rsa" = PASS ] && [ "$tls" = PASS ] && break
        i=$((i + 1))
        sleep 0.4
    done
    echo "$label,$size,$libs,${start_ms:-TIMEOUT},$rsa,$tls"
done
