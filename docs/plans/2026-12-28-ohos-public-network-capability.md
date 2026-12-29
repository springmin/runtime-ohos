# 2026-12-28 OpenHarmony public-network capability track

**Status:** separate capability track; arm64 real-device clean 9-check run passed all 9/9,
x64 local QEMU TCG boot40 passed 9/9, and stock VMware x64 validation completed on
2026-12-29 with `PUBLICNET_RESULT ok passed=9 failed=0` on stock KaihongOS 6.1.2.00
x86_64/API 23. The stock first run's `tls-expired-badssl` was a transport rejection; a
follow-up strict rerun on 2026-12-29 obtained
`ok(rejected:Authentication failed, see inner exception.)` with the full 9/9 result
(tarball sha256 `e7d44fe75cdd3afe6b1eb6e0e1f160ce9ae56e623e24ea1b682b17fd282f2fa5`).
Rerun `self-signed`/`untrusted-root` were transport rejections, so across both runs each
badssl endpoint has at least one strict `AuthenticationException` but no single run has all
four strict at once; both runs satisfy probe contract. QEMU remains disposable-test-image
evidence.
This is not part of the offline/local-loopback stock-image acceptance
gate and is not a product/public-network readiness or x64 release/GA claim.
Release/freeze discipline is unchanged: `11.0.2` stays frozen, no new `-ohos`
tags, historical releases/kit assets remain immutable, and stock system trust
stores are not modified.

## Scope and allowlist

The probe performs read-only, unauthenticated checks against a small allowlist:

| Endpoint | Checks |
|---|---|
| `api.github.com` | DNS; system-trust TLS 1.2/1.3; HTTP/2 `GET /` with a `User-Agent`; diagnostic online-revocation chain status |
| `cloudflare-quic.com` | DNS; system-trust TLS 1.2/1.3; HTTP/3 `GET /` through `System.Net.Quic` + bundled OHOS `libmsquic.so` |
| `expired.badssl.com`, `self-signed.badssl.com`, `wrong.host.badssl.com`, `untrusted-root.badssl.com` | explicitly allowlisted negative TLS endpoints; expected system-trust/hostname rejection only |

Constraints:

- GET only; no credentials, uploads, or state-changing requests.
- `SocketsHttpHandler` / `TcpClient` with `UseProxy = false`; no ambient proxy
  dependency.
- No system certificate-store changes; the probe relies on the stock device
  system trust directory (`/system/etc/security/certificates`).
- Public-network checks are kept separate from the stock offline/loopback
  validation baseline (T0–T11); they do not replace or relax that baseline.
- Any new third-party host/endpoint requires explicit approval and an allowlist
  update here and in `ohos-workload/test/public-net-probe/README.md` before use;
  no ad-hoc endpoint expansion.
- Probe source lives in `ohos-workload/test/public-net-probe/` with contract
  checks in `ohos-workload/scripts/selftest-public-net-probe.sh`.

## Probe implementation

- Project: `ohos-workload/test/public-net-probe/public-net-probe.csproj`
  (`net12.0-openharmony26.0` arm64 default; `net12.0-openharmony23.0` x64
  override; JIT runtime mode; `OpenHarmonyFeatures=network`; explicit
  `MsQuicLibrary` staging).
- Program: `ohos-workload/test/public-net-probe/Program.cs`; emits
  `PUBLICNET check ...`, `PUBLICNET info ...`, and the final
  `PUBLICNET_RESULT ok|fail passed=N failed=M ...` to stdout and hilog tag
  `publicnet`.
- Arm64 runner: `ohos-workload/test/public-net-probe/run-device.sh` (Huawei
  debug profile signing, per-bundle shell abc, install/run/validate/uninstall).
- Documentation: `ohos-workload/test/public-net-probe/README.md`.

## Arm64 real-device result (2026-12-28, HAD-W32 API 26)

Environment: physical HAD-W32/HAD-W24 device (OpenHarmony 7.0.0.130 / HarmonyOS
7.0.0.136, API 26), bundle `demo.example.com`, fixed 12.0 dev runtime pack.

Artifacts:

- Unsigned HAP: 97,653,283 B, sha256
  `bd0fa83c6c3401daa66a7b3456c987a069f0aef690859052901afca425c54173`
- Signed HAP: 99,555,446 B, sha256
  `565c390ff8306f580a0bda5d9cda29c2f52d6ce43d01076630ee905a2061e6b4`
- Embedded shell `ets/modules.abc`: 650,348 B, sha256
  `d5d4dc984469c93090fb2ad4bcbfbd158906bf5381f4d609b40645dc61fe369b`
- `libmsquic.so`: 6,175,296 B, sha256
  `d0eca6f0b8b69d1002529ff573ecdd239ec9c75217cdda9aad58e8f9a8abd92a`
- `System.Net.Http.dll`: 579,584 B, sha256
  `d2429330fb2ad683e05eda0a726bd1342b2a17c257a79163e9416d8c8c70cdf2`
  (the ILLink-fixed runtime pack that retains `TrySendUsingHttp3Async`)
- Device hilog dump: sha256
  `1aa2834beccaef770d29385eb08929e3064bfe5a2b532b8f870cbddddbf5c035`

Result (hilog tag `publicnet`):

```text
PUBLICNET check dns ok(api.github.com=1,cloudflare-quic.com=3)
PUBLICNET check tls-api-github ok(Tls13 cipher=TLS_AES_128_GCM_SHA256)
PUBLICNET check tls-cloudflare-quic ok(Tls13 cipher=TLS_AES_256_GCM_SHA384)
PUBLICNET check http2-api-github ok(http/2 status=200)
PUBLICNET check http3-cloudflare-quic ok(http/3 status=200)
PUBLICNET info revocation-api-github ok=True status=[]
PUBLICNET_RESULT ok passed=5 failed=0 dns=ok(...);tls-api-github=ok(...);tls-cloudflare-quic=ok(...);http2-api-github=ok(ok(http/2 status=200));http3-cloudflare-quic=ok(ok(http/3 status=200)) framework=.NET 12.0.0-dev
```

Notes:

- The effective hostname for `api.github.com` resolved to a `*.github.com`
  Let's Encrypt certificate; `cloudflare-quic.com` presented a Google Trust
  Services chain. Both authenticated with the stock system trust store
  (`Tls13`).
- The GitHub API `GET /` initially returned HTTP 403 without a `User-Agent`;
  the committed probe sends `User-Agent: public-net-probe/1.0` and returned
  HTTP/2 200. This was a probe request issue, not a runtime/network failure.
- Public HTTP/3 client operation (`SocketsHttpHandler` -> `System.Net.Quic` ->
  OHOS `libmsquic.so`) returned HTTP/3 200 on the fixed arm64 runtime pack.
  Direct QUIC loopback/HTTP3 had passed earlier but this is the first
  real-network public HTTP/3 result recorded on arm64.
- `PUBLICNET info revocation-api-github ok=True status=[]` is diagnostic only:
  it shows the online chain build completed without reporting a revocation
  error for this public chain. It does not demonstrate CRL/OCSP fetching from a
  controlled distribution point, does not test a revoked leaf via public
  endpoints, and must not be read as revocation-validation coverage. The
  controlled CRL positive/revoked negative fixture remains in the offline
  probe (`tls-diag`/`trust-probe`).

## X64 local feasibility follow-up

An x64 public-network probe HAP was built locally with the fixed x64 runtime
pack and x86_64 `libmsquic.so`:

- Unsigned HAP: 104,262,907 B, sha256
  `be371b830d055497efd568f04d8437bec3d93afdaf2b8cde9156808e89050df5`
- Signed HAP (release test profile, bundle
  `mauidemo.dotnet.springmin.com`): 106,165,996 B, sha256
  `914c2dc598cc674f2226f9725e0c02ff9feff287b3b409d3b4dd3f760620c10b`
- Embedded shell `ets/modules.abc` sha256
  `32e4084104f982626a07683543b5d88fe8ebfa15df20d19d5a298110b7980979`
  (Sdk pack 1.0.11 guard shell used by the current x64 test kit)
- `System.Net.Http.dll` sha256
  `6bfdb4d6139a08c732481c4f7cc9e7db014a3aaba8796b2935c775200e62a6a0`
- x86_64 `libmsquic.so`: 6,715,968 B, sha256
  `ff9d6417768f63650fcfff2cc5bb9009041661981ee5fdbc650365fa90f3b885`

Local QEMU TCG runs on the disposable stage-2 test image (not the stock VMware
baseline; test-image accommodations unchanged) exercised the same checks on x64:

- boot36: `PUBLICNET_RESULT fail passed=4 failed=1` — DNS, `tls-cloudflare-quic`,
  `http2-api-github` (HTTP/2 200) and `http3-cloudflare-quic` (HTTP/3 200) passed,
  and diagnostic revocation built; only the first cold `tls-api-github` attempt hit
  the probe's 15 s timeout (`TaskCanceledException`) under TCG, while the
  immediately following HTTP/2 request to the same host completed TLS + HTTP/2 200.
- boot37 (after widening timeouts to TLS 45 s, HTTP/2 30 s, HTTP/3 45 s, revocation
  20 s): `PUBLICNET_RESULT fail passed=4 failed=1`, where the first cold
  `tls-api-github` direct `SslStream` attempt ended with
  `IOException: Received an unexpected EOF or 0 bytes from the transport stream`
  after ~39 s, while the subsequent `http2-api-github` request again completed
  TLS + HTTP/2 200, and `https-h3`/cloudflare TLS/revocation passed. This points to
  a transient cold-connection failure in the QEMU TCG/NAT environment rather than
  a runtime TLS or trust failure (the same host's TLS handshake succeeds on the
  HTTP/2 path).
- Probe robustness update and boot38: the direct TLS probe now retries transient
  `IOException`/`SocketException`/timeout failures up to 3 attempts, logging
  `PUBLICNET info tls-retry ...`; the arm64 run above was repeated with this
  source and passed 5/5. Local QEMU TCG boot38 with the rebuilt x64 HAP passed:
  `PUBLICNET_RESULT ok passed=5 failed=0` — both hosts `Tls13`
  (`api.github.com` TLS_AES_128_GCM_SHA256, `cloudflare-quic.com`
  TLS_AES_256_GCM_SHA384), `http2-api-github=ok(http/2 status=200)`,
  `http3-cloudflare-quic=ok(http/3 status=200)`, diagnostic
  `revocation-api-github ok=True status=[]`, `framework=.NET 12.0.0-dev`.
  Result file sha256 `e0eded2b2a6f0dbefa147160a4c0c78de1f2451b08198e91561e95b3418637d8`;
  guest runner log sha256
  `90ae665b42201f7c25669fbf969e312f363e52cb0f7bfc1bf8b514bc35fb66e0`;
  guest `eth0` was `10.0.2.15` over QEMU user-mode NAT. Boot38 did not need a
  `tls-retry` line (the cold handshake succeeded within the widened timeout); the
  retry remains for transient network failures. Boot36/37/38 used the same
  disposable stage-2 test image accommodations; this is not stock VMware
  baseline or release-gate validation.

## Limits and next steps

- Keep this track separate from the stock offline baseline and from the
  x64 `x64-kaihongos-test-kit-*` release assets (historical assets remain immutable).
  The dedicated signed x64 9-check probe HAP is published as prerelease asset
  `x64-kaihongos-publicnet-probe-20261229` for the external stock-VMware handoff; it is
  not an offline kit or product release.
- Public-network behavior on a stock VMware x64 image was validated externally on 2026-12-29
  in stock KaihongOS 6.1.2.00 x86_64/API 23: `PUBLICNET_RESULT ok passed=9 failed=0`.
  First run `tls-expired-badssl` was `ok(rejected:transport:...)` after retries; a focused
  strict rerun obtained `ok(rejected:Authentication failed, see inner exception.)` with
  `PUBLICNET_RESULT ok passed=9 failed=0` (tarball sha256
  `e7d44fe75cdd3afe6b1eb6e0e1f160ce9ae56e623e24ea1b682b17fd282f2fa5`). Rerun
  `self-signed`/`untrusted-root` were transport rejections; across both runs each badssl
  endpoint has at least one strict `AuthenticationException`, but no single run has all four
  strict. Both runs satisfy probe contract. QEMU TCG results remain bounded feasibility
  evidence only. Runbook:
  `ohos-workload/docs/openharmony-x64-vmware-public-network-9check.md` §8 and rerun guide
  `ohos-workload/docs/openharmony-x64-vmware-public-network-expired-badssl-rerun.md`;
  evidence archives `ohos-workload/dist/public-net-evidence-20261229-stock-vmware/` and
  `ohos-workload/dist/expired-badssl-rerun-evidence-20261229/`.
- Controlled online-CRL fixture advance (2026-12-28): `ohos-workload/test/trust-probe`
  now embeds a controlled CRL fixture (loopback HTTP CRL server on port 58080, distinct
  good/revoked CDP URLs) and runs it on the API 26 arm64 device in both `app` and `both`
  modes. Observed: `chain revoc_good ok=True status=[]`, `case revoc_good ok=True`,
  `chain revoc_revoked ok=False status=[Revoked]`, `case revoc_revoked ok=False`
  (AuthenticationException), `revocation crl_requests good=1 revoked=1`; full matrix
  passed (`trust-probe app/both OK`). Evidence archived under
  `ohos-workload/dist/trust-probe-crl-evidence-20261228/` (ignored local artifact).
  Extended controlled fixture (2026-12-29, same API 26 arm64 device, `app`/`both`):
  - missing CRL (HTTP 404 at port 58081): reject `[RevocationStatusUnknown,OfflineRevocation]`
    with `crl_requests=1` (14–19 ms);
  - stalled CRL endpoint (port 58082 accepts but never responds): reject
    `[RevocationStatusUnknown,OfflineRevocation]` after ~5 s `UrlRetrievalTimeout`
    (`timeout_accepts=1`);
  - OCSP-only leaf (AIA `http://127.0.0.1:58081/ocsp`): runtime **does issue the OCSP
    request** (`ocsp_requests=1`, 63–83 ms) and rejects when the responder returns 404
    with `[RevocationStatusUnknown,OfflineRevocation]`.
  - Positive OCSP fixture (2026-12-29, same API 26 arm64 device, `app`/`both`): new leaf
    `revoc-ocsp-good-leaf` (AIA `http://127.0.0.1:58083/ocsp`, issued by the same controlled
    root) fetches the embedded signed OCSP `good` response `revoc-ocsp-good.ocsp` served by
    the in-process loopback responder. Observed in both modes:
    `chain revoc_ocsp_good ok=True status=[]`, `case revoc_ocsp_good ok=True err=-`, and
    `revocation extended missing_crl_requests=1 timeout_accepts=1 ocsp_requests=1
    ocsp_good_requests=1`; full matrix `trust-probe matrix (app both) OK`. The public
    `revocation-api-github ok=True status=[]` diagnostic is not a substitute.
  - `test/trust-probe/run-device.sh` now asserts all extended lines including positive OCSP
    in both modes.
- Third-party negative endpoint allowlist (2026-12-28): the user explicitly approved
  specific third-party test sites; the committed probe adds only
  `expired.badssl.com`, `self-signed.badssl.com`, `wrong.host.badssl.com` and
  `untrusted-root.badssl.com` via `TlsRejectedProbe` (expected rejection; transient
  transport errors retried up to 3 attempts, with final transport rejection recorded as
  `ok(rejected:transport:...)`, never as accepted). The check count is 9 (5 positive +
  4 negative). No other third-party endpoint is enabled by default.
- Allowlisted-negative results: the first 9-check arm64 build/run on 2026-12-28 produced
  `PUBLICNET_RESULT fail passed=8 failed=1` — expired/self-signed/untrusted-root were
  rejected as expected while `wrong.host.badssl.com` returned a transient `IOException`
  connection reset; the probe now retries that transient path. After manual device unlock,
  the clean arm64 9-check run on 2026-12-29 passed:
  `PUBLICNET_RESULT ok passed=9 failed=0` (all four badssl endpoints rejected via
  `AuthenticationException`; DNS/TLS 1.3/HTTP2/HTTP3 positive unchanged). Arm64 HAPs:
  unsigned 97,660,397 B sha256
  `85777ddcee5a113398db3a795a2a282f17c00cb88f46f52089ce88274412b36d`, signed
  99,562,303 B sha256
  `717ea35ea20af61ad766f6f0b37ca9fdbd438e27bd380529b1b0b821815c2ee2`; device hilog
  dump sha256 `e37041e572089b24a76362504a6ddc1d8f6940b782068a5ee3f31fc0b3777f52`.
  Local QEMU TCG boot40 with x64 HAP unsigned 104,270,020 B sha256
  `b91c11cf73929bf3de461ce8d105db8e89f37188047c04544c096c55456bff48` / signed
  106,168,796 B sha256
  `de90ae9b307410c28cc8e813d2c82d95acf5237184ecebc3ac2362dc5f119ffc` also passed all 9/9
  (`PUBLICNET_RESULT ok passed=9 failed=0`, result file sha256
  `5465875db784c032820dcc48ea96b1bd448e5730872ef4943fa57687e6ca159b`). The x64 HAP/result
  evidence remains disposable-test-image feasibility only.
- External validation handoff: physical arm64 API 20/23 validation remains the existing
  release gate (`2026-12-23-ohos-api20-api23-device-validation-plan.md`). The stock VMware
  x64 public-network 9-check validation completed on 2026-12-29 using the signed probe HAP
  `x64hap-publicnet.hap` (106,168,796 B, sha256
  `de90ae9b307410c28cc8e813d2c82d95acf5237184ecebc3ac2362dc5f119ffc`) from prerelease
  `x64-kaihongos-publicnet-probe-20261229`: result
  `PUBLICNET_RESULT ok passed=9 failed=0` on stock KaihongOS 6.1.2.00 x86_64/API 23,
  tarball sha256 `aef5480a0cd5fd6c5c6674ccc12c7ed7e0a0b5187445e21ef2e07842b849d97c`.
  `tls-expired-badssl` was a transport rejection (not certificate-expiry `AuthenticationException`)
  after retries. The focused rerun guide (`ohos-workload/docs/openharmony-x64-vmware-public-network-expired-badssl-rerun.md`)
  was executed on 2026-12-29: attempt1 obtained strict
  `tls-expired-badssl ok(rejected:Authentication failed, see inner exception.)` and
  `PUBLICNET_RESULT ok passed=9 failed=0` (tarball sha256
  `e7d44fe75cdd3afe6b1eb6e0e1f160ce9ae56e623e24ea1b682b17fd282f2fa5`), while rerun
  `self-signed`/`untrusted-root` were transport rejections. Combined with the first run, each
  badssl endpoint has at least one strict `AuthenticationException` (expired rerun;
  self-signed/untrusted-root first run; wrong-host both), but no single run had all four
  strict at once. Diagnostic `revocation-api-github ok=True status=[]` is not a controlled
  CRL/OCSP fixture. The tarballs report no stock-image/cert-store/permission modifications but
  contain no independent cert-store audit listing. Detailed runbook:
  `ohos-workload/docs/openharmony-x64-vmware-public-network-9check.md` §8; evidence archives
  `ohos-workload/dist/public-net-evidence-20261229-stock-vmware/` and
  `ohos-workload/dist/expired-badssl-rerun-evidence-20261229/`. Recorded separately from
  T0–T11 offline results.
- No system trust store injection, no static OpenSSL default change (3.5.10 LTS
  + PIC stays default, `no-shared` remains forbidden), and no product/x64
  release claim are introduced by this track.
