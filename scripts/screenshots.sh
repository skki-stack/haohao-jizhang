#!/bin/bash
# 用法：bash scripts/screenshots.sh se|promax
# 默认字号（large）和最大辅助字号（accessibility-extra-extra-extra-large）下，
# 给每个页面截两张：页面顶部、滚到最底部。截图在 build/screenshots/<机型>/ 里。
set -o pipefail
DEVICE="${1:?请写 se 或 promax}"
OUT="build/screenshots/$DEVICE"
BUNDLE=com.haohaojizhang.app
DEMO_TODAY="${DEMO_TODAY:-2026-11-26}"
mkdir -p "$OUT" build/logs

UDID=$(bash scripts/sim.sh "$DEVICE")
echo "模拟器 UDID：$UDID"
xcrun simctl boot "$UDID" 2>/dev/null || true
xcrun simctl bootstatus "$UDID" -b
# 模拟器系统语言改成简体中文（状态栏、系统弹窗也显示中文），然后重启模拟器
xcrun simctl spawn "$UDID" defaults write -g AppleLanguages -array zh-Hans
xcrun simctl spawn "$UDID" defaults write -g AppleLocale -string zh_CN
xcrun simctl shutdown "$UDID"
xcrun simctl boot "$UDID"
xcrun simctl bootstatus "$UDID" -b

if ! xcodebuild build -project HaoHaoJiZhang.xcodeproj -scheme HaoHaoJiZhang -destination "id=$UDID" \
     -derivedDataPath build/DerivedData > "build/logs/build-shots-$DEVICE.log" 2>&1; then
  grep -E "error:" "build/logs/build-shots-$DEVICE.log" | sort -u | head -80
  exit 1
fi
APP="build/DerivedData/Build/Products/Debug-iphonesimulator/HaoHaoJiZhang.app"
xcrun simctl install booted "$APP"
xcrun simctl status_bar booted override --time "9:41" --batteryState charged --batteryLevel 100 \
  --cellularMode active --cellularBars 4 --wifiBars 3 || true

SCREENS=(onboarding1 onboarding2 onboarding3 home addExpense addIncome amount bigAmount otherDay saved \
         voice voiceListening voiceConfirm ledger edit deleteConfirm stats settings bill)

for SIZE in large accessibility-extra-extra-extra-large; do
  xcrun simctl ui booted content_size "$SIZE"
  for S in "${SCREENS[@]}"; do
    for POS in top bottom; do
      EXTRA=()
      [ "$POS" = bottom ] && EXTRA=(-scrollToBottom)
      xcrun simctl terminate booted "$BUNDLE" >/dev/null 2>&1 || true
      # -demoToday：把「今天」固定成 2026-11-26（星期四），截图里的账本、统计每次都一样
      xcrun simctl launch booted "$BUNDLE" -uiTesting -demoData -demoToday "$DEMO_TODAY" -screen "$S" "${EXTRA[@]}" \
        -AppleLanguages "(zh-Hans)" -AppleLocale zh_CN >/dev/null
      sleep 3
      xcrun simctl io booted screenshot "$OUT/${SIZE}__${S}__${POS}.png" >/dev/null 2>&1
      echo "已截图：$SIZE / $S / $POS"
    done
  done
done

# 发给子女的账单图片原图
DATA=$(xcrun simctl get_app_container booted "$BUNDLE" data 2>/dev/null || true)
[ -n "$DATA" ] && cp "$DATA/Documents/bill.png" "$OUT/bill_image.png" 2>/dev/null || true
xcrun simctl ui booted content_size large
echo "一共 $(ls "$OUT" | wc -l) 张"
