# 截图管家 ScreenshotSweeper

iPhone 截图整理：扫描 → 本地打分 → 滑卡复核 → 一次确认批量删除。
识别全部在设备端完成（Vision + 感知哈希），没有任何网络请求。

![首页](screenshots/home.png)

## 别人怎么用（重要）

iOS 没有"下载即安装"这回事——所有 App 都必须签名。按受众选一条：

| 方式 | 使用者要做什么 | 门槛 | 有效期 |
|---|---|---|---|
| **TestFlight**（推荐） | 装 TestFlight，点你给的邀请链接 | 无 | 每个构建 90 天 |
| App Store | 搜索下载 | 无 | 永久 |
| 源码 | 装 Xcode，⌘R | 需要 Mac | 永久 |
| 未签名 ipa + Sideloadly | 电脑自签 | 需要电脑 + Apple ID | 7 天 |

想让普通人"点一下就能用"，只有 TestFlight 这一条路，需要 99 美元/年的 Apple Developer Program。

## 自己编译

```bash
brew install xcodegen
cd ScreenshotSweeper && xcodegen generate
open ScreenshotSweeper.xcodeproj
```

真机调试只需要告诉 Xcode 用哪个签名团队：打开工程 → 选中 target → `Signing & Capabilities` → Team 选你的账号。工程本身不带硬编码的 Team ID，fork 之后不会踩到别人的证书。

想换 Bundle ID 就改 `project.yml` 里的 `PRODUCT_BUNDLE_IDENTIFIER`，再 `xcodegen generate`。

打未签名 ipa（给 Sideloadly / AltStore 用）：

```bash
./scripts/package-ipa.sh      # 产物在 dist/ScreenshotSweeper.ipa
```

## 装到自己的 iPhone

```bash
DEVELOPMENT_TEAM=ABCDE12345 ./install-to-iphone.sh
```

前提：Xcode 里登录过一次 Apple ID（Xcode → Settings → Accounts）。否则会报 `No Accounts`，建不出描述文件。

装完首次打开如果提示「未受信任的开发者」：设置 → 通用 → VPN与设备管理 → 信任对应证书。

> 工程里带 `OTHER_SWIFT_FLAGS = -disable-sandbox`。某些机器上 swift 宏插件服务在沙盒内起不来，`@State` 会报 `malformed response`，这个开关用来绕过。你本地正常的话可以删掉。

## 结构

```
Sources/
  App.swift            入口
  Models.swift         Bucket / ShotItem
  PhotoLibrary.swift   权限、取截图、缩略图、批量删除
  Classifier.swift     dHash + OCR + 关键词规则
  Scanner.swift        扫描流水线（缩略图 → 哈希 → OCR → 分堆）
  Store.swift          状态与动作
  HomeView.swift       首页：三堆概览
  ReviewView.swift     滑卡复核 + 删除
  SettingsView.swift   规则开关、白名单、快捷指令步骤
  DemoData.swift       演示数据（相册为空时）
```

## 已实现

- 截图识别：`PHAsset.mediaSubtypes.contains(.photoScreenshot)`
- 去重：9×8 灰度差分哈希，汉明距离 ≤ 8 判为重复，保留较新一张
- OCR：Vision `VNRecognizeTextRequest`（中英）
- 规则：含「订单/金额/单号/凭证…」→ 建议保留；含「取件码/验证码/二维码…」且超 2 天 → 已失效；长截图（宽高比 < 0.62）→ 保留
- 复核：左滑删、右滑留，可随时「结束复核」
- 删除：`PHAssetChangeRequest.deleteAssets`，系统弹窗确认一次
- 设置：规则开关（UserDefaults）、白名单展示、快捷指令自动化步骤

## 没做的

- 空间占用是像素估算（`w*h*0.55`），不是真实文件大小 —— 取真实大小要走私有 KVC，会被审核卡
- 后台自动扫描：iOS 不允许，只能靠快捷指令个人自动化触发
- 截图收纳（OCR 归档 + 全文搜索）—— 下一版
- 撤销删除：依赖系统「最近删除」30 天
