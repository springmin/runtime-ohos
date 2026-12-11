# ArkTS TLSSocket HAP bridge for shell-launched `dotnet exec`

**Date:** 2026-12-11
**Question:** can an ArkTS `TLSSocket` HAP bridge solve the problem of a
shell-launched `dotnet exec` using TLS?
**Short answer:** **functionally yes, as a local TLS proxy; not as a direct
in-process call.** It does not make `TLSSocket` callable from the shell process
and it does not give a transparent `SslStream` without a fork-only native shim.

## 1. Why a direct call is impossible

- `@ohos.net.socket` `TLSSocket` is an **ArkTS API** implemented in the ArkTS
  runtime / netstack. A shell `dotnet exec` process does not host the ArkTS
  runtime and cannot load an ArkTS `.abc` or call its NAPI methods.
- The native netstack TLS client (`TLSSocket` in
  `interfaces/innerkits/socket_native`) lives in a platform inner library
  (`libnetstack.z.so`), not in the app-facing NDK. A shell app cannot link it
  as a stable API.
- The NDK `libnet_ssl.so` only exposes certificate verification, not a TLS
  stream (see `2026-12-11-ohos-x509-tls-kit-feasibility.md`).

So the ArkTS `TLSSocket` can only be used **inside a HAP process**.

## 2. The bridge architecture

```text
shell dotnet exec
  └─ custom Stream / HttpClient handler / native SslStream shim
       └─ TCP 127.0.0.1:<port> (or a Unix socket)
            └─ companion HAP (ArkTS ability, background mode)
                 └─ @ohos.net.socket TLSSocket
                      └─ remote TLS server
```

The HAP is a **local TLS proxy**:

1. The HAP starts an ability with `KEEP_BACKGROUND_RUNNING`/`dataTransfer`
   background mode and listens on loopback.
2. The shell process connects and sends a framed `CONNECT(host, port, alpn,
   verify, clientCert?)`.
3. The HAP opens `TLSSocket`, performs the handshake (CA/client cert/hostname/
   ALPN), and relays length-prefixed `DATA` frames in both directions.
4. `CERT`, `PROTOCOL`, `CIPHER`, `ERROR`, `CLOSE` frames expose the handshake
   result to the shell side.

This is the same pattern as a local HTTP CONNECT proxy, but with a custom
binary protocol so certificate metadata and client certs can be passed.

## 3. What it can solve

- A shell `dotnet exec` app can **use** ArkTS TLS without OpenSSL: HTTP(S),
  custom protocols, or a `Stream` over the proxy.
- It can enforce the platform CA store and hostname verification in the HAP,
  and return the peer chain/protocol/cipher to .NET.
- It is HAP-only on the server side but works for shell clients on the same
  device (loopback is shared, as the hello-web HAP demonstrated with
  `127.0.0.1:5080`).

## 4. What it cannot solve (without more work)

| Need | Bridge result |
| --- | --- |
| Direct in-process `TLSSocket` call | **No**; separate process/IPC |
| Transparent `SslStream` | **No**; needs a fork-only native shim in the dotnet process that speaks the proxy protocol |
| `HttpClient`/gRPC/SignalR over TLS | Possible for `HttpClient` with a custom handler; gRPC/SignalR need a stream shim |
| `RemoteCertificateValidationCallback` | Proxy must return the chain and accept the managed decision (extra round trip), or the HAP enforces a fixed policy |
| Client certificate/key | Must cross the process boundary; security-sensitive |
| Lifecycle | The HAP must be installed, started and kept alive; if it is killed, TLS fails |
| Performance | Extra process hop, framing and copies; no zero-copy |
| Auth | Loopback is reachable by any local app; a token handshake is required |

A **native `libSystem.Net.Security.Native` shim** could implement `SslStream`
by opening the proxy connection in `AuthenticateAsClient`, sending `CONNECT`,
and mapping `Read/Write/Close`. That makes `SslStream` work for shell dotnet,
but it is a fork-only runtime change, not an upstream .NET feature.

## 5. Security considerations

- **Local port exposure**: use a random high port plus a random token in the
  handshake; reject connections without it. Do not bind `0.0.0.0`.
- **Token distribution**: the shell can pass the token to the HAP via
  `aa start` parameters or a shared file; a fixed port alone is not
  authentication.
- **Certificate validation**: keep it in the HAP (platform store, hostname,
  CRL); return the chain to .NET only for diagnostics or a managed override.
- **Client keys**: avoid sending private keys across processes if possible;
  use a HAP-side credential/keystore reference instead.
- **HAP trust**: the proxy HAP is part of the trusted computing base; it must
  be signed and its code path audited.

## 6. When is it worth it?

Use the HAP bridge only as:

- a **transitional** way for shell `dotnet` tools to use ArkTS TLS before a
  raw TLS NDK exists;
- a **test harness** to compare ArkTS TLS behavior with OpenSSL;
- a **HAP+shell product** where installing the companion HAP is acceptable.

Do **not** use it as the GA runtime backend:

- it does not remove the lifecycle/packaging dependency;
- it is slower and adds a local attack surface;
- `SslStream` still needs a fork-only native shim.

## 7. Comparison

| Option | Shell dotnet | HAP dotnet | Transparent `SslStream` | Upstream |
| --- | --- | --- | --- | --- |
| Static OpenSSL (current) | yes | yes | yes | fork |
| ArkTS TLSSocket HAP bridge | yes (proxy) | yes | no (needs shim) | app-level |
| Raw TLS NDK (proposal) | **yes** | **yes** | **yes** | OpenHarmony PR |
| ArkTS TLSSocket direct | no | yes (NAPI) | no | app-level |

## 8. Recommended path

1. **Short term:** if a shell tool must use ArkTS TLS now, build the proxy HAP
   + a managed `HttpClient` handler (not `SslStream`). Treat it as a
   transitional tool.
2. **Proper fix:** implement the client-only raw TLS NDK
   (`2026-12-11-ohos-raw-tls-ndk-proposal.md`) so both shell and HAP dotnet
   get a real `SslStream` backend; no companion HAP, no IPC hop.
3. **HAP-only apps:** call `TLSSocket` directly from ArkTS/NAPI; no bridge.

## 9. Minimal prototype (if pursued)

- HAP: a UI-less ArkTS ability, `TLSSocket` client, framed loopback server,
  token handshake, `CONNECT/DATA/CLOSE/CERT` frames, background mode.
- .NET: a `TcpClient`-based `Stream` speaking the frames; test
  `api.github.com:443` and an mTLS endpoint.
- Measure: handshake latency, throughput vs OpenSSL, HAP kill/restart, token
  auth, client-cert path.
- Effort: ~3-5 days for the prototype; not a product backend.
