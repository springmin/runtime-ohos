#!/bin/sh
# Measure HAP size and cold start for the static/dynamic JIT/AOT probes.
#
# Usage: RUNS=7 sh measure-hap.sh label=path.hap [label=path.hap ...]
# Each HAP is installed and cold-started RUNS times. Stale hilog lines are
# ignored by matching the new application PID; each run retries up to three
# times if the process or the RSA/TLS lines do not appear.
set -eu
HDC="${HDC:-hdc}"
BUNDLE="${BUNDLE:-mauidemo.dotnet.springmin.com}"
RUNS="${RUNS:-7}"
SETTLE="${SETTLE:-0.5}"
HDC_TIMEOUT="${HDC_TIMEOUT:-20}"
HDC_INSTALL_TIMEOUT="${HDC_INSTALL_TIMEOUT:-240}"
ATTEMPTS="${ATTEMPTS:-3}"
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

pidof_bundle() {
    timeout "$HDC_TIMEOUT" "$HDC" shell "pidof $BUNDLE" 2>/dev/null | tr -d '\r' | tr '\n' ' '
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
        timeout "$HDC_INSTALL_TIMEOUT" "$HDC" install -r "$hap" >/dev/null 2>&1 || true
        attempt=1
        run_ok=0
        while [ "$attempt" -le "$ATTEMPTS" ]; do
            timeout "$HDC_TIMEOUT" "$HDC" shell "bm clean -n $BUNDLE -d" >/dev/null 2>&1 || true
            timeout "$HDC_TIMEOUT" "$HDC" shell "bm clean -n $BUNDLE -c" >/dev/null 2>&1 || true
            timeout "$HDC_TIMEOUT" "$HDC" shell "aa force-stop $BUNDLE" >/dev/null 2>&1 || true
            timeout "$HDC_TIMEOUT" "$HDC" shell hilog -r >/dev/null 2>&1 || true
            sleep "$SETTLE"
            old_pids="$(pidof_bundle)"
            t0="$(now_ns)"
            timeout "$HDC_TIMEOUT" "$HDC" shell "aa start -a EntryAbility -b $BUNDLE" >/dev/null 2>&1 || true

            pid_list=""
            i=0
            while [ "$i" -lt 150 ]; do
                cur="$(pidof_bundle)"
                for p in $cur; do
                    case " $old_pids " in
                        *" $p "*) ;;
                        *) pid_list="$pid_list $p" ;;
                    esac
                done
                pid_list="$(printf '%s\n' $pid_list | tr ' ' '\n' | grep -v '^$' | sort -u | tr '\n' ' ')"
                [ -n "$pid_list" ] && break
                i=$((i + 1))
                sleep 0.1
            done
            if [ -z "$pid_list" ]; then
                echo "WARN: $label run $run attempt $attempt saw no new app PID" >&2
                attempt=$((attempt + 1))
                continue
            fi
            t1="$(now_ns)"
            start_ms=$(( (t1 - t0) / 1000000 ))
            pid_re="$(printf '%s\n' $pid_list | awk 'BEGIN{ORS="|"} {print}' | sed 's/|$//')"

            start_log=""
            i=0
            while [ "$i" -lt 100 ]; do
                start_log="$(timeout "$HDC_TIMEOUT" "$HDC" shell "hilog -x | grep 'dynamic-hap-probe managed start' | grep -E '($pid_re)' | tail -n 1" 2>/dev/null || true)"
                [ -n "$start_log" ] && break
                i=$((i + 1))
                sleep 0.1
            done
            if [ -z "$start_log" ]; then
                echo "WARN: $label run $run attempt $attempt missing managed-start line for pid $pid_list" >&2
                attempt=$((attempt + 1))
                continue
            fi

            rsa=FAIL; tls=FAIL
            rsa_seen=0; tls_seen=0
            i=0
            while [ "$i" -lt 150 ]; do
                log="$(timeout "$HDC_TIMEOUT" "$HDC" shell "hilog -x | grep -E 'dynamic-hap-probe (rsa|tls)=' | grep -E '($pid_re)' | tail -n 20" 2>/dev/null || true)"
                printf '%s\n' "$log" | grep -q 'rsa=' && rsa_seen=1
                printf '%s\n' "$log" | grep -q 'tls=' && tls_seen=1
                [ "$rsa_seen" = 1 ] && [ "$tls_seen" = 1 ] && break
                i=$((i + 1))
                sleep 0.4
            done
            printf '%s\n' "$log" | grep -q 'rsa=PASS' && rsa=PASS
            printf '%s\n' "$log" | grep -q 'tls=PASS' && tls=PASS
            if [ "$rsa" = PASS ] && [ "$tls" = PASS ]; then
                printf '%s\n' "$start_ms" >> "$starts"
                run_ok=1
                break
            fi
            echo "WARN: $label run $run attempt $attempt rsa=$rsa tls=$tls" >&2
            attempt=$((attempt + 1))
        done
        if [ "$run_ok" != 1 ]; then
            rsa_all=FAIL
            tls_all=FAIL
            echo "WARN: $label run $run failed" >&2
        fi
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
