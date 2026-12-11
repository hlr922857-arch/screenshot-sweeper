#!/bin/bash
# 装到你的 iPhone 上。
# 用法：DEVELOPMENT_TEAM=你的TeamID ./install-to-iphone.sh
# Team ID 在 Xcode → Settings → Accounts 里能看到（10 位大写字母数字）。
set -e

DEVICE_ID="${1:-00008150-00143C282191401C}"
ROOT="$(cd "$(dirname "$0")" && pwd)"

if [ -z "$DEVELOPMENT_TEAM" ]; then
  echo "缺 DEVELOPMENT_TEAM。用法：DEVELOPMENT_TEAM=ABCDE12345 ./install-to-iphone.sh"
  echo "Team ID 见 Xcode → Settings → Accounts（10 位）。"
  exit 1
fi

if [ ! -d "$ROOT/ScreenshotSweeper/ScreenshotSweeper.xcodeproj" ]; then
  echo "1/3 生成工程…"
  (cd "$ROOT/ScreenshotSweeper" && xcodegen generate >/dev/null)
fi

echo "1/3 检查设备…"
xcrun devicectl list devices | grep -q "$DEVICE_ID" || {
  echo "没找到设备 $DEVICE_ID，先用数据线连上并解锁 iPhone。"
  exit 1
}

echo "2/3 编译并签名…"
xcodebuild -project "$ROOT/ScreenshotSweeper/ScreenshotSweeper.xcodeproj" \
  -scheme ScreenshotSweeper \
  -destination "id=$DEVICE_ID" \
  -derivedDataPath "$ROOT/build" \
  DEVELOPMENT_TEAM="$DEVELOPMENT_TEAM" \
  CODE_SIGN_STYLE=Automatic \
  -allowProvisioningUpdates \
  build

echo "3/3 安装…"
xcrun devicectl device install app --device "$DEVICE_ID" \
  "$ROOT/build/Build/Products/Debug-iphoneos/ScreenshotSweeper.app"

echo "完成。首次打开如果提示「未受信任的开发者」，到 设置 → 通用 → VPN与设备管理 里信任你的开发证书。"
