#!/bin/sh
# Runs the API 20/23 managed X.509 fallback cases inside a DockerHarmony
# container with the fake single-cert libnet_ssl.so mounted at
# /system/lib64/ndk/libnet_ssl.so. Paths: /work runtime, /muxroot muxer,
# /certs fixtures, /icu band-matched ICU.
set -u
export DOTNET_OPENHARMONY_X509_BACKEND=openharmony
export DOTNET_OPENHARMONY_X509_DEBUG=1
export DOTNET_ROOT=/work
export LD_LIBRARY_PATH=/work
export ICU_DATA=/icu
mkdir -p /lib64 2>/dev/null || true
cp /icu/libhmi*.z.so /lib64/ 2>/dev/null || true

run_case() {
    name="$1"; expect_ok="$2"; expect_status="$3"; expect_debug="$4"; shift 4
    out="$("$@" 2>&1)"
    rc=$?
    printf '%s\n' "$out"
    ok="$(printf '%s\n' "$out" | sed -n 's/.* ok=\([^ ]*\).*/\1/p' | tail -1)"
    status="$(printf '%s\n' "$out" | sed -n 's/.* status=\[\(.*\)\].*/\1/p' | tail -1)"
    if [ "$ok" != "$expect_ok" ] || [ "$status" != "$expect_status" ]; then
        echo "FAIL $name ok=$ok status=[$status] expected ok=$expect_ok status=[$expect_status] rc=$rc"
        exit 1
    fi
    if [ -n "$expect_debug" ] && ! printf '%s\n' "$out" | grep -Fq "$expect_debug"; then
        echo "FAIL $name missing debug '$expect_debug'"
        exit 1
    fi
    if printf '%s\n' "$out" | grep -Fq 'openharmony_x509: sorted rc='; then
        echo "FAIL $name unexpectedly called the sorted-chain API"
        exit 1
    fi
    echo "CASE $name ok=$ok status=[$status]"
}

run_case self True '' 'openharmony_x509: rc=0 definitive=0' \
    /muxroot/dotnet /work/globprobe.dll managed /certs/self.pem /certs/self.pem
run_case direct True '' 'openharmony_x509: rc=0 definitive=0' \
    /muxroot/dotnet /work/globprobe.dll managed /certs/leaf.pem /certs/root.pem
run_case multilevel True '' 'intermediates present; falling back to OpenSSL' \
    /muxroot/dotnet /work/globprobe.dll managed /certs/deep.pem /certs/root.pem /certs/inter.pem
run_case untrusted False PartialChain 'no single trust anchor in the store; falling back to OpenSSL' \
    /muxroot/dotnet /work/globprobe.dll managed /certs/leaf.pem /certs/other.pem
run_case expired False NotTimeValid 'openharmony_x509: rc=2305010 definitive=1' \
    env FAKE_NET_SSL_RC=2305010 /muxroot/dotnet /work/globprobe.dll managed /certs/expired-leaf.pem /certs/expired-root.pem
