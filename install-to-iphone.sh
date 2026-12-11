#!/bin/bash
# 装到你的 iPhone 上。前提：Xcode 里登录过一次 Apple ID（Settings → Accounts）。
set -e

DEVICE_ID="${1:-00008150-00143C282191401C}"
PROJ="$(cd "$(dirname "$0")" && pwd)/ScreenshotSweeper/ScreenshotSweeper.xcodeproj"

echo "1/3 检查设备…"
xcrun devicectl list devices | grep -q "$DEVICE_ID" || { echo "没找到设备 $DEVICE_ID，先插上线并解锁 iPhone。"; exit 1; }

echo "2/3 编译并签名…"
xcodebuild -project "$PROJ" -scheme ScreenshotSweeper \
  -destination "id=$DEVICE_ID" \
  -derivedDataPath "$(dirname "$PROJ")/build" \
  -allowProvisioningUpdates build

echo "3/3 安装…"
APP="$(dirname "$PROJ")/build/Build/Products/Debug-iphoneos/ScreenshotSweeper.app"
xcrun devicectl device install app --device "$DEVICE_ID" "$APP"

echo "完成。首次运行如果提示「未受信任的开发者」，到 设置 → 通用 → VPN与设备管理 里信任 jp_rtt@yeah.net。"
