# Platform TLS + native X.509 + minimal OpenSSL: can it go first?

**Date:** 2026-12-11
**Question:** can "platform TLS + native X.509 + minimal OpenSSL" be the next
step, and how do API 20, 23 and 26 differ?
**Verdict:** **Native X.509 can go first and already does. Platform TLS cannot,
because there is no raw TLS NDK at API 20, 23 or 26. Minimal OpenSSL therefore
cannot remove `libssl`; it can only move chain verification to the platform.**

## 1. Capability matrix

| Capability | API 20 (6.0) | API 23 (6.1) | API 26 (7.0) |
| --- | --- | --- | --- |
| Raw TLS NDK (`OH_TlsClient_*`, SSL stream) | **no** | **no** | **no** |
| ArkTS `TLSSocket` (HAP only) | yes (since 9/10) | yes | yes |
| `TLSSocket.getSocketFd` | yes (since 16) | yes | yes |
| `OH_NetStack_CertVerification` | yes (since 11), one cert + one CA | same | same |
| Multi-level chain via `CertVerification` | no | no | no |
| `OH_NetStack_CreateAndVerifySortedCertChain` | **no** | **no** | **yes (26.0.0)** |
| `OH_Netstack_IsCleartextCfgByComponent` | yes (since 20) | yes | yes |
| `libnet_http` / `libnet_websocket` (TLS inside) | yes (since 20) | yes | yes |
| `libohcrypto` / HUKS primitives | yes | yes | yes |
| `certificateManager` NDK | no | no | yes (26) |

Evidence:

- `net_ssl_c.h` history is `@since 11, 12, 18, 20, 26`; **there is no API 23
  entry** in the netstack TLS/X.509 surface.
- API 23 adds `getSocketFd()` to UDP/Local/TCP-server sockets in ArkTS; the
  `TLSSocket` fd accessor already exists since API 16. None of this is a native
  TLS stream.
- API 26 adds the sorted-chain API and certificate management; it still does
  not add a raw TLS stream.

## 2. Why platform TLS cannot go first

"Platform TLS" for `SslStream` needs a **native, bidirectional, stream**
contract. What exists is:

1. **ArkTS `TLSSocket`** — a HAP-only state machine with events and
   `send`/`close`. It is not a file descriptor or a C stream.
2. **`libnet_http` / `libnet_websocket`** — whole HTTP/WebSocket clients with
   TLS inside, not a byte stream.
3. **`OH_NetStack_*`** — certificate verification only.

A bridge from `SslStream` to ArkTS `TLSSocket` is technically possible for a
HAP, but it is not a first-class backend:

- `SslStream` is synchronous/streaming; the bridge is asynchronous and
  message-based.
- No transparent ALPN, client certificates, custom verification, TLS 1.3
  post-handshake, renegotiation, timeouts/cancellation.
- Data crosses native → ArkTS → native, with copies and latency.
- Shell (`dotnet exec`) cannot use it.
- `TLSSocket.getSocketFd()` exposes the **raw TCP fd**, not decrypted data;
  handing it to .NET means .NET still runs its own TLS (OpenSSL), so it is not
  platform TLS.

Until a raw TLS NDK lands (`OH_TlsClient_*` or equivalent), `SslStream` stays on
OpenSSL on every API level.

## 3. Native X.509: what can go first

**API 20 and 23** have the same surface: `CertVerification` verifies one
certificate against one CA (or the system store), does not build a multi-level
chain, and crashes on a multi-cert blob. It is usable for:

- self-signed certificates;
- leaves directly issued by a custom or system root;
- custom trust anchors.

Public `leaf → intermediate → root` chains must fall back to OpenSSL.

**API 26** adds `CreateAndVerifySortedCertChain`: it takes an array of blobs, a
CA (or the system store), and a hostname, and returns the sorted chain. It can
replace OpenSSL chain verification for public chains, but:

- it is API 26+ only; 20/23 devices need the old path or a fallback;
- it requires a hostname. `X509Chain` has no hostname; `SslStream` does. The
  usable integration is the `SslStream` remote-certificate verify callback,
  where the target host is known;
- it is `@stagemodelonly` (the shell probe still worked, but the supported
  consumer is a Stage-model HAP);
- a `X509Chain` without a hostname still needs OpenSSL or a chain-only mode.

The API 20/23 opt-in is already implemented
(`DOTNET_OPENHARMONY_X509_BACKEND=ohos`). The API 26 sorted-chain backend is
deferred with the 7.0 axis.

## 4. What "minimal OpenSSL" can and cannot mean

| Interpretation | Feasible today? | Effect |
| --- | --- | --- |
| Delegate X.509 chain verification, keep OpenSSL TLS | yes (20/23 partial, 26 full) | platform trust policy; `libssl`/`libcrypto` stay |
| Delegate TLS to ArkTS `TLSSocket` via a bridge | HAP-only experiment | not transparent; not a runtime backend |
| Remove OpenSSL TLS and crypto | **no** | needs a raw TLS NDK + OH Crypto provider |
| OpenSSL only for ASN.1/PKCS#7 | **no** | still needs a TLS backend |

The CVE surface is dominated by `libssl`/`libcrypto`, not by the X.509
verification routine. Moving chain verification to the platform does **not**
make OpenSSL "minimal" in the CVE sense; it only aligns trust decisions with
the platform store. The real reduction requires platform TLS + OH Crypto or a
supported system NDK.

## 5. Recommended sequence

1. **Now / API 20 (12.0):** native X.509 opt-in for self-signed/direct-root;
   keep static OpenSSL 3.5.10 LTS + PIC for TLS and public chains. This is
   already done; do not claim "minimal OpenSSL".
2. **API 23:** no separate backend. It has no new TLS/X.509 NDK; reuse the API
   20 path with symbol/feature detection. Do not branch on the API number.
3. **API 26 / 7.0 (deferred):** add the sorted-chain backend behind a runtime
   symbol/API check; use it from the `SslStream` verify callback where the
   hostname is available; keep OpenSSL for TLS and for `X509Chain` without a
   hostname.
4. **Platform TLS:** upstream `OH_TlsClient_*` (or an equivalent raw TLS NDK)
   in `communication_netstack`. Only then can `libssl` leave the .NET TLS path.
5. **Minimal OpenSSL:** after step 4, optionally with the OH Crypto primitives
   provider. Until then, the static LTS pin + `-rN` runbook is the security
   answer.

## 6. Decision

- **"Native X.509 first": yes.** It is low-risk, does not change TLS, and is
  already implemented for 20/23.
- **"Platform TLS first": no.** No raw TLS NDK exists at 20/23/26; the ArkTS
  bridge is not a general `SslStream` backend.
- **"Minimal OpenSSL first": no.** Without platform TLS, `libssl` remains; the
  X.509 work is trust-policy alignment, not a CVE-surface reduction.
- **API 23 is not a capability boundary.** The only additions are ArkTS socket
  fd accessors; the TLS/X.509 NDK surface is the same as API 20.
- **API 26 is the first level where native X.509 can cover public chains**, and
  even there it needs hostname plumbing and a fallback for `X509Chain`.

The correct order is therefore:

```text
API 20/23: native X.509 (self-signed/direct-root)  [done]
      ↓
API 26:    sorted-chain backend for SslStream      [deferred with 7.0]
      ↓
raw TLS NDK (OH_TlsClient_*)                       [upstream, not available]
      ↓
platform TLS + minimal OpenSSL                     [after the NDK]
```
