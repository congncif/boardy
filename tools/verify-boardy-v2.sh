#!/bin/bash
# 0 đạt, 1 lỗi kiểm tra, 2 thiếu môi trường.
set -euo pipefail
cd -P "$(dirname "$0")/.." || exit 2
env_error() { echo "ENV: $*" >&2; exit 2; }
for tool in xcodebuild xcrun git python3; do
    command -v "$tool" >/dev/null || env_error "Thiếu $tool"
done
xcode_version=$(xcodebuild -version | awk 'NR == 1 {print $2}')
swift_version=$(xcrun swiftc --version | awk '/Swift version/ {print $4}')
echo "Xcode $xcode_version / Swift $swift_version"
[[ ${xcode_version%%.*} -ge 27 ]] || env_error "Cần Xcode 27 trở lên"
awk -F. '{exit !($1 > 6 || ($1 == 6 && $2 >= 4))}' <<< "$swift_version" || env_error "Cần Swift 6.4 trở lên"
sdk=$(xcrun --sdk iphonesimulator --show-sdk-path) || env_error "Thiếu SDK simulator"
device=${BOARDY_SIMULATOR:-iPhone 17}
xcrun simctl list devices available | grep -F "$device (" >/dev/null || env_error "Thiếu simulator $device"
if command -v rg >/dev/null && rg -n -i 'AppearanceHost|hostedContext|presentContext' Boardy tools/templates Example/submodules --glob '*.swift'; then
    echo "FAIL: AppearanceHost hoặc biến thể container lifecycle vẫn còn trong mã nguồn"
    exit 1
fi
logs=$(mktemp -d "${TMPDIR:-/tmp}/boardy-v2.XXXXXX")
echo "Logs: $logs"
core="$PWD/.build-local/swiftpm-check"
example="$PWD/.build-local/example-app"
minimum=15.0
args=(-configuration Debug -destination "platform=iOS Simulator,name=$device")
app=(-project Example/SwiftPM/BoardyExample.xcodeproj -scheme Boardy-Example-SPM -derivedDataPath "$example")
run_gate() {
    local name=$1
    shift
    if "$@" >"$logs/$name.log" 2>&1; then
        echo "PASS [$name]"
    else
        # Xcode thường ghi assertion trước phần tổng kết của test suite.
        grep -E 'error:|Assertion Failure|XCTAssert|Test Case .* failed' "$logs/$name.log" | tail -30 || true
        tail -40 "$logs/$name.log"
        echo "FAIL [$name]"
        exit 1
    fi
}
run_gate G1-build xcodebuild build "${app[@]}" "${args[@]}"
run_gate G2-package xcodebuild test -scheme Boardy-Package -derivedDataPath "$core" "${args[@]}" -parallel-testing-enabled NO -enableCodeCoverage YES LM_SKIP_METADATA_EXTRACTION=YES
run_gate G2-example xcodebuild test "${app[@]}" "${args[@]}" -parallel-testing-enabled NO -enableCodeCoverage YES -only-testing:ExampleIntegrationTests
if grep -F 'Unbalanced calls to begin/end appearance transitions' "$logs/G2-example.log"; then
    echo "FAIL: UIKit báo mất cân bằng appearance transition"
    exit 1
fi
run_gate G2-ui xcodebuild test "${app[@]}" "${args[@]}" -parallel-testing-enabled NO -only-testing:ExampleUITests
for suite in package example ui; do
    log="$logs/G2-$suite.log"
    grep -E 'Executed [1-9][0-9]* tests?' "$log" | tail -1 || { echo "FAIL: không thấy XCTest chạy"; exit 1; }
    if grep -Eq 'with [1-9][0-9]* tests? skipped|Test Case .* skipped' "$log"; then
        echo "FAIL: $suite có test bị bỏ qua"
        exit 1
    fi
done
run_gate G2-coverage python3 tools/report-coverage.py "$logs"
cat "$logs/G2-coverage.log"
run_gate G2-contracts python3 tools/verify-contracts.py "$core/Build/Products/Debug-iphonesimulator" "$minimum" "$device"

shopt -s nullglob
fixtures=(Example/Tests/CompileFailures/*.swift.fixture)
if (( ${#fixtures[@]} )); then
    # Dùng đúng module mà ứng dụng SwiftPM nhìn thấy, không thêm Legacy vào search path.
    products="$example/Build/Products/Debug-iphonesimulator"
    swift=(xcrun --sdk iphonesimulator swiftc -typecheck -sdk "$sdk" -target "$(uname -m)-apple-ios${minimum}-simulator" -I "$products")
    test -d "$products/Boardy.swiftmodule" || env_error "Thiếu module Boardy của Example"
    cat > "$logs/import.swift" <<'SWIFT'
import Boardy
#if canImport(BoardyLegacy)
#error("Client typed đang thấy BoardyLegacy")
#endif
SWIFT
    run_gate G3-import "${swift[@]}" "$logs/import.swift"
    for fixture in "${fixtures[@]}"; do
        name=$(basename "$fixture" .swift.fixture)
        grep -Eq '// *expected-error *\{\{[^}]+' "$fixture" || { echo "FAIL: thiếu expected-error trong $fixture"; exit 1; }
        cp "$fixture" "$logs/$name.swift"
        if "${swift[@]}" "$logs/$name.swift" >"$logs/$name.diagnostics" 2>&1; then
            echo "FAIL [G3] $fixture compile được"
            exit 1
        fi
        run_gate "G3-$name" "${swift[@]}" -Xfrontend -verify -Xfrontend -verify-ignore-unrelated "$logs/$name.swift"
    done
else
    env_error "Thiếu fixture kiểm tra compiler"
fi
if command -v swiftlint >/dev/null; then
    run_gate G5-lint-tests python3 -B tools/test_port_lint.py
fi
python3 -B tools/check_ports.py
echo 'ALL REQUIRED GATES PASSED'
