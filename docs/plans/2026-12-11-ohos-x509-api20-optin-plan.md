# Native X.509 opt-in on API 20 (`OH_NetStack_CertVerification`)


> **Status (2026-12-11):** the X.509/PAL implementation was moved to
> `release/ohos-11.0.2` (runtime) and `release/ohos-11.0.102` (SDK). This
> branch keeps only the 3.5.10/PIC security baseline; the feature work is
> archived at tag `archive/ohos-12.0-x509-pal-20261211`.

**Date:** 2026-12-11
**Scope:** OpenHarmony 6.0 / API 20; opt-in only, default stays OpenSSL.
**Related:** `2026-12-11-ohos-x509-tls-kit-feasibility.md`,
`2026-12-11-ohos-runtime-tls-longterm-plan.md`.

## 1. What the API actually supports on API 20

Measured on the API 26 device (the API 20 variant has the same `@since 11`
entry point; the limitations are in the API, not the device):

| Input | Result |
| --- | --- |
| self-signed cert + itself as CA | `rc=0 OK` |
| leaf directly issued by the provided CA | works only when the CA is the direct issuer |
| leaf + intermediate as one PEM blob | **SIGSEGV** (rc=139) |
| intermediate + root as one CA blob | **SIGSEGV** (rc=139) |
| leaf as cert + intermediate as CA | `rc=2305002 issuer missing` |
| leaf as cert + root as CA (public chain) | `rc=2305020` |
| random blob | `rc=2305069` (decode failure) |

Conclusions:

- `OH_NetStack_CertVerification` takes **one certificate per blob**. Do not
  concatenate PEM/DER certificates: the current implementation crashes instead
  of returning an error.
- It does **not build a multi-level chain**. A public leaf→intermediate→root
  chain cannot be validated with this API alone.
- It is usable for **self-signed** and **direct-root** certificates, including
  a custom root trust anchor.

The sorted-chain API (`OH_NetStack_CreateAndVerifySortedCertChain`, API 26)
is the correct API for public chains; it is deferred with the 7.0 axis.

## 2. Opt-in scope

Use the native backend only when **all** of these are true:

1. `DOTNET_OPENHARMONY_X509_BACKEND=ohos` is set (default `openssl`).
2. The chain presented to `X509Chain.Build` is **length 1** (leaf == trust
   anchor, or a leaf directly issued by the selected CA).
3. The trust anchor is either the system store (`caCert = NULL`) or a single
   custom root from `X509ChainPolicy.CustomTrustStore` (one blob).
4. The certificate is self-signed or its issuer is that single CA.

Otherwise **fall back to OpenSSL** before making any trust decision (the chain
shape is unsupported, not untrusted).

If the OH API returns expired/untrusted/revoked/invalid, **surface the error**;
do not fall back to OpenSSL (that would bypass the platform decision).

## 3. Integration design

- Native shim: `libSystem.Security.Cryptography.Native.OpenSsl.so`,
  `pal_x509.c` `CryptoNative_X509VerifyCert` path.
- Add an `ohos_x509.c` module under `TARGET_OPENHARMONY`:
  - `dlopen("libnet_ssl.so", RTLD_NOW | RTLD_LOCAL)`, `dlsym`
    `OH_NetStack_CertVerification`;
  - verify `dladdr().dli_fname` is under `/system/`; refuse a relative or
    app-local path (CWE-427);
  - serialize exactly one `X509` as PEM (or DER) into a `NetStack_CertBlob`;
  - pass the custom root as the second blob, or `NULL` for the system store;
  - map `23050xx`/`X509_V_ERR_*` to `X509_V_ERR_*` for `X509ChainStatus`.
- Chain inspection:
  - use the `X509_STORE_CTX` chain length; if > 1, return "unsupported" and
    let the OpenSSL path run;
  - custom trust store with more than one root: unsupported → fallback;
  - `ExtraStore` intermediates: unsupported → fallback.
- Build flag: `FEATURE_OHOS_X509` (compile-in), runtime env selects; if the
  library/symbol is missing, fall back to OpenSSL.
- No managed changes: `X509Chain`, `X509Certificate2` and `SslStream` APIs stay
  unchanged. `SslStream` hostname/TLS still uses OpenSSL.

## 4. Fallback semantics

| Situation | Behavior |
| --- | --- |
| Env not set | OpenSSL |
| `libnet_ssl.so`/symbol missing | OpenSSL (log once) |
| Chain length > 1 | OpenSSL |
| Multiple custom roots / ExtraStore | OpenSSL |
| Single cert, direct root/system store | OH API; map result |
| OH says expired/untrusted/revoked | **fail** with that status; no fallback |
| Multi-cert blob would be needed | never pass it; fallback |

The fallback is only for **unsupported input shapes**, never for a negative
trust result.

## 5. Test matrix

1. Self-signed cert with itself as CA → OH path, success.
2. Leaf directly issued by a custom root → OH path, success.
3. Leaf directly issued by a system-trusted root → OH path, success if
   available.
4. Public leaf→intermediate→root → OH path skipped, OpenSSL result unchanged.
5. Expired / not-yet-valid / untrusted / revoked direct cert → OH error mapped
   to the same `X509ChainStatus`.
6. Multiple custom roots / ExtraStore → fallback.
7. Multi-cert blob regression: assert the shim never concatenates certs.
8. Loader: missing library, wrong path, app-local hijack attempt → fallback or
   fail closed, no crash.
9. API 20 device: shell `dotnet exec` and HAP console test.
10. Compare OH vs OpenSSL for the supported subset; document differences.

## 6. Rollout

- **11.0.2:** opt-in only, default OpenSSL; document the API 20 limitation.
- **12.0 / post-port:** keep the opt-in; when the API 26 sorted-chain backend
  is available, extend to public chains (7.0 axis is deferred).
- Do not claim a full X.509 replacement on API 20; the public-chain path stays
  OpenSSL until API 26.

## 7. Recommendation

The API 20 opt-in is a **narrow hardening/experiment**, not a path to remove
OpenSSL for public TLS:

- It is worth doing only if the goal is custom-root/self-signed trust
  decisions (enterprise/internal CAs) or to validate the shim plumbing.
- For general public-chain validation, wait for the API 26 sorted-chain
  backend (deferred with 7.0) or keep OpenSSL.
- Before enabling it by default, require the test matrix and at least one
  opt-in release cycle; keep OpenSSL as the fallback.

## 8. Upstream feedback

Report the multi-cert crash to OpenHarmony netstack: `CertVerification` should
reject a blob with more than one certificate with a defined error, not
`SIGSEGV`. The API 26 sorted-chain call takes an array and is the correct
multi-level entry point.

## 9. Implementation status (2026-12-11)

Implemented in `src/native/libs/System.Security.Cryptography.Native/ohos_x509.c`:

- `DOTNET_OPENHARMONY_X509_BACKEND=ohos` (default OpenSSL).
- One PEM certificate per blob; the multi-cert crash is never reachable.
- Trust anchor selected from `X509_STORE` only, with no untrusted
  intermediates; multiple anchors or a non-CA candidate fall back.
- `libnet_ssl.so` is resolved from the NDK namespace and its `dladdr` path must
  start with `/system/`.
- Definitive platform errors (expired, not-yet-valid, revoked, invalid CA,
  signature) map to `X509_V_ERR_*`; issuer/untrusted/decode failures fall back.
- The OpenSSL chain is built after the platform decision so `X509Chain` can
  enumerate it.

Matrix result on the API 26 device (built shim, `CustomRootTrust`):

| Case | OpenSSL | OH backend |
| --- | --- | --- |
| self-signed + itself | ok=True | ok=True (OH rc=0) |
| leaf + direct root | ok=True | ok=True (OH rc=0) |
| leaf + wrong root | ok=False PartialChain | fallback, same |
| expired | ok=False NotTimeValid | OH 2305010, same |
| not yet valid | ok=False NotTimeValid | OH 2305009, same |
| three-level chain + intermediate | ok=True | fallback, same |
| TLS 1.3 `api.github.com` | n/a | auth=True, TLS 1.3 |

Not handled by design: public multi-level chains (API 20 cannot build them),
custom verification times, CRL/OCSP policy flags, and multiple trust anchors.
