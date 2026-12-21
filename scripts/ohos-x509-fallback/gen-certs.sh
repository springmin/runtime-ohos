#!/bin/sh
# Generates the local certificate fixtures used by the fallback matrix.
# Usage: gen-certs.sh <outdir>
set -eu
OUT="${1:?usage: $0 <outdir>}"
HERE="$(cd "$(dirname "$0")" && pwd -P)"
mkdir -p "$OUT"
q() { "$@" >/dev/null 2>&1; }

q openssl req -x509 -newkey rsa:2048 -nodes -keyout "$OUT/self.key" -out "$OUT/self.pem" -days 2 \
  -subj "/CN=self.matrix" -addext "basicConstraints=critical,CA:TRUE" -addext "subjectAltName=DNS:self.matrix"
q openssl req -x509 -newkey rsa:2048 -nodes -keyout "$OUT/root.key" -out "$OUT/root.pem" -days 2 \
  -subj "/CN=Matrix Root" -addext "basicConstraints=critical,CA:TRUE" \
  -addext "keyUsage=critical,keyCertSign,cRLSign"
q openssl req -x509 -newkey rsa:2048 -nodes -keyout "$OUT/other.key" -out "$OUT/other.pem" -days 2 \
  -subj "/CN=Other CA" -addext "basicConstraints=critical,CA:TRUE" \
  -addext "keyUsage=critical,keyCertSign,cRLSign"

q openssl req -newkey rsa:2048 -nodes -keyout "$OUT/leaf.key" -out "$OUT/leaf.csr" -subj "/CN=leaf.matrix"
printf '%s\n' "subjectAltName=DNS:leaf.matrix" "basicConstraints=CA:FALSE" \
  "keyUsage=digitalSignature,keyEncipherment" "extendedKeyUsage=serverAuth" > "$OUT/leaf.ext"
q openssl x509 -req -in "$OUT/leaf.csr" -CA "$OUT/root.pem" -CAkey "$OUT/root.key" -CAcreateserial \
  -out "$OUT/leaf.pem" -days 2 -extfile "$OUT/leaf.ext"

q openssl req -newkey rsa:2048 -nodes -keyout "$OUT/inter.key" -out "$OUT/inter.csr" \
  -subj "/CN=Matrix Intermediate"
printf '%s\n' "basicConstraints=critical,CA:TRUE,pathlen:0" \
  "keyUsage=critical,keyCertSign,cRLSign" > "$OUT/inter.ext"
q openssl x509 -req -in "$OUT/inter.csr" -CA "$OUT/root.pem" -CAkey "$OUT/root.key" -CAcreateserial \
  -out "$OUT/inter.pem" -days 2 -extfile "$OUT/inter.ext"

q openssl req -newkey rsa:2048 -nodes -keyout "$OUT/deep.key" -out "$OUT/deep.csr" -subj "/CN=deep.matrix"
printf '%s\n' "subjectAltName=DNS:deep.matrix" "basicConstraints=CA:FALSE" \
  "keyUsage=digitalSignature,keyEncipherment" "extendedKeyUsage=serverAuth" > "$OUT/deep.ext"
q openssl x509 -req -in "$OUT/deep.csr" -CA "$OUT/inter.pem" -CAkey "$OUT/inter.key" -CAcreateserial \
  -out "$OUT/deep.pem" -days 1 -extfile "$OUT/deep.ext"

# Static expired fixture (leaf 2020-2021) so generation works with any
# OpenSSL release, including ones lacking x509 -not_before/-not_after.
cp "$HERE/fixtures/expired-root.pem" "$OUT/expired-root.pem"
cp "$HERE/fixtures/expired-leaf.pem" "$OUT/expired-leaf.pem"
