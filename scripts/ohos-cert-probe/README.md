# OHOS certificate NDK probe

Feasibility probe for the OpenHarmony/HarmonyOS NetworkKit NDK certificate
APIs, called from .NET via `NativeLibrary`/P/Invoke.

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
provided CA (or the system store); it does not build a multi-level chain. The
`CreateAndVerifySortedCertChain` API does, and validated the GitHub chain with
the hostname.

## What this proves

- The NetworkKit NDK is present and app-facing (`/system/lib64/ndk/libnet_ssl.so`).
- .NET can call it directly; a native X.509 chain-validation backend is
  feasible without OpenSSL.
- It does **not** provide a raw TLS stream: `libnet_ssl.so` is certificate
  verification only. `libnet_http.so` is an HTTP client (HTTP/1.1/2/3, custom
  CA/client certificate); the raw TLS socket is the ArkTS `@ohos.net.socket`
  `TLSSocket`, not an NDK API.

See `docs/plans/2026-12-11-ohos-x509-tls-kit-feasibility.md` for the full
assessment.
