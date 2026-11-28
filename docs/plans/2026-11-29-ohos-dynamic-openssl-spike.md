# Dynamic app-local OpenSSL spike

## Goal

Evaluate whether OpenHarmony apps can ship their own signed
`libssl.so.3`/`libcrypto.so.3` and use the standard distro-agnostic shim,
instead of the static OpenSSL in the GA shared framework.

## Why a separate branch

This changes packaging, signing, loader paths, NativeAOT, and app size. It is
not part of the 11.0.100 GA and must not be merged into `feature/openharmony`
without a separate design review.

## Acceptance

- `hashpar` and `x509par` complete under the dynamic shim with app-local
  OpenSSL, no faultlogger.
- `https` and RSA pass.
- HAP: signed app-local libs are found in `libs/<abi>`.
- NativeAOT: app-local libs are packaged and found by the dlopen shim.
- Shell: a launcher sets `LD_LIBRARY_PATH` or `$ORIGIN`.
- Measure HAP size and startup; compare with static 3.6.5.

## Non-goals

- Replacing the static GA shim.
- Changing the runtime ABI.
- Upstream dotnet/runtime changes.

## Current evidence

The console dynamic shim + OpenSSL 3.6.5 already passed parallel hash/X509 on
the device; HAP app-local OpenSSL 3.5.9 passed RSA/TLS. This branch adds a
repeatable probe and the remaining HAP/AOT/shell checks.
