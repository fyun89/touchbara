#!/usr/bin/env bash
# Host checks for Touchbara: the macOS floor match, the release script tests, build, tests, strict Swift format lint,
# and a rough function length and complexity scan of Sources (scripts/function_check.awk). Nothing here installs a tool.
# The function scan uses awk because no Swift complexity analyser is available without Xcode (SwiftLint needs Xcode).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

# Swift Testing's macro plugin is passed explicitly. Without this flag the default Swift Build engine sometimes
# compiles the test target without the plugin and fails with "plugin for module 'TestingMacros' not found"
# (seen on Command Line Tools 6.4.2 with identical sources). The paths come from the active developer
# directory; the flag is left out when they do not exist.
DEV_DIR="$(xcode-select -p)"
PLUGIN_DIR="$DEV_DIR/usr/lib/swift/host/plugins/testing"
PLUGIN_SERVER="$DEV_DIR/usr/bin/swift-plugin-server"
PLUGIN_FLAGS=()
if [ -d "$PLUGIN_DIR" ] && [ -x "$PLUGIN_SERVER" ]; then
    PLUGIN_FLAGS=(-Xswiftc -external-plugin-path -Xswiftc "$PLUGIN_DIR#$PLUGIN_SERVER")
fi

echo "== macOS floor (Package.swift and scripts/build_app.sh)"
# The floor is typed twice: .macOS(.v<N>) in Package.swift and LSMinimumSystemVersion in build_app.sh. A one-sided
# edit either offers the app to systems that cannot run it or stops systems that can from launching it. The plist
# value is compared in full: .v<N> means <N>.0, so 27.2 fails. A value that cannot be read fails too, so a
# reworded line cannot pass silently.
PACKAGE_FLOOR="$(sed -n 's|.*\.macOS(\.v\([0-9][0-9]*\)).*|\1|p' Package.swift | head -n 1 || true)"
PLIST_FLOOR="$(awk '/<key>LSMinimumSystemVersion<\/key>/ { getline; print; exit }' scripts/build_app.sh \
    | sed -n 's|.*<string>\([0-9.]*\)</string>.*|\1|p' | head -n 1 || true)"
if [ -z "$PACKAGE_FLOOR" ] || [ -z "$PLIST_FLOOR" ]; then
    echo "error: cannot read the macOS floor (Package.swift: '$PACKAGE_FLOOR', build_app.sh: '$PLIST_FLOOR')" >&2
    exit 1
fi
EXPECTED_PLIST_FLOOR="$PACKAGE_FLOOR.0"
if [ "$PLIST_FLOOR" != "$EXPECTED_PLIST_FLOOR" ]; then
    echo "error: macOS floor differs: Package.swift says .v$PACKAGE_FLOOR, build_app.sh says $PLIST_FLOOR" >&2
    echo "error: both must be $EXPECTED_PLIST_FLOOR: .macOS(.v$PACKAGE_FLOOR) and LSMinimumSystemVersion" >&2
    exit 1
fi
echo "macOS floor is $EXPECTED_PLIST_FLOOR in both files"

echo "== release library tests (scripts/test_release_lib.sh)"
bash scripts/test_release_lib.sh

echo "== swift build"
swift build ${PLUGIN_FLAGS[@]+"${PLUGIN_FLAGS[@]}"}

echo "== swift test (with code coverage)"
swift test --enable-code-coverage ${PLUGIN_FLAGS[@]+"${PLUGIN_FLAGS[@]}"}

echo "== swift format lint --strict"
swift format lint --strict --recursive Sources Tests

echo "== function length and complexity (Sources)"
find Sources -name '*.swift' -print0 \
    | xargs -0 awk -v max_lines="${MAX_FUNCTION_LINES:-50}" -v max_cc="${MAX_COMPLEXITY:-10}" \
        -f scripts/function_check.awk

# Informational: the Core line coverage from the test run. It is not a gate yet.
echo "== coverage of TouchbaraCore (informational)"
BIN_PATH="$(swift build --show-bin-path)"
PROFILE="$BIN_PATH/codecov/default.profdata"
CORE_TESTS="$BIN_PATH/TouchbaraCoreTests.xctest/Contents/MacOS/TouchbaraCoreTests"
if [ -f "$PROFILE" ] && [ -x "$CORE_TESTS" ]; then
    xcrun llvm-cov report "$CORE_TESTS" -instr-profile "$PROFILE" $(find Sources/TouchbaraCore -name '*.swift') \
        | tail -n 1
else
    echo "coverage data not found under $BIN_PATH"
fi

# Optional per-file coverage report for the listed files. It is not a gate, but a failed report fails the run. Example:
#   COVERAGE_FILES="Sources/TouchbaraCore/Model/BarItem.swift" scripts/check.sh
COVERAGE_PATHS=()
if [ -n "${COVERAGE_FILES:-}" ]; then
    read -r -a COVERAGE_PATHS <<< "$COVERAGE_FILES"
fi
if [ "${#COVERAGE_PATHS[@]}" -gt 0 ]; then
    echo "== coverage of COVERAGE_FILES"
    xcrun llvm-cov report "$CORE_TESTS" -instr-profile "$PROFILE" "${COVERAGE_PATHS[@]}"
fi

echo "all checks passed"
