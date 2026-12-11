#!/bin/bash
# 打一个未签名的 ipa，放到 dist/ScreenshotSweeper.ipa
# 未签名 ipa 不能直接双击安装，要用 Sideloadly / AltStore 之类的工具用你自己的 Apple ID 签一次。
set -e

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT/ScreenshotSweeper"

if [ ! -d ScreenshotSweeper.xcodeproj ]; then
  xcodegen generate
fi

xcodebuild -project ScreenshotSweeper.xcodeproj \
  -scheme ScreenshotSweeper \
  -sdk iphoneos \
  -destination 'generic/platform=iOS' \
  -derivedDataPath "$ROOT/build" \
  CODE_SIGNING_ALLOWED=NO \
  build

rm -rf "$ROOT/dist" "$ROOT/Payload"
mkdir -p "$ROOT/dist" "$ROOT/Payload"
cp -R "$ROOT/build/Build/Products/Debug-iphoneos/ScreenshotSweeper.app" "$ROOT/Payload/"

cd "$ROOT"
zip -qry dist/ScreenshotSweeper.ipa Payload
rm -rf Payload
echo "已生成 dist/ScreenshotSweeper.ipa"
