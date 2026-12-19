# Draft: dotnet/arcade NativeAotSupported OpenHarmony removal PR

**Status:** prepared, **not submitted** (waiting for `dotnet/runtime#139497` maintainer feedback/merge).
**Draft date:** 2026-12-19.

## Branch

- Fork: `springmin/arcade`
- Branch: `fix/nativeaot-openharmony-removal-upstream`
- Commit: `d2322583044d296a5ec4a8e563e003f8b987040d`
- Base: `dotnet/arcade@main` `4ce75c140abbd869095ed55456da82fb822acf88` (verified current on 2026-12-19)
- Diff: one line removed in `eng/common/native/NativeAotSupported.props`:

```diff
       '$(TargetOS)' != 'solaris' and
-      '$(TargetOS)' != 'openharmony'
```

No fork-only properties or other changes are included. No upstream PR has been opened.

## Suggested PR title

`NativeAotSupported: remove OpenHarmony unsupported entry`

## Suggested PR body

```markdown
OpenHarmony NativeAOT is now functional, so remove the temporary
`'$(TargetOS)' != 'openharmony'` entry added by #17723 from the
`NativeAotSupported` unsupported-OS list.

### Context

- `dotnet/runtime#132953` added the OpenHarmony build infrastructure and RID.
- `dotnet/runtime#136185` added NativeAOT and pack integration.
- `dotnet/runtime#139493` (ICU loader) and `dotnet/runtime#139498` (ILCompiler
  native sources for non-mobile ELF hosts) are merged.
- `dotnet/runtime#139497` aligns the NativeAOT static OpenSSL crypto archive
  with the regular CoreCLR configuration (`FEATURE_DISTRO_AGNOSTIC_SSL=0`) and
  reuses the runtime-pack archive on OpenHarmony. (Update status link if merged
  before submission.)
- `dotnet/arcade#17907` was closed in favor of removing OpenHarmony from the
  unsupported list entirely rather than extending the denylist.

### Validation

- OpenHarmony runtime standard `allpacks` + consumer PublishAot CI run
  `springmin/runtime-ohos` `50489877861` passed; runtime pack static crypto
  archive is direct (no `opensslshim.c.o`) and consumer E2E published with
  `PublishAot=true`.
- SDK standard product build (`runtime feed -> aspnetcore -> SDK`) run
  `springmin/sdk-ohos` `50494228448` passed; SDK tarball SHA-256
  `a3c25061558d325aaafb9b270a69e32e9c222de4b493ed72969f2503e7a0f0af`.
- Fresh-artifact clean-machine NativeAOT matrix passed: restored runtime-pack
  archive is direct; AArch64 output links only `libc.so` and statically embeds
  OpenSSL 3.5.10 LTS.
- Active consumer branches (runtime/sdk/aspnetcore/maui) have no OpenHarmony
  `NativeAotSupported=false` overrides, and all evaluate `NativeAotSupported=true`
  for `TargetOS=openharmony` and OpenHarmony RID forms.

### Related

- `dotnet/runtime#139424` and `dotnet/sdk#57618` are independent ReadyToRun /
  Crossgen2 target-OS list cleanups; OpenHarmony is already recognized by merged
  `dotnet/runtime#137328` and `dotnet/sdk#56732`, so they do not gate this
  removal.
- `dotnet/dotnet-buildtools-prereqs-docker#1863` tracks the upstream OpenSSL
  3.5.10/PIC prereqs image follow-up.

> [!NOTE]
> This PR was authored with AI assistance (agent tooling) under the author's direction.
```

## Submission checklist (before opening)

1. Wait for `dotnet/runtime#139497` maintainer LGTM/merge (or explicit maintainer
   confirmation that the fork validation is sufficient).
2. Confirm `dotnet/arcade@main` still has the OpenHarmony entry and the branch
   still applies cleanly; recreate/refresh the fork branch from current main if
   needed.
3. Open a single one-line PR; paste the current run/artifact links and update
   `#139497` status in the body.
4. Do not include fork-only `StaticOpenSslCryptoArchive`,
   `FEATURE_DISTRO_AGNOSTIC_SSL_STATIC`, static OpenSSL distribution, or HAP
   changes.
