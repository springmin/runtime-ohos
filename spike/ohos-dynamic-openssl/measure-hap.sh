#!/bin/sh
# Measure HAP size and cold start for the static/dynamic JIT/AOT probes.
#
# Usage: RUNS=7 sh measure-hap.sh label=path.hap [label=path.hap ...]
# Each HAP must be signed for the device and use the same bundle. Each HAP is
# cold-started RUNS times (clean data/cache + reinstall); the output is one row
# per HAP with min/median/max managed-start time and the RSA/TLS result
# (PASS only when every run passed).
set -eu
HDC="${HDC:-hdc}"
UDID="${UDID:-}"
BUNDLE="${BUNDLE:-mauidemo.dotnet.springmin.com}"
RUNS="${RUNS:-7}"
SETTLE="${SETTLE:-1.0}"
HDC_TIMEOUT="${HDC_TIMEOUT:-20}"
HDC_INSTALL_TIMEOUT="${HDC_INSTALL_TIMEOUT:-240}"
WORK_BASE="${TMPDIR:-/data/storage/el2/base/tmp/opencode}"
[ $# -gt 0 ] || { echo "usage: RUNS=7 sh measure-hap.sh label=path.hap [...]" >&2; exit 2; }
case "$RUNS" in ''|*[!0-9]*) echo "ERROR: RUNS must be a positive integer" >&2; exit 2;; esac
[ "$RUNS" -ge 1 ] || { echo "ERROR: RUNS must be >= 1" >&2; exit 2; }
[ -d "$WORK_BASE" ] || { echo "ERROR: work dir not found: $WORK_BASE" >&2; exit 1; }

now_ns() {
    python3 -c 'import time; print(time.monotonic_ns())'
}

median() {
    sort -n "$1" | awk '{a[NR]=$1} END {if (NR==0) {print ""} else if (NR%2) {print a[(NR+1)/2]} else {print int((a[NR/2]+a[NR/2+1])/2)}}'
}

echo "label,hap_bytes,libs_uncompressed,runs,start_min_ms,start_median_ms,start_max_ms,rsa,tls"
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
    starts="$(mktemp "$WORK_BASE/measure-starts.XXXXXX")"
    rsa_all=PASS
    tls_all=PASS
    run=1
    while [ "$run" -le "$RUNS" ]; do
        timeout "$HDC_TIMEOUT" "$HDC" shell bm clean -n "$BUNDLE" -d >/dev/null 2>&1 || true
        timeout "$HDC_TIMEOUT" "$HDC" shell bm clean -n "$BUNDLE" -c >/dev/null 2>&1 || true
        timeout "$HDC_TIMEOUT" "$HDC" shell aa force-stop "$BUNDLE" >/dev/null 2>&1 || true
        timeout "$HDC_INSTALL_TIMEOUT" "$HDC" install -r "$hap" >/dev/null
        clear=0
        while [ "$clear" -lt 3 ]; do
            timeout "$HDC_TIMEOUT" "$HDC" shell hilog -r >/dev/null 2>&1 || true
            sleep "$SETTLE"
            if ! timeout "$HDC_TIMEOUT" "$HDC" shell "hilog -x | grep -q 'dynamic-hap-probe managed start'" 2>/dev/null; then
                break
            fi
            clear=$((clear + 1))
        done
        if [ "$clear" -ge 3 ]; then
            echo "WARN: $label run $run hilog still has a managed-start line" >&2
        fi
        t0="$(now_ns)"
        timeout "$HDC_TIMEOUT" "$HDC" shell aa start -a EntryAbility -b "$BUNDLE" >/dev/null 2>&1 || true
        start_ms=""
        i=0
        while [ "$i" -lt 300 ]; do
            if timeout "$HDC_TIMEOUT" "$HDC" shell "hilog -x | grep -q 'dynamic-hap-probe managed start'" 2>/dev/null; then
                t1="$(now_ns)"
                start_ms=$(( (t1 - t0) / 1000000 ))
                break
            fi
            i=$((i + 1))
            sleep 0.2
        done
        if [ -z "$start_ms" ]; then
            echo "WARN: $label run $run did not reach managed start" >&2
            rsa_all=FAIL
            tls_all=FAIL
        else
            printf '%s\n' "$start_ms" >> "$starts"
        fi
        rsa=FAIL; tls=FAIL
        rsa_seen=0; tls_seen=0
        i=0
        while [ "$i" -lt 150 ]; do
            log="$(timeout "$HDC_TIMEOUT" "$HDC" shell "hilog -x | grep -E 'dynamic-hap-probe (rsa|tls)=' | tail -n 20" 2>/dev/null || true)"
            printf '%s\n' "$log" | grep -q 'rsa=' && rsa_seen=1
            printf '%s\n' "$log" | grep -q 'tls=' && tls_seen=1
            [ "$rsa_seen" = 1 ] && [ "$tls_seen" = 1 ] && break
            i=$((i + 1))
            sleep 0.4
        done
        printf '%s\n' "$log" | grep -q 'rsa=PASS' && rsa=PASS
        printf '%s\n' "$log" | grep -q 'tls=PASS' && tls=PASS
        [ "$rsa" = PASS ] || { rsa_all=FAIL; echo "WARN: $label run $run rsa=$rsa" >&2; }
        [ "$tls" = PASS ] || { tls_all=FAIL; echo "WARN: $label run $run tls=$tls" >&2; }
        run=$((run + 1))
    done
    if [ -s "$starts" ]; then
        min="$(sort -n "$starts" | head -1)"
        max="$(sort -n "$starts" | tail -1)"
        med="$(median "$starts")"
    else
        min=TIMEOUT; med=TIMEOUT; max=TIMEOUT
    fi
    rm -f "$starts"
    echo "$label,$size,$libs,$RUNS,$min,$med,$max,$rsa_all,$tls_all"
done
