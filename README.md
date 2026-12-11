# 截图管家 ScreenshotSweeper

iPhone 截图整理 App：扫描相册里的截图 → 本地打分分成三堆 → 滑卡复核 → 一次确认批量删除。
识别全部在设备端完成（Vision OCR + 感知哈希），**代码里没有任何网络请求**。

<table>
<tr>
<td><img src="screenshots/home.png" width="200"></td>
<td><img src="screenshots/review.png" width="200"></td>
<td><img src="screenshots/result.png" width="200"></td>
<td><img src="screenshots/settings.png" width="200"></td>
</tr>
<tr>
<td align="center">首页：三堆概览</td>
<td align="center">滑卡复核</td>
<td align="center">完成</td>
<td align="center">设置</td>
</tr>
</table>

SwiftUI / iOS 17+ / 无第三方依赖 / 10 个源文件 / MIT。

---

## 30 秒跑起来

```bash
brew install xcodegen
cd ScreenshotSweeper && xcodegen generate
open ScreenshotSweeper.xcodeproj       # 选任意 iPhone，⌘R
```

相册里没有截图时自动加载演示数据，**不申请权限也能看到完整界面**，方便你改 UI。

也可以只跑命令行：

```bash
cd ScreenshotSweeper
xcodebuild -project ScreenshotSweeper.xcodeproj -scheme ScreenshotSweeper \
  -sdk iphonesimulator -destination 'platform=iOS Simulator,name=iPhone 18 Pro' \
  CODE_SIGNING_ALLOWED=NO build
```

真机：打开工程 → target → `Signing & Capabilities` → 选自己的 Team → 改 Bundle ID → ⌘R。
工程**不含任何硬编码 Team ID**，fork 下来不会撞到别人的证书。

---

## 想改什么，改哪里

| 你的需求 | 动这个文件 |
|---|---|
| 调整判定规则（什么该删、什么该留） | `Sources/Decision.swift` — 唯一的业务判断点，纯函数 |
| 加/删关键词 | `Sources/Classifier.swift` 的 `Rules.keepKeywords` / `expireKeywords` |
| 换相似度算法（从 dHash 换成 pHash、aHash） | `Sources/Classifier.swift` 的 `dHash` |
| 改扫描流程、并发、OCR 数量上限 | `Sources/Scanner.swift` |
| 改界面 | `HomeView` / `ReviewView` / `SettingsView` |
| 加权限引导、空态、错误提示 | `Sources/Store.swift` |
| 换图标 | `Resources/Assets.xcassets/AppIcon.appiconset/icon-1024.png` |

`Decision.swift` 是故意抽出来的：它不 import UIKit、不碰相册，输入几个数值、输出一个结论。改规则的完整循环是 **改 `Decision.swift` → 跑测试 → 立刻知道有没有改坏**，不用上模拟器一张张滑。

---

## 判定规则

按顺序判断，前一条命中就不往下走。**说不准的一律不删**。

| # | 条件 | 结果 |
|---|---|---|
| 1 | 与更早的截图 dHash 汉明距离 ≤ 8 | 删除 · 重复截图 |
| 2 | 含「取件码/验证码/二维码/有效期…」且超过 2 天 | 删除 · 已失效 |
| 3 | 含「订单/金额/单号/凭证/发票/合同…」 | 保留 · 凭证类 |
| 4 | 宽高比 < 0.38（拼接长图） | 保留 · 重截成本高 |
| 5 | 识别出的文字少于 4 个字符 | 待确认 · 几乎没文字 |
| 6 | 其余 | 待确认 · 附识别摘要 |

- **第 4 条的阈值是 0.38，不是 0.62。** iPhone 竖屏截图宽高比约 0.46，早期版本写成 0.62，导致所有截图都被判成"长截图保留"，整条规则形同失效——`Tests/DecisionTests.swift` 里有回归测试锁住这一点。
- 关键词表是中文场景（取件码、电子发票、保单）堆出来的，换语言/换国家基本得重写第 2、3 条。

---

## 测试

```bash
cd ScreenshotSweeper
xcodebuild test -project ScreenshotSweeper.xcodeproj -scheme ScreenshotSweeper \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro' CODE_SIGNING_ALLOWED=NO
```

12 个用例，全部打在规则层：重复优先、过期判定、凭证保留、长截图阈值边界、摘要截断、哈希距离。0.02 秒跑完。

---

## 必须接受的三个 iOS 事实

改代码之前先看这三条，它们决定了**有些需求写不出来不是水平问题**：

| 事实 | 后果 |
|---|---|
| 删除照片必须走 `PHAssetChangeRequest.deleteAssets`，且系统一定弹确认框，无法绕过 | 不存在"后台自动删"；只能"自动挑出来 + 用户确认一次" |
| App 不能常驻后台定时运行 | 不存在"每天自动清一次"；要定时只能靠快捷指令个人自动化（设置页里写了 4 步配置） |
| 网页、快捷指令都拿不到相册写入权限（网页连读都只能靠用户手动选图） | 所以这个能力**只能**是原生 App，这也是这个仓库存在的理由 |

还有一条不算事实但同样是坑：**空间占用是估算值**（`像素数 × 0.55`）。真实文件大小要走私有 KVC，上架必被拒。首页那句"约 15 MB"就是这么来的。

---

## 已知短板（欢迎直接 PR）

- [ ] OCR 只跑前 60 张，超出部分不进内容规则，只靠去重兜底（`Scanner.swift` 里硬编码，应改成按时间窗或分批入队）
- [ ] 相似度是 O(n²) 两两比较，几千张会卡；应换 BK-tree 或按时间分桶后比较
- [ ] 无撤销。依赖系统「最近删除」30 天
- [ ] 规则全硬编码，设置页那几个开关只控制"用不用"，不能自定义阈值
- [ ] 没有截图收纳（OCR 归档 + 全文搜索）。这是把一次性工具变成日用品的方向，也是这个仓库最值得往下做的一件事
- [ ] 无本地化，文案全中文写死
- [ ] `project.yml` 带 `OTHER_SWIFT_FLAGS = -disable-sandbox`。某些机器上 swift 宏插件服务在沙盒内起不来（`@State` 报 `malformed response`），这个开关用来绕过。**你的环境正常就把这行删掉**

---

## 安装到自己的 iPhone

```bash
DEVELOPMENT_TEAM=ABCDE12345 ./install-to-iphone.sh
```

需要 Xcode 里至少登录过一次 Apple ID（`Xcode → Settings → Accounts`），否则报 `No Accounts`，建不出描述文件。
装完首次打开提示「未受信任的开发者」：设置 → 通用 → VPN与设备管理 → 信任对应证书。

只会给别人装、不想编译的，看 [TESTFLIGHT.md](TESTFLIGHT.md)（需要付费开发者账号，¥688/年）。

---

## 目录

```
ScreenshotSweeper/
  project.yml              XcodeGen 工程定义（唯一真相，.xcodeproj 是产物）
  Sources/
    App.swift              入口
    Models.swift           Bucket / ShotItem / ScanSummary
    PhotoLibrary.swift     权限、取截图、缩略图、批量删除
    Classifier.swift       dHash + OCR + 关键词表
    Decision.swift         分堆规则（纯函数，可单测）
    Scanner.swift          扫描流水线
    Store.swift            状态与动作
    HomeView.swift         首页
    ReviewView.swift       滑卡复核 + 删除
    SettingsView.swift     规则开关、白名单、快捷指令步骤
    DemoData.swift         演示数据
  Tests/
    DecisionTests.swift    规则层单测
install-to-iphone.sh       编译签名装机（Team 用参数传）
scripts/package-ipa.sh     打未签名 ipa
scripts/upload-testflight.sh  归档并上传 App Store Connect
prototype.html             纯前端可点原型（说明交互用，无真实功能）
```

`.xcodeproj` 由 `xcodegen generate` 生成，改配置请改 `project.yml`，别直接改 pbxproj。

## License

MIT
