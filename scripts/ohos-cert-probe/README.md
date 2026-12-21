# OpenHarmony certificate NDK probe

Feasibility probe for the OpenHarmony/HarmonyOS NetworkKit NDK certificate
APIs, called from .NET via `NativeLibrary`/P/Invoke.

## Modes

- `single <cert> [ca]` — direct `OH_NetStack_CertVerification` call.
- `chain <host> <leaf> <intermediate> [root...]` — API 26 sorted chain.
- `managed <leaf> <ca> [intermediate]` — `X509Chain` with `CustomRootTrust`,
  exercising `DOTNET_OPENHARMONY_X509_BACKEND=openharmony` (or OpenSSL for any other
  value).
- `tls <host>` — `SslStream` handshake, protocol and subject.

`run-matrix.sh` generates a local certificate set and compares the OpenSSL and
OpenHarmony backends for self-signed, direct-root, untrusted, expired,
not-yet-valid and three-level-chain cases, then runs a public TLS 1.3
handshake. It refuses to run unless the shim contains the `openharmony_x509` backend.

## APIs

- `OH_NetStack_CertVerification` (`libnet_ssl.so`, since API 11) — verify a
  certificate against a CA blob or the system preset CA.
- `OH_NetStack_CreateAndVerifySortedCertChain` (since API 26) — sort a
  certificate array, validate the chain against the system preset CA and check
  the hostname.
- `OH_NetStack_FreeCertChain` — release the sorted chain.

The library is loaded from `/system/lib64/ndk/libnet_ssl.so` so the probe also
works from a shell-launched `dotnet`; a HAP can use
`DllImport("libnet_ssl.so")`.

## Run

```sh
export DOTNET_ROOT=/storage/Users/currentUser/dotnet-11.0.101-r8
export PATH="$DOTNET_ROOT:$PATH"
export DOTNET_SYSTEM_GLOBALIZATION_INVARIANT=1

# Self-signed certificate and its own CA
openssl req -x509 -newkey rsa:2048 -nodes -keyout key.pem -out self.pem \
  -days 1 -subj "/CN=ohos-cert-probe"
dotnet run -c Release -- single self.pem self.pem

# A real chain (leaf, intermediate, root) and hostname
openssl s_client -connect api.github.com:443 -servername api.github.com \
  -showcerts </dev/null 2>/dev/null > sclient.txt
python3 - <<'PY'
import re
s = open('sclient.txt').read()
for i, c in enumerate(re.findall(r'-----BEGIN CERTIFICATE-----.*?-----END CERTIFICATE-----', s, re.S)):
    open(f'chain{i}.pem', 'w').write(c + '\n')
PY
dotnet run -c Release -- chain api.github.com chain0.pem chain1.pem chain2.pem
```

## Measured (2026-12-11, API 26 device)

| Call | Result |
| --- | --- |
| `single self.pem self.pem` | `rc=0 OK` |
| `chain api.github.com` (leaf + intermediate + root) | `rc=0 sorted=3` |
| `single leaf.pem intermediate.pem` | `rc=2305002 issuer missing` |
| random blob | `rc=2305069` (decode failure) |

The basic `CertVerification` API expects a certificate whose issuer is the
provided CA (or the system store); it does not build a multi-level chain and a
blob must contain exactly one certificate (a multi-cert blob crashes the
current platform parser). The `CreateAndVerifySortedCertChain` API does build
the chain, and validated the GitHub chain with the hostname.

## What this proves

- The NetworkKit NDK is present and app-facing (`/system/lib64/ndk/libnet_ssl.so`).
- .NET can call it directly; a native X.509 chain-validation backend is
  feasible without OpenSSL.
- It does **not** provide a raw TLS stream: `libnet_ssl.so` is certificate
  verification only. `libnet_http.so` is an HTTP client (HTTP/1.1/2/3, custom
  CA/client certificate); the raw TLS socket is the ArkTS `@ohos.net.socket`
  `TLSSocket`, not an NDK API.

## Managed backend

The shim implements a narrow opt-in backend:

```sh
DOTNET_OPENHARMONY_X509_BACKEND=openharmony
```

On API 20/23 (no `OH_NetStack_CreateAndVerifySortedCertChain` symbol) it only
handles a leaf plus one trust anchor already in the `X509_STORE` (system or
custom root), with no untrusted intermediates. On API 26+ it also accepts
`ExtraStore` intermediates, passes the leaf first followed by one-certificate
intermediate blobs to the sorted-chain API with the single custom root as
`caCert`, and maps definitive platform errors (expired, revoked, invalid CA,
signature) to `X509ChainStatus`. It falls back to OpenSSL for unsupported
shapes, multiple ambiguous system-store anchors, and public TLS chains whose
system trust store cannot be reduced to one signer. See
`docs/plans/2026-12-11-ohos-x509-api20-optin-plan.md` and the
`2026-12-21` section for the validated API 26 matrix.

See `docs/plans/2026-12-11-ohos-x509-tls-kit-feasibility.md` for the full
assessment.
