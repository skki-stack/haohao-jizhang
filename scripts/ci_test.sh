#!/bin/bash
# 用法：bash scripts/ci_test.sh se|promax
# 在一台模拟器上：编译 → 单元测试 → UI 测试。日志在 build/logs 里。
set -o pipefail
DEVICE="${1:-promax}"
mkdir -p build/logs

UDID=$(bash scripts/sim.sh "$DEVICE")
echo "模拟器 UDID：$UDID"
xcrun simctl boot "$UDID" 2>/dev/null || true
xcrun simctl bootstatus "$UDID" -b

COMMON=(-project HaoHaoJiZhang.xcodeproj -scheme HaoHaoJiZhang -destination "id=$UDID" -derivedDataPath build/DerivedData)

echo "::group::编译"
xcodebuild build-for-testing "${COMMON[@]}" > "build/logs/build-$DEVICE.log" 2>&1
BUILD=$?
grep -E "error:|warning:|BUILD (SUCCEEDED|FAILED)|TEST BUILD (SUCCEEDED|FAILED)" "build/logs/build-$DEVICE.log" | sort -u | head -150
echo "::endgroup::"
if [ $BUILD -ne 0 ]; then
  echo "编译失败（退出码 $BUILD）"
  tail -80 "build/logs/build-$DEVICE.log"
  exit 1
fi

echo "::group::单元测试"
xcodebuild test-without-building "${COMMON[@]}" -only-testing:HaoHaoJiZhangTests \
  -resultBundlePath "build/UnitTests-$DEVICE.xcresult" > "build/logs/unit-$DEVICE.log" 2>&1
UNIT=$?
grep -E "Test Case .*(passed|failed)|error:|Executed [0-9]+ test" "build/logs/unit-$DEVICE.log" | tail -250
echo "::endgroup::"

echo "::group::UI 测试"
xcodebuild test-without-building "${COMMON[@]}" -only-testing:HaoHaoJiZhangUITests \
  -resultBundlePath "build/UITests-$DEVICE.xcresult" > "build/logs/ui-$DEVICE.log" 2>&1
UI=$?
grep -E "Test Case .*(passed|failed)|error:|Executed [0-9]+ test|检查了" "build/logs/ui-$DEVICE.log" | tail -250
echo "::endgroup::"

echo "==== 结果：单元测试退出码 $UNIT，UI 测试退出码 $UI ===="
grep -h -E "Executed [0-9]+ test" "build/logs/unit-$DEVICE.log" "build/logs/ui-$DEVICE.log" | tail -4
[ $UNIT -eq 0 ] && [ $UI -eq 0 ]
