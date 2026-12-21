# API 20/23 X.509 fallback matrix

Regression fixtures for the opt-in OpenHarmony X.509 backend on API 20/23
where `OH_NetStack_CreateAndVerifySortedCertChain` is absent:

- `fake_net_ssl.c` builds a test-only `libnet_ssl.so` exporting only
  `OH_NetStack_CertVerification` (no sorted-chain symbol);
- `gen-certs.sh` creates self-signed/direct/three-level/untrusted fixtures
  and copies the static 2020-2021 `fixtures/` expired certificate pair;
- `probe/` builds a net11 managed `X509Chain` probe run on the 12.0
  self-contained runtime;
- `container-cases.sh` runs self/direct/multilevel/untrusted/expired-mapping
  cases inside a DockerHarmony container;
- `run-dockerharmony-matrix.sh` builds the probe, downloads the pinned
  workload bundle + minimal SDK, extracts the runtime/ICU/muxer, and runs all
  cases on the API 20, 23 and 26 images.

The `shim-ohos-check.yml` workflow builds the current crypto shim and the fake
`libnet_ssl.so` in its cross-build job, then runs this matrix on
`ubuntu-24.04-arm` for commits on `feature/openharmony`. Locally, pass the
built shim and fake library explicitly:

```sh
bash scripts/ohos-x509-fallback/run-dockerharmony-matrix.sh \
  --shim artifacts/bin/native/net12.0-openharmony-aotstatic-arm64/System.Security.Cryptography.Native/libSystem.Security.Cryptography.Native.OpenSsl.so \
  --fake-lib /path/to/libnet_ssl.so
```
