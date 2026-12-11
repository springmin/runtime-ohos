# Raw TLS on the OpenHarmony host: diagnosis

**Date:** 2026-12-11
**Host:** HarmonyOS localhost, aarch64, HongMeng Kernel 1.13.0
**Build target:** OpenHarmony 6.0 / API 20 (installed SDK is 7.0 / API 26)
**Question:** does this host support raw TLS; if yes, how; if no, what is the
evidence?

## 1. What “raw TLS” means

A stream API that performs a TLS handshake and then exposes byte
read/write/close, independent of HTTP/WebSocket. Examples: OpenSSL `SSL_*`,
libtls `tls_connect/tls_read/tls_write`, or an OHOS `OH_TlsClient_*` NDK.

## 2. Evidence

| Check | Result |
| --- | --- |
| `/system/lib64/ndk` library list | 158 NDK libs; the only SSL-related one is `libnet_ssl.so`; **no** `libssl`, `libcrypto` or `libtls` |
| `nm -D /system/lib64/ndk/libnet_ssl.so` | only `OH_NetStack_CertVerification`, `OH_NetStack_CreateAndVerifySortedCertChain`, `OH_NetStack_GetPinSetForHostName`, `OH_NetStack_GetCertificatesForHostName`, `OH_NetStack_FreeCertChain` — **certificate verification only** |
| `readelf -d /system/lib64/ndk/libnet_ssl.so` | NEEDED `libnet_ssl.z.so` (platform inner), `libhilog`, `libnet_security_config_if.z.so`, `libsec_shared.z.so`, `libc++` |
| `/system/lib64/platformsdk/libssl_openssl.z.so` | full OpenSSL exports (`TLS_client_method`, `SSL_CTX_new`, `SSL_new`), but it is a **platformsdk inner** library (`.z.so`), not NDK |
| `/system/lib64/platformsdk/libcrypto_openssl.z.so` | OpenSSL crypto inner library |
| `/system/lib64/libtls.z.so` | internal TLS implementation (`libtls_init`, `tls_create`, `tls_write_key_share`, many internal `tls_*`); **not** the public libtls API (`tls_init/tls_connect/tls_read/tls_write` absent) |
| `/system/lib64/libnetstack_rs.dylib.so` | Rust netstack / HTTP client with `SetTLSOptions`; no raw TLS stream C API |
| `/usr/lib/libssl.so.3` + `libcrypto.so.3` | **OpenSSL 3.0.12**, root-owned, shell-accessible; a shell `dotnet` process maps them (`/proc/self/maps`); exports `TLS_client_method`/`SSL_CTX_new`/`SSL_new` |
| SELinux file context | `/system/usr/lib/libssl.so.3 u:object_r:ext_cmd_lib:s0` — an **external command / shell** library, not an app-facing NDK |
| HAP process domain | `com.flectar.mail` runs as `u:r:debug_hap:s0`; `/proc/<pid>/maps` is `Operation not permitted` from the shell |
| ArkTS API | `@ohos.net.socket` `TLSSocket`/`TLSSocketServer` exists, but it is an ArkTS/HAP API, not an NDK |
| .NET runtime | the 11.0.1 r8 static shim already performs raw TLS for `SslStream`; that is a runtime copy, not a platform API |

## 3. Verdict

### App-facing / portable raw TLS: **No**

There is no public OHOS NDK that exposes a raw TLS stream. The NDK contract is:

- `libnet_ssl.so` — certificate verification only;
- `libnet_http.so` — HTTP/1.1/2/3 client (TLS inside, not a stream);
- `libnet_websocket.so` — WebSocket(S);
- `libohcrypto.so` — crypto primitives, not TLS.

`libssl_openssl.z.so` and `/usr/lib/libssl.so.3` are host/inner libraries, not
the app-facing NDK. `/usr/lib/libssl.so.3` is OpenSSL **3.0.12**, labeled
`ext_cmd_lib` (shell command library); it is not the 3.5.10 LTS and not a
supported app API.

### Shell process on this host: **Technically yes, via host OpenSSL**

A shell `dotnet exec` can load `/usr/lib/libssl.so.3` or the platformsdk
`libssl_openssl.z.so` and call `TLS_client_method`/`SSL_CTX_new`/`SSL_new`
(verified from a .NET `NativeLibrary.Load` probe; the maps show
`/usr/lib/libssl.so.3`). But:

- it is the host's OpenSSL **3.0.12**, not the 3.5.10 LTS;
- it is a shell/ext_cmd library, not part of the app-facing NDK;
- a HAP must not depend on it; the HAP namespace/SELinux boundary is the
  contract.

### HAP: **No system raw TLS**

A HAP can use:

- the .NET static OpenSSL shim (current `SslStream` path);
- app-local dynamic OpenSSL libs (the frozen spike);
- ArkTS `TLSSocket` (ArkTS/HAP only);
- `libnet_http`/`libnet_websocket` for HTTP/WebSocket.

## 4. If shell-only raw TLS is acceptable

A dynamic shim can use `/usr/lib/libssl.so.3`:

```text
dotnet exec
  └─ PalTls_* dynamic backend
       └─ dlopen("/usr/lib/libssl.so.3")   # OpenSSL 3.0.12
            └─ SSL_CTX_new(TLS_client_method()), SSL_new, SSL_connect, SSL_read/write
```

Constraints:

- OpenSSL 3.0.12 is older than the 3.5.10 LTS; it reintroduces an unsupported
  library and its CVEs.
- `/usr/lib` is shell/ext_cmd; not portable to HAP or other devices.
- It is a diagnostic/prototype path, not a product backend.

The **static 3.5.10 shim** already provides raw TLS for the .NET runtime and is
strictly better than the host 3.0.12 library for shell and HAP.

## 5. If app-facing/portable raw TLS is required

1. **Keep the static 3.5.10 shim** for 11.0.x (current).
2. **App-local dynamic OpenSSL 3.5.10** as an opt-in (the frozen bounded
   design): ship signed `libssl.so.3`/`libcrypto.so.3`, fail-closed loader,
   CVE/ABI ownership. This gives HAP and shell the same LTS.
3. **Upstream `OH_TlsClient_*`** in `communication_netstack` for a supported
   system NDK; it is not in 6.0 or 7.0 today.
4. HAP-only apps can use ArkTS `TLSSocket`; no bridge needed.

## 6. Recommendation

- Do **not** use `/usr/lib/libssl.so.3` for a release: it is OpenSSL 3.0.12,
  shell/ext_cmd, and not an app-facing API.
- The host does not provide a **supported raw TLS NDK**; the current .NET
  static 3.5.10 shim remains the correct raw TLS implementation.
- For a platform API, implement/upstream `OH_TlsClient_*`; for HAP+shell with
  an LTS library, use the app-local dynamic design.
