# Native X.509 opt-in on API 20 (`OH_NetStack_CertVerification`)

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

## 10. API 26 sorted-chain extension (2026-12-21)

The API 26 NDK entry point (`OH_NetStack_CreateAndVerifySortedCertChain`,
`net_ssl_c.h` since 26.0.0) is now wired into the same opt-in backend in the fork runtime:

- `src/native/libs/System.Security.Cryptography.Native/openharmony_x509.c` dynamically resolves
  the sorted-chain symbol from the system-only `libnet_ssl.so` (API 20/23 images do not export it
  and keep the previous direct-root/self-signed path).
- Supported shape on API 26+: one-certificate PEM blobs, leaf first, followed by the chain
  intermediates discovered from OpenSSL's untrusted stack; one custom trust anchor (`caCert`) or
  the system preset store when the X509_STORE has no objects. The sorted-chain output array is
  not requested (`outSortedChain = NULL`) because `CryptoNative_X509VerifyCert` builds the
  OpenSSL chain afterward for managed `X509Chain` enumeration. `hostname` is passed as `NULL`:
  `X509Chain` has no hostname and `SslStream` performs its own hostname check.
- Candidate anchors are selected by actual signature verification (`X509_verify`) against the
  leaf chain, not just by subject/issuer name. A store with multiple anchors that cannot be
  reduced to one unambiguous signer (for example the 125-root system trust store for a public
  TLS chain) falls back to OpenSSL rather than guessing a custom root.
- `CryptoNative_X509StoreCtxRebuildChain` (`pal_x509.c`) now routes through
  `CryptoNative_X509VerifyCert`, so the opt-in backend also runs when managed `X509Chain` adds
  `ExtraStore` intermediates after the first incomplete-chain attempt.
- Error mapping is unchanged (expired/not-yet-valid/invalid CA/signature are definitive; issuer
  missing/untrusted/decode failures fall back to OpenSSL and preserve the OpenSSL status).

Validated on the local API 26 HarmonyOS host with the fork's rebuilt crypto shim and the existing
`scripts/ohos-cert-probe` managed cases:

| Case | OpenSSL backend | OpenHarmony backend |
| --- | --- | --- |
| self-signed leaf trusted as root | `ok=True []` | sorted `rc=0`, `sorted=1`, `ok=True []` |
| leaf directly issued by custom root | `ok=True []` | sorted `rc=0`, `sorted=2`, `ok=True []` |
| leaf -> intermediate -> custom root | `ok=True []` | second verify sorted `rc=0`, `certs=2`, `sorted=3`, `ok=True []` |
| untrusted custom root | `ok=False [PartialChain]` | sorted `rc=2305020` -> OpenSSL fallback, same status |
| expired / not-yet-valid leaf | `ok=False [NotTimeValid]` | sorted `rc=2305010` / `2305009`, same status |
| TLS 1.3 `api.github.com` | auth OK | auth OK via OpenSSL fallback (ambiguous multi-root system store) |

Remaining boundaries: API 20/23 still use OpenSSL for multi-level chains; API 26 system trust
requires a single unambiguous configured root (the full system store currently falls back), and
path/name constraint policies beyond this backend's flag gate remain OpenSSL-only.

## 11. API 20/23 fallback regression in DockerHarmony containers (2026-12-21)

The DockerHarmony arm64 images (`ghcr.io/hqzing/dockerharmony:{6.0,6.1,7.0}`) do not carry
`/system/lib64/ndk/libnet_ssl.so`. To exercise the API 20/23 code path (single-certificate
`OH_NetStack_CertVerification` symbol present, `OH_NetStack_CreateAndVerifySortedCertChain`
absent) rather than only the missing-library fallback, a tiny test
`libnet_ssl.so` exporting only `OH_NetStack_CertVerification` was mounted at
`/system/lib64/ndk/libnet_ssl.so` in the containers. The fork crypto shim from the current
`feature/openharmony` source (with the local `CryptoNative_EvpMdSize` test compatibility symbol
used by the minimal 12 SDK managed assemblies) was mounted over the self-contained CLI probe's
crypto library and run under `DOTNET_OPENHARMONY_X509_BACKEND=openharmony` with
`DOTNET_OPENHARMONY_X509_DEBUG=1` on API 20, 23 and 26 userlands:

| Case | Result on each of API 20/23/26 containers |
| --- | --- |
| self-signed leaf trusted as root | single-cert OH path (`rc=0`), `ok=True []` |
| leaf directly issued by custom root | single-cert OH path (`rc=0`), `ok=True []` |
| leaf -> intermediate -> custom root | no sorted symbol; OpenSSL fallback, `ok=True []` |
| untrusted leaf/root | `no single trust anchor` fallback, `ok=False [PartialChain]` |
| expired + fake platform rc `2305010` | mapped definitive error, `ok=False [NotTimeValid]` |

The regression also exposed that `X509_STORE_CTX_get_num_untrusted(ctx)` is still 0 before
OpenSSL populates chain state even after managed `X509Chain` adds `ExtraStore` intermediates;
the API 20/23 guard now also inspects `X509_STORE_CTX_get0_untrusted(ctx)` stack count, so the
second verify logs `intermediates present; falling back to OpenSSL` explicitly. The API 26
sorted-chain matrix remains unchanged and passes (see section 10).

**Upstream generalization assessment:** keep this backend fork-only for now. A platform trust
backend is not required for OpenBSD-style upstream enablement: the generic OpenHarmony build/
RID/PAL/native-libs/ICU loader/ILCompiler paths are already upstream, while the opt-in X.509
backend encodes OpenHarmony-specific API 20/23/26 differences, a process-local opt-in switch,
and conservative system-store ambiguity fallback. Upstreaming the generic guard/rebuild-chain
hook alone is possible in a future runtime PR if maintainers want a platform-hook abstraction,
but it would be a policy/architecture change rather than a build fix and should not block the
current fork rollout. No upstream PR was opened for this work.

## 12. Automated fallback regression (2026-12-21)

The manual container matrix is now reproducible from the repository:

- `scripts/ohos-x509-fallback/fake_net_ssl.c` builds an API 20-style
  `libnet_ssl.so` exporting only `OH_NetStack_CertVerification`;
- `scripts/ohos-x509-fallback/gen-certs.sh` creates self/direct/three-level/untrusted
  fixtures and copies the static 2020-2021 expired pair in `fixtures/` (so cert
  generation does not depend on OpenSSL `x509 -not_before/-not_after`);
- `scripts/ohos-x509-fallback/probe/` is the net11 managed `X509Chain` probe;
- `scripts/ohos-x509-fallback/container-cases.sh` runs the five cases inside each
  DockerHarmony image and asserts both result and backend debug trace;
- `scripts/ohos-x509-fallback/run-dockerharmony-matrix.sh` builds the probe, downloads
  the pinned r7/1.0.21 workload bundle and minimal SDK, extracts runtime/ICU/muxer,
  substitutes the freshly built shim and runs API 20/23/26 images (`6.0`/`6.1`/`7.0`);
- `.github/workflows/shim-ohos-check.yml` now stages the built shim + fake
  `libnet_ssl.so` from the existing cross-build job and runs the matrix on
  `ubuntu-24.04-arm` for `feature/openharmony` commits touching the shim or fixtures.

Local validation against the current shim on API 20/6.0 and API 23/6.1 passed all five
cases (`self`, `direct`, `multilevel`, `untrusted`, `expired` mapping with actual
expired certificate + fake `2305010`), with debug traces confirming the single-cert OH
path for direct roots, explicit `intermediates present` fallback for the three-level
chain, and the definitive `rc=2305010` mapping. API 26/7.0 passed the same self/direct/
multilevel cases before the local VM run hit its wall-clock limit (the full API 26
matrix had already passed in the earlier manual run).

Hosted CI validation: `shim-ohos-check` run `50787662331` (commit `7ec4b040b22`,
2026-12-21) completed **success**, including the cross-built shim/fake-stub artifacts and
the `ubuntu-24.04-arm` API 20/23/26 DockerHarmony fallback matrix job (the earlier
`50781085825` run failed only because the probe build ran inside the runtime checkout's
SDK 12 `global.json`; the runner now builds from its temp work directory with the
setup-dotnet 11 SDK).
