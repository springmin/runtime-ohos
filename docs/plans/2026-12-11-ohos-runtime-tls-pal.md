# Runtime-local TLS PAL before the `OH_TlsClient_*` NDK

**Date:** 2026-12-11
**Question:** can we implement `OH_TlsClient_*` directly and put it in
`runtime-ohos` first?
**Answer:** **yes for an internal TLS PAL; no for a fork-local public `OH_*`
ABI.** A runtime-local implementation can prepare `SslStream` for the platform
API, but it does not remove OpenSSL by itself and must not pretend to be the
OpenHarmony NDK.

## 1. What "put it in the runtime" can mean

| Option | Feasible | Removes OpenSSL? | Upstreamable |
| --- | --- | --- | --- |
| Internal `PalTls_*` in `System.Net.Security.Native`, OpenSSL backend | **yes** | no (today) | PAL refactor can be proposed upstream |
| Runtime-local `OH_TlsClient_*` over OpenSSL | technically yes | no | **no**; `OH_*` is the platform NDK namespace |
| Runtime-local `OH_TlsClient_*` over netstack `TLSSocket` | fragile | no (netstack uses OpenSSL) | no; inner library, not NDK |
| Real `OH_TlsClient_*` in `communication_netstack` NDK | yes | **yes for .NET** | **yes** (OpenHarmony PR) |

The important distinction:

- A **PAL** is an internal interface between managed `SslStream` and a native
  TLS backend. It can live in the runtime and be swapped.
- `OH_TlsClient_*` is a **public OpenHarmony NDK**. A fork-local copy would
  collide with the future platform symbols and confuse ABI/versioning.

## 2. Recommended shape

Add a native TLS PAL to `src/native/libs/System.Net.Security.Native`:

```c
// Runtime-internal, not a public NDK.
typedef struct PalTlsClient PalTlsClient;

PalTlsClient *PalTlsClient_Create(void);
void PalTlsClient_Destroy(PalTlsClient *);

int32_t PalTlsClient_SetCaChain(PalTlsClient *, const uint8_t *, size_t, size_t);
int32_t PalTlsClient_SetClientCert(PalTlsClient *, const uint8_t *, size_t);
int32_t PalTlsClient_SetPrivateKey(PalTlsClient *, const uint8_t *, size_t, const char *);
int32_t PalTlsClient_SetAlpn(PalTlsClient *, const char *);
int32_t PalTlsClient_SetProtocols(PalTlsClient *, const char *);
int32_t PalTlsClient_SetVerify(PalTlsClient *, int verifyPeer, int verifyHost);
int32_t PalTlsClient_Connect(PalTlsClient *, const char *host, uint16_t port,
                             const char *hostname, uint32_t timeoutMs);
int32_t PalTlsClient_Read(PalTlsClient *, uint8_t *, size_t, uint32_t timeoutMs);
int32_t PalTlsClient_Write(PalTlsClient *, const uint8_t *, size_t, uint32_t timeoutMs);
int32_t PalTlsClient_Close(PalTlsClient *);
int32_t PalTlsClient_GetPeerCertificate(PalTlsClient *, uint8_t **, size_t *);
int32_t PalTlsClient_GetProtocol(PalTlsClient *, char *, size_t);
```

Backends:

1. **OpenSSL backend (today):** wraps the existing `SSL_CTX`/`SSL` code. No
   behavior change; it proves the interface and keeps the current gates.
2. **OpenHarmony NDK backend (later):** wraps `OH_TlsClient_*` when the
   platform API exists. Selected by build/runtime configuration.
3. **Fallback:** OpenSSL backend remains the default until the NDK backend
   passes the same device matrix.

The managed `SslStream` layer does not change; only the native shim behind
`SystemNative_SslStream*` changes. This is the smallest safe refactor.

## 3. Why not ship `OH_TlsClient_*` in the runtime

- `OH_` is reserved for OpenHarmony public APIs. A fork-local `OH_TlsClient_*`
  would be a different ABI with the same names; when the platform NDK lands,
  the process could resolve the wrong symbol.
- It would not help other apps and would diverge from the upstream design.
- If implemented over OpenSSL, it does not remove OpenSSL; it only renames the
  dependency.
- If implemented over the netstack inner `TLSSocket`, it links a platform
  inner library (`libnetstack.z.so`) that is not app-facing or stable, and
  still uses OpenSSL underneath.

If a prototype needs the exact `OH_TlsClient_*` shape, put it in a **fork of
`communication_netstack`** as the real NDK, not in the runtime. The runtime PAL
can mirror the same semantics without using the reserved prefix.

## 4. Phases

| Phase | Work | Exit |
| --- | --- | --- |
| 1 | `PalTls_*` interface + OpenSSL backend; `System.Net.Security.Native` uses it | current crypto/TLS/MTP/JIT/AOT gates unchanged |
| 2 | Fork `communication_netstack`: client-only `OH_TlsClient_*` over `TLSSocket`, device tests | PR-ready API + tests |
| 3 | Runtime adds the NDK backend; select it when available | NDK backend passes the same matrix; OpenSSL fallback works |
| 4 | Default to the NDK backend; remove OpenSSL TLS from .NET | no `libssl` in the .NET TLS path; ASN.1 may still need OpenSSL |

Phase 1 is safe to do now; phase 2 is the upstream effort; phase 3 depends on
the platform API landing.

## 5. Risks

- The `SslStream` native surface is larger than connect/read/write: handshake,
  client-certificate selection callbacks, ALPN, session resumption,
  `close_notify`, renegotiation, error queue, and managed validation callbacks.
  The PAL must cover them or explicitly fail closed.
- The OpenSSL backend keeps the static-linking caveat; phase 1 is not a
  security fix.
- The NDK backend needs the platform API level (`@since`) and a fallback for
  older devices.
- A fork-local prototype must not be published as an `OH_*` ABI.

## 6. Recommendation

1. Do **phase 1** in `runtime-ohos` now: internal `PalTls_*`, OpenSSL backend.
   It gives a clean boundary and a tested migration path.
2. Do **phase 2** in a `communication_netstack` fork: the real
   `OH_TlsClient_*` NDK; upstream it.
3. Do **phase 3/4** only after the NDK is accepted and available; keep the
   OpenSSL backend as the fallback.

This is the same conclusion as
`2026-12-11-ohos-raw-tls-ndk-proposal.md`: the runtime can own the interface,
but the OpenHarmony-native TLS implementation belongs in the platform NDK.

## 7. Long-term plan and tests

The phased plan (PAL, native X.509, optional OH Crypto primitives, OH TLS
backend, default switch) and the complete test matrix are in
[`2026-12-11-ohos-runtime-tls-longterm-plan.md`](2026-12-11-ohos-runtime-tls-longterm-plan.md).

## 6. Implementation status (2026-12-11)

`pal_tls.c` / `pal_tls.h` add the runtime-internal seam and `pal_ssl.c` now
uses it for the core lifecycle and I/O:

- `PalTlsContextCreate` / `PalTlsContextDestroy` (`SSL_CTX_new/free`)
- `PalTlsCreate` / `PalTlsDestroy` (`SSL_new/free`)
- `PalTlsRead` / `PalTlsWrite` / `PalTlsShutdown`

The managed ABI still passes `SSL_CTX*`/`SSL*`, so this is a seam, not yet a
swappable backend. The next step is an opaque-handle refactor of
`SystemNative_SslStream*`; until then the only backend is OpenSSL.
