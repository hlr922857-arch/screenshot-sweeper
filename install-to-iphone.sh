#!/bin/bash
# 装到你的 iPhone 上。
# 用法：./install-to-iphone.sh            # 自动取唯一连上的真机 + 证书里的 Team ID
#       ./install-to-iphone.sh <UDID>     # 指定设备
#       DEVELOPMENT_TEAM=ABCDE12345 ./install-to-iphone.sh   # 指定团队
set -e

ROOT="$(cd "$(dirname "$0")" && pwd)"

# 设备：优先插线那台（connected），没有再退到无线配对过的（available）
pick_device() {
  xcrun devicectl list devices 2>/dev/null \
    | awk -v pat="$1" '/physical/ && $0 ~ pat {for(i=1;i<=NF;i++) if($i=="(UDID)"){print $(i-1); exit}}'
}
DEVICE_ID="${1:-$(pick_device connected)}"
if [ -z "$DEVICE_ID" ]; then
  DEVICE_ID="$(pick_device "available")"
fi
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
BUNDLE_ID="com.rhl.ScreenshotSweeper"
if xcodebuild -project "$ROOT/ScreenshotSweeper/ScreenshotSweeper.xcodeproj" \
  -scheme ScreenshotSweeper \
  -destination "id=$DEVICE_ID" \
  -derivedDataPath "$ROOT/build" \
  DEVELOPMENT_TEAM="$DEVELOPMENT_TEAM" \
  CODE_SIGN_STYLE=Automatic \
  -allowProvisioningUpdates \
  build; then
  APP="$ROOT/build/Build/Products/Debug-iphoneos/ScreenshotSweeper.app"
else
  # 自动签名失败（xcodebuild 读不到账号凭据时）→ 手动签名：
  # 无签名构建 + 复用 UserData 里最新有效描述文件 + 本机证书 codesign
  echo "  自动签名失败，改走手动签名…"
  xcodebuild -project "$ROOT/ScreenshotSweeper/ScreenshotSweeper.xcodeproj" \
    -scheme ScreenshotSweeper \
    -destination "generic/platform=iOS" \
    -derivedDataPath "$ROOT/build" \
    CODE_SIGNING_ALLOWED=NO \
    build
  APP="$ROOT/build/Build/Products/Debug-iphoneos/ScreenshotSweeper.app"
  PROFILE="$(ls -t ~/Library/Developer/Xcode/UserData/Provisioning\ Profiles/*.mobileprovision 2>/dev/null | head -1)"
  [ -n "$PROFILE" ] || { echo "没有可用的描述文件（Provisioning Profiles 为空）。在 Xcode → Settings → Apple Accounts 里登录后重跑。"; exit 1; }
  PROFILE_APP_ID="$(security cms -D -i "$PROFILE" | plutil -extract Entitlements.application-identifier raw -o - -)"
  case "$PROFILE_APP_ID" in
    *.com.rhl.ScreenshotSweeper) ;;
    *) echo "最新描述文件是别的 App（$PROFILE_APP_ID），且未过期。请在 Xcode 里重新构建一次本工程生成新描述文件。"; exit 1 ;;
  esac
  EXP="$(security cms -D -i "$PROFILE" | plutil -extract ExpirationDate raw -o - -)"
  if [ "$(date -j -f '%Y-%m-%dT%H:%M:%SZ' "$EXP" '+%s')" -lt "$(date '+%s')" ]; then
    echo "描述文件已过期（$EXP）。在 Xcode 里打开工程按 Cmd+R 构建一次即可续期。"; exit 1
  fi
  echo "  复用描述文件：$(basename "$PROFILE") · 有效期至 $EXP"
  PREFIX="${PROFILE_APP_ID%%.*}"
  cat > /tmp/ss.entitlements <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>application-identifier</key>
	<string>${PREFIX}.com.rhl.ScreenshotSweeper</string>
	<key>keychain-access-groups</key>
	<array>
		<string>${PREFIX}.*</string>
	</array>
	<key>get-task-allow</key>
	<true/>
	<key>com.apple.developer.team-identifier</key>
	<string>${PREFIX}</string>
</dict>
</plist>
EOF
  cp "$PROFILE" "$APP/embedded.mobileprovision"
  # 先签嵌套的 dylib（未签名的 debug dylib 会导致 dyld 拒绝加载、一打开就闪退），再签主程序
  find "$APP" -name "*.dylib" -exec codesign --force --sign "Apple Development: jp_rtt@yeah.net" --timestamp=none {} \;
  codesign --force --sign "Apple Development: jp_rtt@yeah.net" \
    --entitlements /tmp/ss.entitlements --timestamp=none "$APP"
fi

echo "3/3 安装…"
xcrun devicectl device install app --device "$DEVICE_ID" "$APP"

echo "完成。首次打开如果提示「未受信任的开发者」，到 设置 → 通用 → VPN与设备管理 里信任你的开发证书。"
