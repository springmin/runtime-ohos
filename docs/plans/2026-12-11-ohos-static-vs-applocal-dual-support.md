# Static vs app-local dynamic OpenSSL: comparison and dual support

**Date:** 2026-12-11
**Scope:** OpenHarmony 6.0 / API 20; 11.0.x stays static by default.
**Related:** `2026-11-30-ohos-dynamic-openssl-decision.md`,
`2026-12-11-ohos-dynamic-openssl-switch-conditions.md`,
`2026-12-11-ohos-runtime-tls-longterm-plan.md`.

## 1. The two schemes

| | **1. Static 3.5.10 shim (current)** | **2. App-local dynamic 3.5.10** |
| --- | --- | --- |
| OpenSSL location | linked into `libSystem.Security.Cryptography.Native.OpenSsl.so` | signed `libssl.so.3`/`libcrypto.so.3` in the app + dynamic shim |
| Who owns CVE updates | SDK/runtime release (`-rN`) | app publisher (replace libs) |
| Startup | baseline | no measured gain (~20 ms median in the 2026-11-30 spike) |
| HAP size | baseline | 1.38 MB smaller compressed, 2.46 MB larger unpacked |
| ABI surface | hidden in the shim | OpenSSL 3.x ABI + shim/lib match |
| Portability | all API levels | needs the app-local libs and loader paths |
| Packaging | one shim | extra signed libs, SoInfo/signing, app-store policy |
| Validation | one matrix | two matrices + loader/fallback tests |
| Upstream | fork-only | fork-only (not upstream) |
| Default | **yes** | no (frozen/opt-in) |

## 2. Can both be supported?

Three different questions:

| Interpretation | Feasible? | Notes |
| --- | --- | --- |
| **Build system supports both** | **Yes, recommended** | a `PalTls_*` boundary + two native shim variants; default static |
| **Same release, per-app selectable** | **Yes, with cost** | distinct runtime packs/shim variants; the app picks one at publish; both matrices |
| **Same app/process uses both simultaneously** | **No** | duplicate OpenSSL state/symbols; choose one per process at startup |
| **Runtime fallback dynamic → static after load** | **No** | once the dynamic shim is loaded, do not silently swap; fail closed if libs are missing |
| **One SDK contains both packs** | **Yes, via two RIDs** | both runtime packs can ship; the app's RID selects exactly one; a single app must not reference both |

The safe design is: **one process = one TLS backend**, selected at publish or
startup; the build system can produce both variants.

## 3. Dual-support design

### 3.1 PAL and shim variants

`PalTls_*` is the managed/native boundary. Two native shim builds:

- **static shim** — current; OpenSSL linked in; no app libs.
- **app-local shim** — `dlopen` the app's `libssl.so.3`/`libcrypto.so.3` from
  the same directory; fail closed; `OPENSSL_version` + RSA/TLS self-check.

The managed `SslStream` and `SystemNative_*` API stay the same; the runtime
pack selects the shim variant.

Runtime packs are keyed by RID, so one pack cannot contain both shims under the
same file name. Dual support therefore needs one of:

1. a second RID flavor, e.g. `openharmony-arm64` (static) and a distinct
   `openharmony-arm64-<flavor>` for app-local; or
2. an SDK-side MSBuild step that swaps `libSystem.Security.Cryptography.Native.OpenSsl.so`
   and adds/removes the app-local libs from the publish output.

Option 1 is cleaner for restore/selection; option 2 avoids a second RID but
makes the pack content depend on a property.

### 3.2 Selection

- MSBuild/publish property: `OpenHarmonyOpenSslMode=static|app-local`
  (default `static`).
- The selected runtime pack carries exactly one shim; the app-local pack also
  carries/expects the app-local libs.
- HAP: libs under `libs/<abi>/`; shell: sibling directory; both resolved from
  the app directory, not `LD_LIBRARY_PATH`/CWD.
- No runtime env switch inside one binary: the static shim cannot "become"
  dynamic; the variant is chosen at build/pack time.

### 3.3 Packaging and safety

- Mixed-mode negative test: a HAP with both the static shim and app-local libs
  must be rejected.
- SoInfo/signing covers `libs/<abi>/**`; no unsigned libs.
- Installer/audit understand the mode; `SHA256SUMS` covers the libs.
- AOT: two recipes — static archive (current) and app-local dynamic loading;
  no mixed mode.
- Default app template/kit stays static.

### 3.4 CVE ownership

- Static: the SDK release owner (runbook, `-rN`).
- App-local: the app publisher; must monitor OpenSSL, replace both libs, run
  the self-check and TLS matrix.
- A dual-support release must document both; a user choosing app-local must
  not assume the SDK will patch the libs.

### 3.5 Validation

- Static matrix: current crypto/TLS/MTP/JIT/AOT gates.
- App-local matrix: same TLS matrix + loader/self-check/CVE drill.
- Mixed-mode negative test.
- Per-app selection test: the same app source published in both modes.
- Performance/size report for both.

### 3.6 Interaction with the X.509 opt-in

Two different choices, do not conflate them:

| Choice | Level | Mechanism |
| --- | --- | --- |
| OpenSSL static vs app-local | build/pack | `OpenHarmonyOpenSslMode` / RID flavor |
| OH X.509 vs OpenSSL verification | runtime, per process | `DOTNET_OPENHARMONY_X509_BACKEND` |

The X.509 opt-in is a code path inside whichever shim is shipped, so it is
orthogonal: the app-local shim must also contain the OH path if the app wants
both. The 2x2 matrix is:

| Packaging \ Verification | OpenSSL X.509 | OH X.509 (`ohos`) |
| --- | --- | --- |
| static | current | 11.0.2 experiment |
| app-local | allowed, but no trigger today | allowed, but no trigger today |

## 4. Cost / benefit

Benefits of dual support:

- Apps that need CVE fixes without an SDK release can opt in.
- Internal/enterprise apps can pin an OpenSSL version.
- The static default stays for everyone else.

Costs:

- Two runtime packs/shim variants, two matrices, two support stories.
- More signing/packaging surface and a larger HAP for app-local.
- CVE ownership ambiguity unless the docs are explicit.
- AOT has two recipes.
- No startup/memory gain; the only real benefit is CVE/pin decoupling.

## 5. Recommendation

1. **11.0.2:** do **not** dual-ship app-local. Keep static 3.5.10 and the CVE
   dry run; the dynamic trigger is not met.
2. **Build the PAL** (`PalTls_*` + static backend) now; it is the prerequisite
   for both and does not change behavior.
3. **12.0:** support both at the build/pack level, **static default**,
   app-local opt-in only after the G1–G9 gates in
   `2026-12-11-ohos-dynamic-openssl-switch-conditions.md`.
4. **Never** run static + dynamic OpenSSL in one process; choose one at
   startup. Do not silently fall back from app-local to static.
5. Ship the app-local pack as a separate, explicit variant (or a workload
   option), not as an extra file in the default SDK.

## 6. Exit criteria for dual support

- PAL with both backends; static unchanged.
- Two packs/shims; mixed-mode rejected by test.
- Static and app-local TLS matrices green (including mTLS/ALPN/CA/negative).
- CVE drill on app-local (replace libs without SDK rebuild).
- Performance/size within budget; docs and CVE ownership clear.
- Default selection remains static; app-local is opt-in.
