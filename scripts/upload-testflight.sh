#!/usr/bin/env bash
# 归档并上传到 App Store Connect —— 上传成功后才有可能生成 TestFlight 公测链接。
#
# 前置：
#   1. 已加入 Apple Developer Program（付费，99 美元/年）
#   2. App Store Connect 里已创建这个 App，Bundle ID 与 project.yml 一致
#   3. 已创建 App Store Connect API Key（Users and Access → Integrations → App Store Connect API）
#      下载的 .p8 只能下一次，放好
#
# 用法：
#   export DEVELOPMENT_TEAM=ABCDE12345
#   export ASC_KEY_ID=XXXXXXXXXX            # Key ID，10 位
#   export ASC_ISSUER_ID=xxxxxxxx-xxxx-...  # Issuer ID，UUID 形式
#   export ASC_KEY_PATH=~/AuthKey_XXXXXXXXXX.p8
#   ./scripts/upload-testflight.sh
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT/ScreenshotSweeper"

: "${DEVELOPMENT_TEAM:?缺少 DEVELOPMENT_TEAM，填你 Apple Developer 后台的 Team ID}"
: "${ASC_KEY_ID:?缺少 ASC_KEY_ID（App Store Connect API Key ID）}"
: "${ASC_ISSUER_ID:?缺少 ASC_ISSUER_ID（App Store Connect Issuer ID）}"
: "${ASC_KEY_PATH:?缺少 ASC_KEY_PATH（.p8 私钥路径）}"

mkdir -p "$ROOT/dist"
ARCHIVE="$ROOT/dist/ScreenshotSweeper.xcarchive"
EXPORT_DIR="$ROOT/dist/export"
IPA="$EXPORT_DIR/ScreenshotSweeper.ipa"

echo "==> 1/4 归档（Release, 真机）"
xcodebuild -project ScreenshotSweeper.xcodeproj -scheme ScreenshotSweeper \
  -configuration Release -destination 'generic/platform=iOS' \
  -archivePath "$ARCHIVE" \
  DEVELOPMENT_TEAM="$DEVELOPMENT_TEAM" \
  -allowProvisioningUpdates clean archive

echo "==> 2/4 导出 ipa"
cat > "$ROOT/dist/exportOptions.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>method</key>
  <string>app-store-connect</string>
  <key>teamID</key>
  <string>${DEVELOPMENT_TEAM}</string>
  <key>uploadSymbols</key>
  <true/>
  <key>signingStyle</key>
  <string>automatic</string>
</dict>
</plist>
PLIST

xcodebuild -exportArchive -archivePath "$ARCHIVE" \
  -exportPath "$EXPORT_DIR" \
  -exportOptionsPlist "$ROOT/dist/exportOptions.plist" \
  -allowProvisioningUpdates

[[ -f "$IPA" ]] || { echo "导出失败，没找到 $IPA"; exit 1; }
echo "    $IPA"

echo "==> 3/4 上传到 App Store Connect"
# altool 需要把 .p8 放进 ~/.appstoreconnect/private_keys/ 或以 @path 形式给出
mkdir -p ~/.appstoreconnect/private_keys
cp "$ASC_KEY_PATH" ~/.appstoreconnect/private_keys/AuthKey_"$ASC_KEY_ID".p8
xcrun altool --upload-app -f "$IPA" -t ios \
  --apiKey "$ASC_KEY_ID" --apiIssuer "$ASC_ISSUER_ID"

echo "==> 4/4 完成"
cat <<'NEXT'

上传成功。剩下的在网页上点（App Store Connect → 你的 App → TestFlight）：
  1. 等处理完成（10~30 分钟，会收到邮件）
  2. 填「测试信息」：Beta 版描述、测试重点、联系邮箱
  3. 外部测试 → 新建群组 → 添加构建 → 提交 Beta 审核
  4. 审核通过后群组页会出现公开链接：https://testflight.apple.com/join/XXXXXXXX
文案参考仓库根目录的 TESTFLIGHT.md
NEXT
