# Upstream-first cleanup: local validation and PR gate

**Date:** 2026-12-11
**Scope:** #17723, GSSAPI (#135840/#136194), SignalR/Kestrel (#70527/#70737)
**Rule:** prefer the merged upstream solution; keep only a documented, minimal
local exception when the upstream change does not cover the 11.0.2 servicing
branch.

## 1. #17723 — local sync done, not pushed

`dotnet/arcade#17723` merged 2026-10-26, approved by `akoeplinger`; it adds
`'$(TargetOS)' != 'openharmony'` to `eng/common/native/NativeAotSupported.props`.

Local commits on the 11.0.2 branches (not pushed yet):

| Repo | Commit |
| --- | --- |
| runtime `release/ohos-11.0.2` | `e531101d22b` |
| aspnetcore `release/ohos-11.0.2` | `3be9cf7d6e` |
| sdk `release/ohos-11.0.102` | `babecf57b8` |

The cross-build hardcodes remain:

- runtime `eng/Subsets.props` `TargetsOpenHarmony != true`;
- aspnet `Directory.Build.props` `TargetOsName`/RID guard;
- sdk `Directory.Build.props` `OSName == openharmony` guard.

Local evaluation with the real props (MSBuild 11.0.101):

| TargetOS | NativeAotSupported |
| --- | --- |
| `openharmony` | empty/false |
| `linux` | **true** |

This confirms the cross build (`TargetOS=linux`, `OSName=openharmony`) is not
covered by #17723; 12.0 has #17723 **and** keeps the same hardcodes.

## 2. SignalR/Kestrel — upstream codeflow already replaced the temporary port

- `#70527` closed by maintainer **BrennanConroy** on 2026-11-12.
- The manual backport had an unresolved **P2**: the client sent the refresh
  token only in `X-SignalR-Connection-Token`, while the frozen release/11.0
  server read only `Request.Query["id"]` -> `400 missing_connection_token`.
- The official path was the automatic VMR/codeflow:
  - `#70737` merged `release/11.0` on 2026-11-23;
  - `#70578` added the Kestrel literal-`#` rejection on `main`;
  - `#70587`/source updates followed.

Local diff vs `upstream/release/11.0`:

| Path | Diff |
| --- | --- |
| `UserIdentitySnapshot.cs` | **identical** |
| `HttpConnection.cs` | **identical** |
| SignalR tree | 4 files, +59/-1 (other fork work: auth-scheme guard/test) |
| Kestrel tree | 28 files, +1091/-132 (fork `EnableChunkedExtensions` + tests) |

The temporary port is now a **historical commit only**; the content is
upstream. No SignalR cleanup commit is required. The remaining SignalR diff is
not the temporary port (it is the local auth-scheme guard/test and test
un-quarantine); the Kestrel diff is the fork-only `EnableChunkedExtensions`
feature.

## 3. GSSAPI — upstream closed the stub PR, then chose "skip the library"

- `#135840` **closed by the author** (springmin) on 2026-10-21:
  "Superseded by #136194".
- `#136194` merged to **main** (not `release/11.0`), 30 review comments,
  approved by `am11` and area owners. Its OpenHarmony approach is:
  - `src/native/libs/CMakeLists.txt`: skip `System.Net.Security.Native` and
    only build `System.Security.Cryptography.Native`;
  - NativeAOT: exclude `System.Net.Security.Native` for `openharmony`.
- 12.0 uses that upstream approach (no GSSAPI stub).
- 11.0.2 still builds `System.Net.Security.Native` and links
  `pal_gssapi_ohos_stub.c`; its NativeAOT targets **already** exclude the
  library for `openharmony`. The stub gives JIT `Negotiate` a clean
  "not supported" instead of a load failure.

Recommendation for 11.0.2: **keep the stub as a documented servicing
exception**, unless a native/JIT test proves the upstream skip is safe for
11.0.2. The full 11.0.2 build is currently blocked on the missing 11.0.2
bootstrap runtime, so the skip cannot be validated yet.

## 4. Build blocker (validation limit)

Stage 1 stopped at:

```text
framework_version=11.0.2
eng/illink.targets(267,5): error MSB6006: "dotnet" exited with code 150
```

`.dotnet/shared/Microsoft.NETCore.App` has only `11.0.0`; `.dotnet/packs/
Microsoft.NETCore.App.Ref` has only `11.0.0`. The 11.0.2 validation build
needs the official 11.0.2 runtime/ref packs (expected 2027-01-12). A symlink
`11.0.2 -> 11.0.0` would be a non-release hack and is not recommended for a
release decision.

## 5. Proposed upstream PRs — need confirmation

1. **dotnet/arcade follow-up**: make `NativeAotSupported.props` recognize
   `OSName`/`RuntimeIdentifier` in addition to `TargetOS`, so cross builds
   (`TargetOS=linux`, `OSName=openharmony`) do not need a local hardcode.
   Evidence: #17723 + 12.0 still needs the hardcodes; the MSBuild evaluation
   above.
2. **dotnet/runtime release/11.0**: backport #136194's CMake
   `System.Net.Security.Native` skip (only if the project wants the upstream
   skip on 11.0.2; otherwise keep the stub).
3. **SignalR**: no new PR for #70527; it is superseded by #70737. If the local
   `EnsureNoAuthenticationSchemeSpecified` change is a main-only fix, it can be
   a separate backport candidate after checking its upstream commit.

No upstream PR has been opened. The #17723 fork commits are local and not
pushed.
