#!/usr/bin/env bash
# CI-equivalent checks, run locally: the pre-push gate while pushing is not allowed (Phase 5).
# Keep this in step with .github/workflows/ci.yml: same commands, same pass rules.
#
#   tools/ci-local.sh              everything
#   tools/ci-local.sh --no-apps    skip the iOS and macOS app builds (package, Python and golden checks only)
#
# Environment: IOS_DESTINATION (default: generic/platform=iOS Simulator), MAC_DESTINATION (default: platform=macOS),
#              DERIVED_DATA (default: a fresh temp folder; logs are kept there).
set -euo pipefail
cd "$(dirname "$0")/.."

IOS_DESTINATION="${IOS_DESTINATION:-generic/platform=iOS Simulator}"
MAC_DESTINATION="${MAC_DESTINATION:-platform=macOS}"
DD="${DERIVED_DATA:-$(mktemp -d "${TMPDIR:-/tmp}/cv-ci.XXXXXX")}"
mkdir -p "$DD"
APPS=1
[ "${1:-}" = "--no-apps" ] && APPS=0
FAILED=()

step() { printf '\n== %s\n' "$*"; }
fail() { echo "FAIL: $*"; FAILED+=("$*"); }
no_warnings() { # $1 log file, $2 label; Xcode's metadata-extraction notice is not a Swift warning
    local n; n=$(grep 'warning:' "$1" | grep -vc 'Metadata extraction' || true)
    [ "$n" = "0" ] && echo "$2: 0 Swift warnings" || fail "$2: $n warning(s), see $1"
}

step "1. swift build --build-tests (0 warnings)"
swift build --build-tests > "$DD/build.log" 2>&1 || { tail -20 "$DD/build.log"; fail "swift build"; }
no_warnings "$DD/build.log" "swift build"

step "2. swift test"
swift test > "$DD/test.log" 2>&1 || { tail -30 "$DD/test.log"; fail "swift test"; }
grep -E '^Test Case .* failed' "$DD/test.log" && fail "swift test: failing tests" || true
echo "XCTest cases passed: $(grep -cE '^Test Case .* passed' "$DD/test.log")"
echo "Swift Testing runs: $(grep -E 'Test run with' "$DD/test.log" | sed -E 's/.*with ([0-9]+) tests?.* (passed|failed).*/\1 \2/' | tr '\n' ',')"

step "3. Python ETL and seed tests"
python3 -I -m unittest discover -s tools/etl/tests || fail "python tests"

step "4. Golden vectors: generated file is current and frozen"
python3 tools/export_golden_vectors.py
git diff --exit-code -- docs/golden/nutrition-vectors.json > /dev/null || fail "docs/golden/nutrition-vectors.json differs from the committed version"
( cd docs/golden && shasum -a 256 -c nutrition-vectors.sha256 ) || fail "golden vectors changed: updating docs/golden/nutrition-vectors.sha256 needs the owner's explicit approval"

if [ "$APPS" = "1" ]; then
    step "5. xcodegen"
    xcodegen generate || fail "xcodegen"
    step "6. iOS app build ($IOS_DESTINATION)"
    xcodebuild -project CalorieVision.xcodeproj -scheme CalorieVision -destination "$IOS_DESTINATION" \
        -derivedDataPath "$DD/ios" build < /dev/null > "$DD/ios.log" 2>&1 || { grep 'error:' "$DD/ios.log" | sort -u | head; fail "iOS build"; }
    no_warnings "$DD/ios.log" "iOS build"
    step "7. macOS app build ($MAC_DESTINATION)"
    xcodebuild -project CalorieVision.xcodeproj -scheme CalorieVisionMac -destination "$MAC_DESTINATION" \
        -derivedDataPath "$DD/mac" build < /dev/null > "$DD/mac.log" 2>&1 || { grep 'error:' "$DD/mac.log" | sort -u | head; fail "macOS build"; }
    no_warnings "$DD/mac.log" "macOS build"
fi

echo; echo "logs: $DD"
if [ "${#FAILED[@]}" -eq 0 ]; then echo "CI-LOCAL: PASS"; else printf 'CI-LOCAL: FAIL (%s)\n' "${FAILED[*]}"; exit 1; fi
