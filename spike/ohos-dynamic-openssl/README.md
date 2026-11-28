# Dynamic app-local OpenSSL spike

This branch is deliberately separate from `feature/openharmony`; it prototypes
the opt-in packaging model where a HAP ships its own signed
`libssl.so.3`/`libcrypto.so.3` and the standard distro-agnostic shim dlopens
them.

## Scope

- Console probe: parallel `hashpar` / `x509par`, RSA, and HTTPS/TLS.
- Dynamic shim + app-local OpenSSL library directory.
- Does **not** replace the static 3.6.5 GA shim.
- HAP/NativeAOT packaging and shell launcher are follow-ups.

## Run

```sh
sh spike/ohos-dynamic-openssl/run.sh hashpar
sh spike/ohos-dynamic-openssl/run.sh x509par
sh spike/ohos-dynamic-openssl/run.sh https
```

Environment:

- `DOTNET_ROOT` — SDK root (default `~/.dotnet.11.0.100`).
- `DYNAMIC_SHIM` — dynamic shim (default
  `/data/storage/el2/base/tmp/opencode/dynamic-shim-signed.so`).
- `OPENSSL_LIB_DIR` — directory containing `libssl.so.3`/`libcrypto.so.3`
  (default `/data/storage/el2/base/tmp/opencode/libshim`).

The script backs up and restores the SDK runtime shim. Do not run it while a
gate is using the same SDK.
