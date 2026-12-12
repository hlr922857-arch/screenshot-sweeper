#!/bin/bash
# 装到你的 iPhone 上。
# 用法：./install-to-iphone.sh            # 自动取唯一连上的真机 + 证书里的 Team ID
#       ./install-to-iphone.sh <UDID>     # 指定设备
#       DEVELOPMENT_TEAM=ABCDE12345 ./install-to-iphone.sh   # 指定团队
set -e

ROOT="$(cd "$(dirname "$0")" && pwd)"

# 设备：不给参数就取唯一一台 physical + available 的 iPhone
DEVICE_ID="${1:-$(xcrun devicectl list devices 2>/dev/null | awk '/physical/ && /available|connected/ {print $3; exit}')}"
if [ -z "$DEVICE_ID" ]; then
  echo "没找到已配对的 iPhone。先用数据线连上、解锁、点「信任」，或传 UDID：./install-to-iphone.sh <UDID>"
  exit 1
fi

# 团队：没给环境变量就从本机开发证书里取（证书名末尾括号里那 10 位）
if [ -z "$DEVELOPMENT_TEAM" ]; then
  DEVELOPMENT_TEAM="$(security find-identity -v -p codesigning 2>/dev/null \
    | grep -o 'Apple Development: .*(\([A-Z0-9]\{10\}\))' \
    | sed -n 's/.*(\([A-Z0-9]\{10\}\))/\1/p' | head -1)"
fi
if [ -z "$DEVELOPMENT_TEAM" ]; then
  echo "本机没有 Apple 开发证书。先在 Xcode → Settings → Accounts 登录 Apple ID。"
  exit 1
fi
echo "设备 $DEVICE_ID · 团队 $DEVELOPMENT_TEAM"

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
