# OpenHarmony API 20-26 verification with DockerHarmony

**Date:** 2026-12-19
**Status:** Validated (2026-12-19, QEMU TCG + Podman; raw evidence in
`qemu-alpine-podman/matrix/RESULTS.md`).
**Goal:** close the userland/loader part of the API 20-26 verification gap recorded in
`2026-12-17-ohos-target-icu-e2e.md`: API 26 is covered on the MateBook (HarmonyOS 7.0.0.130),
but API 20 and the API 23 band boundary have only been exercised through an API 26 device
(ICU 72.1 override) and need API-accurate userlands.

**Source:** <https://github.com/hqzing/dockerharmony> (MIT) packages the OpenHarmony mini
rootfs as a Docker image and runs it on the host Linux kernel.

## Image mapping

OpenHarmony release notes give the API version; the ICU band comes from
`2026-12-17-ohos-fork-only-ledger.md` (band 20 -> ICU 72, band 26 -> ICU 74, boundary at
API 23).

| Docker tag | OpenHarmony release | API | ICU band | Architecture |
| --- | --- | --- | --- | --- |
| `6.0` | OpenHarmony 6.0 Release | 20 | ICU 72.1 (`OpenHarmony-v6.0.0.1-Release`) | arm64 only |
| `6.1` | OpenHarmony 6.1 Release | 23 | ICU 74.2 (`OpenHarmony-v6.1-Release`) | arm64 only |
| `7.0` / `latest` | OpenHarmony 7.0 Release | 26 | ICU 74.2 | arm64 only |
| `main` | built from the repository main branch (`common.sh` pins `7.0-Release`) | 26 | ICU 74.2 | arm64 + amd64 |

API versions: OpenHarmony 6.0 Release = API Version 20, 6.1 Release = API Version 23,
7.0 Release = API Version 26.

## What the image contains

`build-rootfs.sh` on `main` installs musl, toybox, mksh (`/bin/sh`), OpenSSL shared
(`libcrypto_openssl.z.so`, `libssl_openssl.z.so`), zlib, libselinux, pcre2, libc++,
curl, and two NDK stubs (`libtime_service_ndk.so`, `libdeviceinfo_ndk.z.so`).
`/system/lib64` is a symlink to `/lib64`.

It does **not** contain:

- ICU (`libhmicuuc.z.so`, `libhmicui18n.z.so`, `icudt*.dat`) - must be mounted per band;
- Ability/ArkUI runtime, HAP installer, hdc, notification/WorkScheduler/certificate
  store/clipboard/system services;
- OpenHarmony kernel or sandbox/seccomp policy (the kernel is the host Linux kernel).

## Setup

### Prebuilt images (recommended)

```sh
docker pull hqzing/dockerharmony:6.0   # API 20
docker pull hqzing/dockerharmony:6.1   # API 23
docker pull hqzing/dockerharmony:7.0   # API 26
docker run -itd --name ohos20 --platform linux/arm64 hqzing/dockerharmony:6.0
docker run -itd --name ohos23 --platform linux/arm64 hqzing/dockerharmony:6.1
docker run -itd --name ohos26 --platform linux/arm64 hqzing/dockerharmony:7.0
```

On an x86_64 host the release tags need QEMU binfmt (`qemu-aarch64`); use an arm64 runner
(for example GitHub Actions `ubuntu-24.04-arm`) for native speed. The `main` tag is also
published for amd64, but it is 7.0-Release (API 26) only.

### Injecting the system ICU

The OpenHarmony ICU loader (`pal_icushim.c`) does `dlopen("libhmicuuc.z.so")` and
`dlopen("libhmicui18n.z.so")` by name, then uses `ICU_DATA` for the data directory.
Mount or copy the release-matched pair and data into each container, for example to
`/lib64/` (the image maps `/system/lib64` there):

| Container | ICU band | Files |
| --- | --- | --- |
| `ohos20` | 72.1 | `libhmicuuc.z.so`, `libhmicui18n.z.so`, `icudt72l.dat` from the 6.0 workload assets |
| `ohos23` | 74.2 | `libhmicuuc.z.so`, `libhmicui18n.z.so`, `icudt74l.dat` from the 6.1 workload assets |
| `ohos26` | 74.2 | same 74.2 pair/data |

```sh
# host dir Icu72/ holds the three files
docker run --rm --platform linux/arm64 \
  -v /path/to/Icu72:/icu:ro \
  hqzing/dockerharmony:6.0 \
  sh -c 'cp /icu/libhmi*.z.so /lib64/ && ICU_DATA=/icu /work/probe'
```

### CI matrix (arm64 runner)

```yaml
jobs:
  api-matrix:
    strategy:
      matrix:
        include:
          - { tag: '6.0', api: 20, icu: 'Icu72' }
          - { tag: '6.1', api: 23, icu: 'Icu74' }
          - { tag: '7.0', api: 26, icu: 'Icu74' }
    runs-on: ubuntu-24.04-arm
    container:
      image: hqzing/dockerharmony:${{ matrix.tag }}
      volumes:
        - /opt/node24:/__e/node24:rw,rshared
    steps:
      - name: Setup node for actions
        run: |
          curl -L -O https://github.com/hqzing/ohos-node/releases/download/v24.2.0/node-v24.2.0-openharmony-arm64.tar.gz
          mkdir -p /__e/node24/bin /opt
          tar -zxf node-v24.2.0-openharmony-arm64.tar.gz -C /opt
          ln -s /opt/node-v24.2.0-openharmony-arm64/bin/node /__e/node24/bin/node
      - uses: actions/checkout@v5
      # mount ICU, copy/run the CLI probe
```

## What to run

1. **Native loader probe** (the same probe that reports `LoadICU=1`, `u_strlen=2`,
   `ucol_clone` on the device): copy the aarch64-linux-ohos binary into the container and
   run it with the band-matched ICU mounted, both with and without `ICU_DATA`.
2. **CLI console app built for the matching target** (`net11.0-openharmony20.0`,
   `-openharmony23.0`, `-openharmony26.0`), with app-local ICU assets absent so the
   system-ICU path is exercised. The existing `test/icu-probe` is a HAP and cannot run
   in this container; a CLI variant is needed.
3. Optional: the OHOS SDK `dotnet` CLI, to check `dotnet --info` and globalization on each
   API userland (validate its runtime dependencies first).

### Acceptance matrix

| API | Container | ICU | Expected |
| --- | --- | --- | --- |
| 20 | `6.0` | 72.1 | cultures=819, `LoadICU=1`, `u_strlen=2`, `ucol_clone` OK, no compat aliases |
| 23 | `6.1` | 74.2 | cultures=860 (band boundary at API 23 selects 74) |
| 26 | `7.0` | 74.2 | cultures=860, matches the API 26 device result |

Also check on each container: `DOTNET_ICU_VERSION_OVERRIDE=72` fallback, missing-data failure
path, and that no `libhmicuuc/libhmicui18n` compat aliases exist.

## Limitations

- Cannot install or run HAPs; no ArkUI/Ability, notifications, WorkScheduler, certificate
  store, clipboard, permissions/sandbox, or hdc. The physical API 20 device is still
  required for the full AP/OS (HAP) matrix.
- Host Linux kernel; seccomp and OHOS kernel-specific behavior are not reproduced.
- Release tags are arm64 only; amd64 is API 26 only.
- ICU is not in the image; it must be injected (or rebuilt in).
- Rebuilding images from source is heavy: Ubuntu 22.04 amd64, ~300 GB disk, ~71 GB of
  OpenHarmony sources; the `6.0`/`6.1` tags still use the older full rk3568 build script,
  while `7.0`/`main` use the minimal `build-components.sh`.
- At the time of this analysis the host could not reach Docker Hub or GHCR (connection
  timeout); a proxy/mirror or an arm64 CI runner is needed to pull the images.

## Validation results (adopted from qemu-alpine-podman/matrix/RESULTS.md)

The matrix was executed by a sibling session on the HarmonyOS host through QEMU 11.1.4 (aarch64
TCG) -> Alpine Linux 7.3.9 -> Podman 6.2.1 -> `ghcr.io/hqzing/dockerharmony:{6.0,6.1,7.0}`
(arm64). Images: `6.0` API 20 (image `62fefc5530d7`), `6.1` API 23 (`1bf320c42d48`), `7.0`
API 26 (`22e9b40c42ae`). Runtime under test: extracted minimal SDK 12 (`~/sdk12-minimal-test`,
workload pack `Microsoft.OpenHarmony.Sdk 1.0.5`, manifest 1.0.16); CLI probes were self-contained
`net12.0-openharmony20.0/23.0/26.0` and contained no app-local ICU.

- **Native ICU loader probe** (`loader-probe2`, glib from the SDK 12 runtime; canonical
  `libhmicuuc.z.so`/`libhmicui18n.z.so` only, no compat aliases): `6.0`/72.1, `6.1`/74.2 and
  `7.0`/74.2 all returned `LoadICU=1` with the matching `ICUVersion` and `u_strlen=2`,
  `ucol_clone=1` in both `direct` and `preload` modes. Crossover runs (`6.0`/74.2 and
  `6.1`/72.1) followed the injected ICU libraries (`74.2.0.0` / `72.1.0.0`), confirming the
  containers do not enforce the API band themselves.
- **CLI runtime smoke** (system ICU path, no app-local ICU in `/app`): all five runs returned
  `cli_rc=0`. API 20 (6.0) with ICU 72.1 reported `cultures=819`; API 23 (6.1) and API 26 (7.0)
  with ICU 74.2 reported `cultures=860`; the crossover runs tracked the same count rule
  (74.2 -> 860, 72.1 -> 819). Culture, number/currency/date, Turkish casing, normalization and
  IDN behavior all passed.
- **MSBuild band boundary** (SDK 12 minimal pack 1.0.5): API 20.0/22.0 evaluate
  `_OpenHarmonyApiBelow23=true`, ICU band `72` (`OpenHarmony-v6.0.0.1-Release`), platform
  Ref/Runtime band `20.0`, target API `60000020`; API 23.0/26.0 evaluate `_OpenHarmonyApiBelow23=false`,
  ICU band `74` (`OpenHarmony-v6.1-Release`), platform band `26.0`, target API `60101024`. The
  existing `OpenHarmony.ApiBands.props` / `OpenHarmony.Icu.targets` boundary at API 23 is
  confirmed. `_OpenHarmonyStageIcu` only runs for `OpenHarmonyHapPackage=true`, so CLI apps do
  not stage ICU assets (as intended).

This closes the API 20/23/26 userland and ICU-band selection part of the verification gap. The
full HAP/ArkUI/Ability matrix for API 20 still requires a physical API 20 device (an
API 20-target HAP is rejected by the API 26 device with `code:9568297`); the container does not
cover HAP install/launch or OHOS kernel/sandbox behavior.

## Decision / next steps

1. **Verified by container:** API 20/23/26 userland, native ICU loader direct/preload, CLI
   full-globalization path, and the API 23 ICU-band boundary.
2. Keep the physical API 20 device requirement for full HAP/ArkUI/Ability tests.
3. Optional follow-up: add the 3-tag arm64 CI matrix with ICU mounts (the Podman/QEMU evidence
   is recorded; no GitHub workflow was added in this cycle).
4. Optional follow-up: bake the ICU libraries into the images by extending
   `build-components.sh`/`build-rootfs.sh` if repeatable container-only runs are wanted.

## 2026-12-21 TZDIR and API 20/23 X.509 fallback regressions

Using the same QEMU/Podman VM and `6.0`/`6.1`/`7.0` images:

- **TZDIR bundle:** the 646-file zoneinfo tree (same tree packaged as the HAP
  `tzdata.zip`, 310,295 B) was mounted at `/tz` and the self-contained 12.0 CLI probe
  was run with `TZDIR=/tz` and band-matched ICU (`/icu72` or `/icu74`). All three
  userlands printed
  `TZPROBE tzdir=/tz id=Europe/Berlin offset=02:00:00 dst=True zones=419`.
- **API 20/23 X.509 fallback:** a test `libnet_ssl.so` exporting only the API 11
  single-certificate symbol was mounted under `/system/lib64/ndk`; the rebuilt
  `feature/openharmony` crypto shim was run with the managed X.509 probe. Self-signed
  and direct-root used the single-cert OH path; three-level chain and untrusted root
  fell back to OpenSSL with matching statuses; fake `2305010` mapped to
  `NotTimeValid`. See `2026-12-11-ohos-x509-api20-optin-plan.md` section 11.

A hosted `ubuntu-24.04-arm` GitHub Actions workflow
(`ohos-workload/.github/workflows/ohos-dockerharmony-matrix.yml`) now runs the
native ICU loader (direct/preload) and managed CLI/TZDIR smoke matrix against the
same three images using workload bundle `1.0.20` (`ci-openharmony-workload-12-r6`).
First hosted run `50774968502` passed on API 20/23/26 (ICU 72.1.0.0/74.2.0.0,
cultures 819/860/860, TZPROBE Europe/Berlin 02:00 DST=True).
