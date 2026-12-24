# L4 decision packet — OpenHarmony GSSAPI / Kerberos support

**Date:** 2026-12-24  
**Status:** decision packet for product/platform confirmation; no code or upstream PR change.  
**Related:** `2026-12-21-ohos-openbsd-model-reassessment-api20-23-26.md` (L4),
`2026-12-22-ohos-longterm-platform-schedule.md`.

## Decision requested

Does any OpenHarmony product/scenario require integrated Windows-style
**Negotiate / Kerberos / GSSAPI** authentication?

- **Option A — No product requirement:** formally record GSSAPI/Kerberos as unsupported on
  OpenHarmony and rely on managed NTLM/basic/other HTTP auth fallback where applicable.
- **Option B — Required:** fund the dependency and cross-build work to provide native
  `System.Net.Security.Native` GSSAPI support on OpenHarmony.

## Facts / current state

- `System.Net.Security.Native` is skipped for OpenHarmony: `extra_libs.cmake` sets
  `LIBGSS=""` because the OpenHarmony NDK/sysroot has no `krb5`/`gssapi` libraries, and
  `eng/Subsets.props` / `Native.Unix.targets` omit the library for OpenHarmony.
- Managed NTLM fallback exists for some HTTP authentication paths, but full Kerberos/Negotiate
  single sign-on is unavailable.
- A local MIT/Heimdal development environment exists on the host, but there is no OpenHarmony
  target build/packaging or device-validated Kerberos path.
- Adding it is a platform-asset/ownership decision: kerberos/GSSAPI libraries would need an
  OpenHarmony cross-build (static or app-local), runtime pack/workload asset staging, trust/keytab
  configuration, and device/tests; it is not a small managed-only change.

## Options and trade-offs

| Option | Pros | Cons / requirements |
| --- | --- | --- |
| **A. Declare unsupported** | Zero release delay; clear support matrix; no new native dependency/CVE surface; no upstream change | No Kerberos/SSO for OpenHarmony apps; NTLM/managed fallback may be insufficient for enterprise/Kerberos-only services |
| **B. Implement native GSSAPI/Kerberos** | Completes Negotiate/Kerberos parity with Linux/macOS/OpenBSD | 4–6+ week dependency cross-build + test work; needs product requirement, krb5/gssapi target packages, keytab/KDC test environment, release asset ownership; upstream changes only after generic evidence |

## Recommendation

**Default to Option A (documented unsupported) unless a concrete product requirement is
confirmed.**

- Add GSSAPI/Kerberos to the OpenHarmony support matrix as explicitly unsupported, with the
  existing managed NTLM fallback noted; do not let apps assume Negotiate succeeds.
- If product confirms a real Kerberos requirement, run a bounded 4–6 week spike: cross-build
  MIT/Heimdal `libgssapi`/`libkrb5` for OpenHarmony (asset policy in workload/fork), build
  `System.Net.Security.Native`, add KDC/SPNEGO tests, and only then propose generic upstream
  wiring.
- Do **not** add a fake GSSAPI shim or bundle a fork-only implementation inside upstream core
  without product demand and generic tests.

## Owner / timeline / exit gate

- **Decision owner:** product/platform owner (requirement) + runtime native/fork maintainer.
- **Timeline:** product decision 2027-01–02; if yes, cross-build/validation 2027-02–04.
- **Exit gate:** **No** -> support matrix marks GSSAPI/Kerberos unsupported; **Yes** -> target
  build + device/KDC test evidence recorded and asset ownership decided.
