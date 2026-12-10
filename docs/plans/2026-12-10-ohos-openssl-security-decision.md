# OpenHarmony OpenSSL security and version decision record

**Date:** 2026-12-10
**Status:** decision record; 11.0.1 is frozen, 11.0.2 will use OpenSSL 3.5.10 LTS + ICU 75.1.
**Related:** `2026-11-30-ohos-dynamic-openssl-decision.md`,
`2026-11-03-openssl-ohos-support.md`,
`2026-11-04-ohos-nativeaot-static-openssl.md`,
`2026-09-23-ohos-tls-policy.md`.

## 1. Why this record exists

Three separate questions had accumulated:

1. What did upstream reviewers say about OpenSSL linking and security?
2. What was explored for dynamic/app-local OpenSSL, and why was it frozen?
3. Which OpenSSL/ICU version should the 11.0.x servicing line and the
   runtime-community image use now that 3.6.5 is end-of-life?

This record consolidates the answers. It does not change the already-published
11.0.1 assets.

## 2. Upstream review opinions

### 2.1 Static linking is a security-update problem

In `dotnet/runtime#136194` (merged native library fixes), reviewer `bartonjs`
wrote, in substance:

> static linking OpenSSL is bad for two reasons: no security updates unless you
> rebuild, and redistribution/export considerations. It is the same as
> redistributing. If an official OpenHarmony .NET SDK builds with static linking
> for OpenSSL, that's a problem.

The review did not require changing the fork in that PR (static linking policy
was explicitly out of scope), but it established the long-term constraint:

- Every OpenSSL CVE requires rebuilding and republishing the SDK/runtime.
- Static linking is redistribution, with license/notice/export obligations.
- A static-only design is acceptable for a fork/best-effort port, but not a
  good answer for an officially supported platform.

### 2.2 Long-term direction: OH_Crypto, not just OpenSSL loading

The same thread explored an `OH_Crypto`-backed
`System.Security.Cryptography` provider as the medium/long-term answer.
Current OH_Crypto does not cover X.509 chain validation, ASN.1/BIO/EVP,
PKCS#7/CMS/OCSP or TLS, so OpenSSL remains required short-term. OH_Crypto is a
future optimization, not a drop-in replacement today.

### 2.3 Platform OpenSSL is an inner API; apps bring their own

`am11` explained in the same review:

- OpenHarmony's `libssl_openssl.z.so` / `libcrypto_openssl.z.so` are hidden
  platform inner APIs, not the app-facing NDK.
- There is no system `libssl.so.3` for either a HAP or a shell-launched
  `dotnet exec`.
- A HAP resolves the developer's `libs/<abi>/libssl.so.3` by normal soname; a
  shell `dotnet exec` is the secondary case that needs the sibling fallback.

`krwq` added the concrete loader requirement: `libssl.so.3` itself needs
`libcrypto.so.3`, so the sibling path must resolve both from the same directory
without relying on `LD_LIBRARY_PATH`.

### 2.4 Loader fallback was accepted, static policy was not

The final `#136194` scope kept the sibling fallback only; it did not claim to
solve the static-linking policy. The remaining security/design items were left
for separate work: static-linking policy, OH_Crypto backend, and CA-store
packaging. See `2026-11-03-openssl-ohos-support.md` §5.3.

## 3. Local security findings

### 3.1 H-C3: bare-name dlopen (CWE-427)

`2026-09-23-ohos-security-scan-2.md`:

- The original shim used `dlopen("libssl.so.3")`, so `LD_LIBRARY_PATH`, the app
  library directory, or another same-named library could become the process
  TLS provider.
- Severity: low/hardening, CWE-427; reproduced at build/binary level.
- Fix: OpenHarmony resolves only `<shim-directory>/libssl.so.3` by absolute
  path and fails closed; no bare-name fallback. A `-linkstaticopenssl` switch
  was added as the explicit alternative.

### 3.2 Relative `dli_fname` could still use the CWD

`docs/plans/scans/2026-10-14/report-na-native-libs.md` §5 found that
`GetSiblingLibraryPath` assumed `dladdr().dli_fname` was absolute. A NativeAOT
app launched as `./app` could produce a relative path and let the CWD choose
the OpenSSL library.

Current `opensslshim.c` now rejects a non-absolute `dli_fname`:

```c
if (info.dli_fname[0] != '/')
{
    return -1;
}
```

and prints “cannot determine an absolute path ... refusing to open by name”.

### 3.3 OpenSSL 3.3.1 static shim double free

`sdk-ohos/docs/ohos-maui-ga-freeze.md`:

- Parallel `SHA256`/`SHA512`, RSA, `CertificateRequest` and `X509Chain` work
  triggered a SIGTRAP/jemalloc double free with the **3.3.1 static shim**.
- Sequential crypto and single HTTPS/RSA operations passed; a cold
  `dotnet restore` reproduced it in MSBuild.
- SDK 11.0.101 / runtime 11.0.1 with 3.3.1 also reproduced it, so it was not a
  servicing-only defect.

Two fixes were explored:

1. a global recursive crypto mutex (`pal_lock.c`, `CryptoNative_Lock/Unlock`);
2. OpenSSL 3.6.5 static with no global lock.

The final GA shim is **OpenSSL 3.6.5 static, no `pal_lock`, no global lock**;
parallel `hashpar` / `x509par` passed 3/3. This is the baseline behavior any
replacement OpenSSL (including 3.5.10) must re-validate.

> **Update (2026-12-10):** §3.5 records a jemalloc fault on 3.6.5 under a
> stronger parallel probe. It did not reproduce under a later stress rerun, so
> it is not a confirmed 3.6.5-only regression; 3.5.10 passes the probe and the
> r4 gate keeps it. The lifecycle argument for 3.5.10 is unchanged.

### 3.4 AOT pack: shim vs direct static archive

`2026-09-30-rc2-aotpack-openssl-shim-fix.md` and
`2026-10-03-ohos-aotpack-structural.md`:

- The shared `.so` can link OpenSSL statically, but the NativeAOT static
  archive cannot simply drop the dlopen shim: ilc does not link
  `libssl.a`/`libcrypto.a`, leaving hundreds of unresolved `EVP_*`/`X509_*`
  symbols and a device `dlopen` failure.
- The structural fix split the object libraries: shared `.so` uses direct
  static OpenSSL; AOT `.a` keeps the shim. Apps can opt into the direct archive
  with `OpenHarmonyStaticOpenSsl=true` and a builder-supplied
  `OpenHarmonyStaticOpenSslDir`.

This is why the runtime pack still ships a shim archive and why the AOT gate
must use an explicit static OpenSSL layout.

### 3.5 Stronger parallel crypto probe (2026-12-10)

The 3.6.5 no-lock shim was re-tested with a stronger probe than the original
`hashpar`/`x509par` sequence: several threads, each performing RSA-2048 key
generation plus public-key export / `CertificateRequest` / PKCS#12 round-trip
in a loop.

The GA 11.0.1 root (3.6.5, no `CryptoNative_Lock`) produced a jemalloc double
free and two hangs during the first run:

| Probe | First run | Stress rerun (same 3.6.5 shim) |
| --- | --- | --- |
| `exportpar 2 8` (`RSA.Create` + `ExportSubjectPublicKeyInfo`) | SIGSEGV / core dump | pass |
| `keygenpar 2 4` (keygen + SKI + PFX) | deadlock | pass |
| `x509par 8` | SIGSEGV or hang | pass |
| `keyonly`, `shaonly`, `hashpar` | pass | pass |

Fault log excerpt:

```text
Reason:Signal:SIGTRAP(TRAP_BRKPT)
#00 ... ld-musl-aarch64.so.1(je_arena_dalloc_small)
#01 ... ld-musl-aarch64.so.1(je_arena_ralloc)
#04 ... libSystem.Security.Cryptography.Native.OpenSsl.so
```

**The failure is not deterministic.** A later stress run on the same 3.6.5
shim passed `exportpar 8 64` 5/5 and `keygenpar 8 32` 2/2. The host had only
~0.8–1 GB free of 31 GB during the failing window and Roslyn also crashed
then, so memory pressure is a plausible co-factor. This is **not** evidence of
a confirmed 3.6.5-only regression.

A 3.5.10 static shim built from the same shim sources passed the matrix:

- `x509par 8` 3/3 runs,
- `keygenpar 4 8` and `keygenpar 8 4`,
- `exportpar 8 16` and `exportpar 8 32` 3/3,
- `hashpar 8`.

Conclusions:

- Keep the stronger probe in the r4 gate; the original sequential
  `x509par 3/3` did not exercise concurrent public-key export.
- Validate the **published** 3.5.10 shim with the probe, on a host with
  enough free memory, and record the result.
- Do not describe 3.5.10 as fixing a confirmed 3.6.5 crash; the lifecycle
  argument (3.5.10 LTS to 2030-04-08 vs 3.6.5 EOL 2026-11-01) remains the
  primary reason for r4.

## 4. Dynamic/app-local OpenSSL exploration

`2026-11-30-ohos-dynamic-openssl-decision.md` records a completed spike with
three variants vs the static baseline. Seven cold starts per variant:

| Variant | HAP bytes | Start median | RSA | TLS |
|---|---:|---:|---|---|
| static-jit | 124,505,570 | 771 ms | 7/7 | 7/7 |
| dynamic-jit | 123,126,006 | 755 ms | 7/7 | 7/7 |
| dynamic-aot | 12,760,274 | 767 ms | 7/7 | 7/7 |
| static-aot | 14,693,155 | 775 ms | 7/7 | 7/7 |

Findings:

- No meaningful startup advantage (~20 ms median).
- Dynamic JIT HAP is only 1.38 MB smaller; uncompressed libs are 2.46 MB
  larger.
- Dynamic requires shipping/signing `libssl.so.3`, `libcrypto.so.3` and a
  dynamic shim, adding CVE and ABI responsibility.
- Decision: **frozen**. GA stays static 3.6.5; dynamic app-local remains a
  fork-only opt-in candidate, not a default packaging path and not an upstream
  submission.

Re-open only if there is a concrete requirement to fix an OpenSSL CVE or pin a
version without shipping a new SDK. The minimal design boundary is:

1. `OpenHarmonyOpenSslMode=static|app-local`, default static;
2. fixed libssl/libcrypto versions + SHA256, SONAME/RUNPATH checks, no mixed
   static shim;
3. runtime `OPENSSL_version` + RSA/TLS self-check, fail closed;
4. a separate device CI job; GA gates remain static;
5. CVE runbook, license/notice and ABI policy.

## 5. Version lifecycle and choice

### 5.1 OpenSSL

As of 2026-12-10:

| Version | Type | Supported until | Status |
|---|---|---:|---|
| 3.3.1 | Non-LTS | 2026-04-09 | EOL |
| **3.5.10** | **LTS** | **2030-04-08** | supported; 2026-12-01 release |
| 3.6.5 | Non-LTS | 2026-11-01 | EOL |
| 4.0 | Non-LTS | 2027-05-14 | supported |
| 4.1 | Non-LTS | 2027-11-23 | latest |
| 4.2 | LTS | ~2032 | planned 2027-04 |

Consequences:

- 3.3.1 (prereqs image) and 3.6.5 (11.0.1 release) are both EOL.
- 3.5.10 is the only current public LTS and covers .NET 11/12.
- 4.1 is not LTS and would force another migration by late 2027; 4.2 LTS is the
  next long-term jump.

**Decision:** use **OpenSSL 3.5.10 LTS** for 11.0.2 and future servicing.
Static linking remains for 11.0.x, with the upstream security caveat documented;
the long-term security path is dynamic app-local or OH_Crypto.

### 5.2 ICU

ICU upstream has **no LTS program**. 75.1 (2024-04-17) is a normal release with
a `maint/maint-75` branch; critical fixes are backported on demand. Latest is
79.1 (2026-10-22); 78.3 (2026-03-17) is the previous patch line.

- OpenHarmony uses `DOTNET_SYSTEM_GLOBALIZATION_INVARIANT=1`; ICU is mainly a
  build-time `System.Globalization.Native` dependency, not a runtime-critical
  path.
- Review comment in prereqs #1786: another maintained ICU pair would work; the
  loader accepts major >= 60.
- 75.1 matches the current 11.0.1 release and is the lowest-risk baseline.
- 12.0 can evaluate 78.3 or 79.1 separately; 79.1 source is named
  `icu4c-79.1-sources.tgz` (not the old `-src.tgz` pattern).

**Decision:** keep **ICU 75.1** for 11.0.x; evaluate 78.3/79.1 for 12.0.

## 6. Image and release actions

### 6.1 prereqs image #1786 / follow-up #1863

- #1786 merged with 6.0 SDK (intentional for the 11.0 leg; 7.0 is a separate
  validation axis), OpenSSL 3.3.1, ICU 75.1.
- #1863 currently addresses NOTICE paths and mirror defaults but still uses
  3.3.1/75.1.
- `netcorenativeassets` currently contains only:
  - `ohos-sdk-windows_linux-public-6.0.tar.gz`
  - `openssl-3.3.1.tar.gz`
  - `icu4c-75_1-src.tgz`
- `openssl-3.5.10.tar.gz` is **not uploaded** (404). Expected path:
  `.../external/OpenHarmony/openssl-3.5.10.tar.gz`, SHA256
  `809c73022dfbda5dc7c6c6908cb838d59cbbace61c02f4e6b5cbf0b3c456ca03`.

Recommended: hold #1863 as the final image change until 3.5.10 is mirrored, or
merge it only as an interim NOTICE/mirror fix with an explicit 3.5.10 follow-up.
Do not present 3.3.1 as the final image version.

### 6.2 11.0.2

**Validation status (2026-12-10):** a full 11.0.1 build from
`test/ohos-11.0.1-openssl-3.5.10` (OpenSSL 3.5.10, ICU 75.1, toolchain guard
minimum 3.5.10) succeeded in `sdk-ohos` run `48534020093`. Device gates are the
remaining step; do not publish 3.5.10 assets before they pass.

- Change `OPENSSL_VERSION/OPENSSL_SHA256` to 3.5.10 and keep ICU 75.1.
- Rebuild runtime/ASP.NET Core/SDK/AOT/workload with 3.5.10.
- Run the device matrix with additional **parallel crypto** probes:
  - `hashpar` (parallel SHA-256/SHA-512)
  - `x509par` (parallel RSA/X509/chain)
  - TLS + system CA store
  - MTP + JIT + NativeAOT
- Validate that no global crypto lock is needed; if parallel crypto fails, do
  not silently add a lock—compare with 3.6.5 and treat it as a release blocker.

### 6.3 runtime #136206

After the image is rebuilt with the chosen OpenSSL:

1. update the image digest in #136206;
2. ask a maintainer to run `/azp run runtime-community`;
3. get approval.

The static-linking security concern remains a documented fork risk until a
dynamic or OH_Crypto path is productized.

## 7. Open questions for the maintainer

1. Is 11.0.x intended as a best-effort fork release or an officially supported
   platform? The answer determines whether static OpenSSL can remain the GA
   default.
2. If official support is required, which path is acceptable first: dynamic
   app-local OpenSSL or an OH_Crypto-backed provider?
3. Is the 11.0.1 3.6.5 EOL state acceptable until 11.0.2, or is an `-r4`
   refresh to 3.5.10 required by security policy?
4. For the prereqs image, do we wait for the 3.5.10 mirror upload (recommended)
   or merge #1863 as an interim 3.3.1 image?

## 8. References

- Upstream: `dotnet/runtime#136194`, `#135840`, `#136185`, `#136206`;
  `dotnet/dotnet-buildtools-prereqs-docker#1786`, `#1863`.
- Local: `2026-09-23-ohos-tls-policy.md`,
  `2026-09-23-ohos-security-scan-2.md`,
  `docs/plans/scans/2026-10-14/report-na-native-libs.md`,
  `2026-09-30-rc2-aotpack-openssl-shim-fix.md`,
  `2026-10-03-ohos-aotpack-structural.md`,
  `2026-11-03-openssl-ohos-support.md`,
  `2026-11-04-ohos-nativeaot-static-openssl.md`,
  `2026-11-30-ohos-dynamic-openssl-decision.md`.
- SDK security history: `sdk-ohos/docs/ohos-maui-ga-freeze.md`,
  `sdk-ohos/docs/ohos-ci-container-builds.md`.
