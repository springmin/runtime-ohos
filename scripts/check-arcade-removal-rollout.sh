#!/bin/sh
# Read-only post-rollout check after the dotnet/arcade NativeAotSupported
# OpenHarmony removal PR (#17948) is merged and eng/common syncs reach the
# OpenHarmony consumer repositories.
#
# Usage:
#   scripts/check-arcade-removal-rollout.sh
#   SOURCES_ROOT=/path/to/parent scripts/check-arcade-removal-rollout.sh
#   ARCADE_PROPS=/path/to/NativeAotSupported.props scripts/check-arcade-removal-rollout.sh
#
# Does not modify any repository or upstream state.
set -u

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ROOT="${SOURCES_ROOT:-$(cd "$SCRIPT_DIR/../.." && pwd)}"
ARCADE_PROPS="${ARCADE_PROPS:-$ROOT/arcade/eng/common/native/NativeAotSupported.props}"
FAIL=0

pass() { printf 'PASS: %s\n' "$*"; }
fail() { printf 'FAIL: %s\n' "$*" >&2; FAIL=1; }

check_props() {
    label="$1"
    file="$2"
    if [ ! -f "$file" ]; then
        fail "$label: missing $file"
        return
    fi
    if grep -nE "'\\\$\(TargetOS\)' != 'openharmony'|'\\\$\(TargetsOpenHarmony\)' != 'true'|TargetRid\.StartsWith\('openharmony'\)|PortableTargetRid\.StartsWith\('openharmony'\)|RuntimeIdentifier\.StartsWith\('openharmony'\)" "$file"; then
        fail "$label: NativeAotSupported.props still rejects OpenHarmony ($file)"
    else
        pass "$label: props has no OpenHarmony rejection entry"
    fi
}

check_repo() {
    repo="$1"
    guard="$2"
    dir="$ROOT/$repo"
    if [ ! -d "$dir" ]; then
        fail "$repo: directory not found: $dir"
        return
    fi
    check_props "$repo" "$dir/eng/common/native/NativeAotSupported.props"
    if [ ! -f "$dir/$guard" ]; then
        fail "$repo: gate-guard script missing: $dir/$guard"
        return
    fi
    if (cd "$dir" && sh "$guard") >/tmp/check-arcade-removal-rollout.$$ 2>&1; then
        pass "$repo: gate-guard PASS ($guard)"
    else
        cat /tmp/check-arcade-removal-rollout.$$ >&2
        fail "$repo: gate-guard FAIL ($guard)"
    fi
    rm -f /tmp/check-arcade-removal-rollout.$$
}

echo "Sources root: $ROOT"

check_repo runtime-ohos scripts/check-nativeaot-gate-removal.sh
check_repo sdk-ohos eng/ohos-install/tests/check-nativeaot-gate-removal.sh
check_repo aspnetcore-ohos eng/ohos/check-nativeaot-gate-removal.sh
check_repo maui-ohos eng/ohos/check-nativeaot-gate-removal.sh

# Arcade props are optional during pre-merge preparation; once the PR lands and
# eng/common syncs, this path verifies the source props too.
if [ -f "$ARCADE_PROPS" ]; then
    check_props "arcade" "$ARCADE_PROPS"
else
    printf 'SKIP: arcade props not found at %s (pass ARCADE_PROPS if needed)\n' "$ARCADE_PROPS"
fi

# Verify the fork-only runtime direct-archive hook/configuration has not been
# accidentally dropped during an upstream sync.
RUNTIME="$ROOT/runtime-ohos"
if [ -d "$RUNTIME" ]; then
    TARGETS="$RUNTIME/src/coreclr/nativeaot/BuildIntegration/Microsoft.NETCore.Native.Unix.targets"
    BUILD_NATIVE="$RUNTIME/src/native/libs/build-native.sh"
    if [ -f "$TARGETS" ] && grep -q "IlcFrameworkNativePath" "$TARGETS" &&
        grep -q "StaticOpenSslCryptoArchive" "$TARGETS" &&
        grep -q "_originalTargetOS)' == 'openharmony'" "$TARGETS"; then
        pass "runtime-ohos: fork direct-archive reuse hook present"
    else
        fail "runtime-ohos: fork direct-archive reuse hook missing in $TARGETS"
    fi
    if [ -f "$BUILD_NATIVE" ] &&
        grep -q '__FeatureDistroAgnosticSsl=0' "$BUILD_NATIVE" &&
        grep -q '__FeatureDistroAgnosticSslStatic=0' "$BUILD_NATIVE" &&
        grep -q '__StaticLibLink=1' "$BUILD_NATIVE"; then
        pass "runtime-ohos: OpenHarmony direct-archive build configuration present"
    else
        fail "runtime-ohos: OpenHarmony direct-archive build configuration missing in $BUILD_NATIVE"
    fi
fi

if [ "$FAIL" -eq 0 ]; then
    echo "Arcade NativeAotSupported OpenHarmony removal rollout check OK"
fi
exit "$FAIL"
