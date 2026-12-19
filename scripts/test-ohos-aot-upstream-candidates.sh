#!/usr/bin/env bash
# Validate the two upstream-ready NativeAOT changes without building the whole runtime:
#   1. Microsoft.NETCore.Native.Unix.targets StaticOpenSslLinking archive selection
#      (OpenHarmony reuses the runtime-pack direct archive; other Unix targets build locally)
#   2. ILCompiler native source packaging for TargetsOpenHarmony
#
# Usage:
#   scripts/test-ohos-aot-upstream-candidates.sh [--repo <runtime checkout>] [--candidate all|1|2]
#
# The script evaluates the real MSBuild files from <runtime checkout> (default: this repo)
# with a temporary stub toolchain/host package. It requires dotnet and python3.
set -euo pipefail

REPO=""
CANDIDATE="${CANDIDATE:-all}"
while [ $# -gt 0 ]; do
    case "$1" in
        --repo)
            [ $# -ge 2 ] || { echo "error: --repo needs a path" >&2; exit 2; }
            REPO="$2"; shift 2 ;;
        --candidate)
            [ $# -ge 2 ] || { echo "error: --candidate needs all, 1 or 2" >&2; exit 2; }
            CANDIDATE="$2"; shift 2 ;;
        -h|--help)
            sed -n '2,/^set -euo pipefail/p' "$0" | sed '$d' | sed 's/^# \{0,1\}//'
            exit 0 ;;
        *)
            echo "error: unknown argument: $1" >&2; exit 2 ;;
    esac
done

case "$CANDIDATE" in
    all|1|2) ;;
    *) echo "error: --candidate must be all, 1 or 2" >&2; exit 2 ;;
esac
if [ -z "$REPO" ]; then
    REPO="$(cd "$(dirname "$0")/.." && pwd)"
fi
REPO="$(cd "$REPO" && pwd)"
DOTNET="${DOTNET:-dotnet}"
command -v "$DOTNET" >/dev/null 2>&1 || { echo "error: dotnet not found: $DOTNET" >&2; exit 1; }
command -v python3 >/dev/null 2>&1 || { echo "error: python3 not found" >&2; exit 1; }

TARGETS="$REPO/src/coreclr/nativeaot/BuildIntegration/Microsoft.NETCore.Native.Unix.targets"
ILC_NEW="$REPO/src/installer/pkg/projects/Microsoft.DotNet.ILCompiler/runtime.Microsoft.DotNet.ILCompiler.proj"
ILC_OLD="$REPO/src/installer/pkg/projects/Microsoft.DotNet.ILCompiler/Microsoft.DotNet.ILCompiler.pkgproj"
[ -f "$TARGETS" ] || { echo "error: missing $TARGETS" >&2; exit 1; }

WORK_BASE="${TMPDIR:-/tmp}"
if [ -d /data/storage/el2/base/tmp/opencode ]; then
    WORK_BASE="/data/storage/el2/base/tmp/opencode"
fi
WORK="$(mktemp -d "$WORK_BASE/test-ohos-aot-upstream-candidates.XXXXXX")"
CHECKS=0
FAILED=0
cleanup() { rm -rf "$WORK"; }
trap cleanup 0 1 2 3 15

pass_() { CHECKS=$((CHECKS + 1)); printf '  [PASS] %s\n' "$*"; }
fail_() { CHECKS=$((CHECKS + 1)); FAILED=$((FAILED + 1)); printf '  [FAIL] %s\n' "$*" >&2; }

section() { printf '\n=== %s ===\n' "$*"; }

run_targets_case() { # <label> <extra msbuild args...>
    _label="$1"; shift
    _dir="$WORK/c1/$_label"
    mkdir -p "$_dir"
    rm -f "$_dir"/*.txt "$WORK/c1/build-local.log"
    cat > "$_dir/fixture.proj" <<EOF
<Project>
  <PropertyGroup>
    <NativeLib>Shared</NativeLib>
    <StaticOpenSslLinking>true</StaticOpenSslLinking>
    <IntermediateOutputPath>obj/</IntermediateOutputPath>
    <CppCompilerAndLinker>fakecc</CppCompilerAndLinker>
    <LinkerFlavor>bfd</LinkerFlavor>
    <StripSymbols>false</StripSymbols>
    <UseSystemZlib>true</UseSystemZlib>
    <UseSystemBrotli>true</UseSystemBrotli>
    <UseSystemZstd>true</UseSystemZstd>
    <IlcHostPackagePath>$WORK/c1/host/</IlcHostPackagePath>
    <IlcFrameworkNativePath>$WORK/c1/framework/</IlcFrameworkNativePath>
  </PropertyGroup>
  <Import Project="$TARGETS" />
  <Target Name="Dump">
    <WriteLinesToFile File="\$(MSBuildProjectDirectory)/native.txt" Lines="@(NativeLibrary)" Overwrite="true" />
    <WriteLinesToFile File="\$(MSBuildProjectDirectory)/pins.txt" Lines="@(DirectPInvoke)" Overwrite="true" />
    <WriteLinesToFile File="\$(MSBuildProjectDirectory)/ssl.txt" Lines="@(StaticSslLibs)" Overwrite="true" />
  </Target>
</Project>
EOF
    ( cd "$_dir" && PATH="$WORK/c1/bin:$PATH" FAKECC_LOG="$WORK/c1/build-local.log" \
        "$DOTNET" msbuild fixture.proj -nologo -v:m -t:"SetupOSSpecificProps;Dump" "$@" ) \
        > "$WORK/c1/$_label.log" 2>&1
}

if [ "$CANDIDATE" = all ] || [ "$CANDIDATE" = 1 ]; then
section "C1 StaticOpenSslLinking archive selection ($TARGETS)"
mkdir -p "$WORK/c1/bin" "$WORK/c1/host/native/src/libs" "$WORK/c1/framework" "$WORK/c1/direct"
cat > "$WORK/c1/bin/fakecc" <<'EOF'
#!/bin/sh
exit 0
EOF
cat > "$WORK/c1/host/native/src/libs/build-local.sh" <<'EOF'
#!/bin/sh
echo "build-local $*" >> "$FAKECC_LOG"
exit 0
EOF
chmod +x "$WORK/c1/bin/fakecc" "$WORK/c1/host/native/src/libs/build-local.sh"

LOCAL_ARCHIVE='libs/System.Security.Cryptography.Native/build/libSystem.Security.Cryptography.Native.OpenSsl.a'
PACK_ARCHIVE="$WORK/c1/framework/libSystem.Security.Cryptography.Native.OpenSsl.a"
DIRECT_ARCHIVE="$WORK/c1/direct/libSystem.Security.Cryptography.Native.OpenSsl.a"
: > "$PACK_ARCHIVE"
: > "$DIRECT_ARCHIVE"

if run_targets_case linux -p:_originalTargetOS=linux; then
    pass_ "C1 linux case evaluates"
else
    fail_ "C1 linux case failed (see $WORK/c1/linux.log)"
    sed -n '1,80p' "$WORK/c1/linux.log" >&2 || true
fi
if grep -qF "$LOCAL_ARCHIVE" "$WORK/c1/linux/native.txt" 2>/dev/null; then
    pass_ "C1 linux uses the build-local crypto archive"
else
    fail_ "C1 linux archive missing"
fi
if grep -qF "System.Security.Cryptography.Native" "$WORK/c1/build-local.log" 2>/dev/null; then
    pass_ "C1 linux runs build-local.sh for System.Security.Cryptography.Native"
else
    fail_ "C1 linux did not run build-local.sh"
fi
if grep -qF 'System.Security.Cryptography.Native.OpenSsl' "$WORK/c1/linux/pins.txt" &&
    grep -qF -- '-lssl -lcrypto' "$WORK/c1/linux/ssl.txt"; then
    pass_ "C1 linux keeps DirectPInvoke and static SSL link inputs"
else
    fail_ "C1 linux lost DirectPInvoke or StaticSslLibs"
fi

if run_targets_case openharmony -p:_originalTargetOS=openharmony; then
    pass_ "C1 openharmony case evaluates"
else
    fail_ "C1 openharmony case failed (see $WORK/c1/openharmony.log)"
    sed -n '1,80p' "$WORK/c1/openharmony.log" >&2 || true
fi
if grep -qxF "$PACK_ARCHIVE" "$WORK/c1/openharmony/native.txt" 2>/dev/null; then
    pass_ "C1 openharmony links the runtime-pack crypto archive"
else
    fail_ "C1 openharmony did not link the runtime-pack crypto archive"
fi
if ! grep -qF "$LOCAL_ARCHIVE" "$WORK/c1/openharmony/native.txt" 2>/dev/null; then
    pass_ "C1 openharmony omits the build-local crypto archive"
else
    fail_ "C1 openharmony still linked the build-local crypto archive"
fi
if [ ! -s "$WORK/c1/build-local.log" ]; then
    pass_ "C1 openharmony skips build-local.sh"
else
    fail_ "C1 openharmony still ran build-local.sh ($(tr '\n' ' ' < "$WORK/c1/build-local.log"))"
fi
if grep -qF 'System.Security.Cryptography.Native.OpenSsl' "$WORK/c1/openharmony/pins.txt" &&
    grep -qF -- '-lssl -lcrypto' "$WORK/c1/openharmony/ssl.txt"; then
    pass_ "C1 openharmony keeps DirectPInvoke and static SSL link inputs"
else
    fail_ "C1 openharmony lost DirectPInvoke or StaticSslLibs"
fi

if run_targets_case disabled -p:_originalTargetOS=openharmony -p:StaticOpenSslLinking=false; then
    if ! grep -qF "$LOCAL_ARCHIVE" "$WORK/c1/disabled/native.txt" 2>/dev/null &&
        ! grep -qF "$DIRECT_ARCHIVE" "$WORK/c1/disabled/native.txt" 2>/dev/null &&
        grep -qxF "$PACK_ARCHIVE" "$WORK/c1/disabled/native.txt" 2>/dev/null &&
        [ ! -s "$WORK/c1/build-local.log" ]; then
        pass_ "C1 StaticOpenSslLinking=false uses only the default runtime-pack archive"
    else
        fail_ "C1 StaticOpenSslLinking=false did not keep the default runtime-pack archive path"
    fi
else
    fail_ "C1 disabled case failed"
fi

if grep -qF "StaticOpenSslCryptoArchive" "$TARGETS"; then
    if run_targets_case override -p:_originalTargetOS=openharmony -p:StaticOpenSslCryptoArchive="$DIRECT_ARCHIVE"; then
        pass_ "C1 fork override case evaluates"
    else
        fail_ "C1 fork override case failed (see $WORK/c1/override.log)"
        sed -n '1,80p' "$WORK/c1/override.log" >&2 || true
    fi
    if grep -qxF "$DIRECT_ARCHIVE" "$WORK/c1/override/native.txt" 2>/dev/null; then
        pass_ "C1 fork override links StaticOpenSslCryptoArchive"
    else
        fail_ "C1 fork override did not link the provided archive"
    fi
    if ! grep -qF "$PACK_ARCHIVE" "$WORK/c1/override/native.txt" 2>/dev/null &&
        ! grep -qF "$LOCAL_ARCHIVE" "$WORK/c1/override/native.txt" 2>/dev/null; then
        pass_ "C1 fork override omits the runtime-pack and build-local archives"
    else
        fail_ "C1 fork override still linked a default crypto archive"
    fi
    if [ ! -s "$WORK/c1/build-local.log" ]; then
        pass_ "C1 fork override skips build-local.sh"
    else
        fail_ "C1 fork override still ran build-local.sh ($(tr '\n' ' ' < "$WORK/c1/build-local.log"))"
    fi
    if grep -qF 'System.Security.Cryptography.Native.OpenSsl' "$WORK/c1/override/pins.txt" &&
        grep -qF -- '-lssl -lcrypto' "$WORK/c1/override/ssl.txt"; then
        pass_ "C1 fork override keeps DirectPInvoke and static SSL link inputs"
    else
        fail_ "C1 fork override lost DirectPInvoke or StaticSslLibs"
    fi
else
    pass_ "C1 upstream target has no fork-only StaticOpenSslCryptoArchive property"
fi
fi

if [ "$CANDIDATE" = all ] || [ "$CANDIDATE" = 2 ]; then
section "C2 ILCompiler native source packaging"
if [ -f "$ILC_NEW" ]; then
    echo "  using split project: $ILC_NEW"
    mkdir -p "$WORK/c2/tools"
    python3 - "$ILC_NEW" "$WORK/c2/runtime.ILCompiler.proj" <<'PY'
import sys
src = open(sys.argv[1], encoding="utf-8").read()
old = '<Project Sdk="Microsoft.Build.NoTargets">'
if old not in src:
    raise SystemExit("unexpected Project element in " + sys.argv[1])
open(sys.argv[2], "w", encoding="utf-8").write(src.replace(old, "<Project>", 1))
PY
    eval_items() { # <output-json> <os> [extra msbuild args...]
        _out="$1"; _os="$2"; shift 2
        case "$_os" in
            openharmony) _props=(-p:TargetOS=openharmony -p:TargetsOpenHarmony=true -p:TargetsUnix=true) ;;
            linux) _props=(-p:TargetOS=linux -p:TargetsUnix=true) ;;
            android) _props=(-p:TargetOS=android -p:TargetsUnix=true -p:TargetsAndroid=true -p:TargetsMobile=true) ;;
            freebsd) _props=(-p:TargetOS=freebsd -p:TargetsUnix=true) ;;
            windows) _props=(-p:TargetOS=windows) ;;
            osx) _props=(-p:TargetOS=osx -p:TargetsUnix=true -p:TargetsOSX=true) ;;
            ios) _props=(-p:TargetOS=ios -p:TargetsUnix=true -p:TargetsAppleMobile=true -p:TargetsMobile=true) ;;
            *) echo "unknown test OS: $_os" >&2; return 2 ;;
        esac
        ( cd "$WORK/c2" && "$DOTNET" msbuild runtime.ILCompiler.proj -nologo \
            -p:SharedNativeRoot="$REPO/src/native/" \
            -p:TargetRid=openharmony-arm64 \
            -p:PackageTargetRuntime=openharmony-arm64 \
            -p:CoreCLRILCompilerDir="$WORK/c2/tools/" \
            "${_props[@]}" "$@" -getItem:None ) > "$_out" 2>&1
    }
    check_c2_items() { # <json> <yes|no>
        python3 - "$1" "$2" <<'PY'
import json, sys
text = open(sys.argv[1], encoding="utf-8").read()
start = text.find("{")
if start < 0:
    raise SystemExit("no JSON in output: " + text[:400])
expect = sys.argv[2]
data = json.loads(text[start:])
items = data["Items"]["None"]
if expect == "no":
    paths = [i["Identity"] for i in items if "native/src/" in str(i.get("PackagePath", ""))]
    if paths:
        raise SystemExit("unexpected native sources: " + str(paths[:3]))
    raise SystemExit(0)
paths = {(i["Identity"], i.get("PackagePath"), i.get("Pack")) for i in items}
expected = [
    "/System.Globalization.Native/",
    "/System.Security.Cryptography.Native/",
    "/build-local.sh",
    "/minipal/",
    "/libs/Common/",
]
for suffix in expected:
    matched = [p for p in paths if p[0].endswith(suffix) or suffix in p[0]]
    if not matched:
        raise SystemExit("missing package item suffix: " + suffix)
    if not any(str(m[1]).startswith("native/src/") and str(m[2]).lower() == "true" for m in matched):
        raise SystemExit("item missing Pack=true/PackagePath: " + suffix)
print(f"NONE_ITEMS={len(items)}")
PY
    }
    for os in openharmony linux freebsd; do
        if eval_items "$WORK/c2/$os.json" "$os"; then
            if check_c2_items "$WORK/c2/$os.json" yes; then
                pass_ "C2 split project packages native sources for ELF host $os"
            else
                fail_ "C2 split project does not package all native source groups for $os"
            fi
        else
            fail_ "C2 split project evaluation failed for $os"
            sed -n '1,80p' "$WORK/c2/$os.json" >&2 || true
        fi
    done
    for os in android windows osx ios; do
        if eval_items "$WORK/c2/$os.json" "$os"; then
            if check_c2_items "$WORK/c2/$os.json" no; then
                pass_ "C2 split project does not expand native sources for $os"
            else
                fail_ "C2 split project unexpectedly expands native sources for $os"
            fi
        else
            fail_ "C2 split project evaluation failed for $os"
        fi
    done
elif [ -f "$ILC_OLD" ]; then
    echo "  using pre-split project: $ILC_OLD"
    mkdir -p "$WORK/c2/tools"
    python3 - "$ILC_OLD" "$WORK/c2/ILCompiler.pkgproj" <<'PY'
import sys
src = open(sys.argv[1], encoding="utf-8").read()
for old in ('<Project Sdk="Microsoft.NET.Sdk">', '<Project Sdk="Microsoft.Build.NoTargets">'):
    if old in src:
        src = src.replace(old, "<Project>", 1)
        break
open(sys.argv[2], "w", encoding="utf-8").write(src)
PY
    cat > "$WORK/c2/wrapper.proj" <<EOF
<Project>
  <PropertyGroup>
    <TargetOS Condition="'\$(TestOS)' != ''">\$(TestOS)</TargetOS>
    <TargetsOpenHarmony Condition="'\$(TestOS)' == 'openharmony'">true</TargetsOpenHarmony>
    <SharedNativeRoot>$REPO/src/native/</SharedNativeRoot>
    <PackageTargetRuntime>openharmony-arm64</PackageTargetRuntime>
    <CoreCLRILCompilerDir>$WORK/c2/tools/</CoreCLRILCompilerDir>
  </PropertyGroup>
  <Import Project="$WORK/c2/ILCompiler.pkgproj" />
  <Target Name="ResolveLibrariesFromLocalBuild" />
  <Target Name="Dump" DependsOnTargets="GetIlcCompilerFiles">
    <WriteLinesToFile File="\$(MSBuildProjectDirectory)/files.txt" Lines="@(File)" Overwrite="true" />
  </Target>
</Project>
EOF
    for os in openharmony windows; do
        rm -f "$WORK/c2/files.txt"
        if ( cd "$WORK/c2" && "$DOTNET" msbuild wrapper.proj -nologo -v:m -t:Dump -p:TestOS="$os" \
            -p:TargetOS="$os" -p:PackageTargetRuntime=openharmony-arm64 ) > "$WORK/c2/$os.log" 2>&1; then
            if [ "$os" = openharmony ]; then
                if grep -qF '/System.Globalization.Native/' "$WORK/c2/files.txt" &&
                    grep -qF '/System.Security.Cryptography.Native/' "$WORK/c2/files.txt" &&
                    grep -qF '/build-local.sh' "$WORK/c2/files.txt" &&
                    grep -qF '/minipal/' "$WORK/c2/files.txt" &&
                    grep -qF '/libs/Common/' "$WORK/c2/files.txt"; then
                    pass_ "C2 pre-split project packages all native source groups for openharmony"
                else
                    fail_ "C2 pre-split project missing openharmony native source groups"
                fi
            else
                if ! grep -qF '/System.Globalization.Native/' "$WORK/c2/files.txt" 2>/dev/null; then
                    pass_ "C2 pre-split project does not expand native sources for windows"
                else
                    fail_ "C2 pre-split project unexpectedly expands native sources for windows"
                fi
            fi
        else
            fail_ "C2 pre-split project evaluation failed for $os"
            sed -n '1,80p' "$WORK/c2/$os.log" >&2 || true
        fi
    done
else
    fail_ "C2 ILCompiler project not found at $ILC_NEW or $ILC_OLD"
fi
fi

printf '\nchecks=%d failed=%d\n' "$CHECKS" "$FAILED"
if [ "$FAILED" -ne 0 ]; then
    echo "OHOS NativeAOT upstream candidate validation FAILED" >&2
    exit 1
fi
echo "OHOS NativeAOT upstream candidate validation OK"
