# 截图管家 ScreenshotSweeper

iPhone 相册清理工具：扫描相册里的截图 → 按内容分到 13 个类目 → 网格多选或四向滑卡逐张处理 → 待删池统一确认。
识别全部在设备端完成（Vision OCR + 感知哈希），**代码里没有任何网络请求**。

<table>
<tr>
<td><img src="screenshots/home.png" width="196"></td>
<td><img src="screenshots/category.png" width="196"></td>
<td><img src="screenshots/swipe.png" width="196"></td>
<td><img src="screenshots/drag.png" width="196"></td>
</tr>
<tr>
<td align="center">按类目总览</td>
<td align="center">网格多选</td>
<td align="center">逐张滑卡</td>
<td align="center">拖动时的反馈</td>
</tr>
<tr>
<td><img src="screenshots/result.png" width="196"></td>
<td><img src="screenshots/pending.png" width="196"></td>
<td><img src="screenshots/settings.png" width="196"></td>
<td></td>
</tr>
<tr>
<td align="center">看完一类</td>
<td align="center">待删池</td>
<td align="center">滑动方向可改</td>
<td></td>
</tr>
</table>

SwiftUI / iOS 17+ / 无第三方依赖 / MIT。

---

## 30 秒跑起来

```bash
brew install xcodegen
cd ScreenshotSweeper && xcodegen generate
open ScreenshotSweeper.xcodeproj       # 选任意 iPhone，⌘R
```

相册里没有截图时自动加载演示数据（13 张，覆盖 10 个类目），**不申请权限也能看到完整界面和完整交互**。

---

## 三条主流程

| 入口 | 适合 | 操作 |
|---|---|---|
| 类目 → 网格 | "这一类我全不要" | 点缩略图多选 → 加入待删 → 批量 |
| 类目 → 逐张处理 | "我得看一眼" | 上下左右滑，每张给一个动作 |
| 首页 → 待删池 | 收尾 | 逐项可移出 → 确认删除，系统只弹一次 |

**滑动默认**：向下 = 保留，向左 = 删除，向上 = 跳过，向右不绑定。
四个方向都能在设置里改成任意动作（保留 / 删除 / 跳过 / 不设置），同一动作只能绑一个方向。

拖动时的反馈是三层叠加：卡片跟手位移并倾斜 → 中央出现「松手删除」大字标签 + 卡片描边变色 → 底部方向图例对应项高亮放大。松手超过 100pt 才生效，不到阈值弹回；删除用 rigid 触觉，保留用 success 提示音效，跳过用 soft。

---

## 怎么认定一张图是截图

真机截图自带 `.photoScreenshot` 标记，但**导入的、经微信转过一手的一律没有**。所以分两道闸：

1. **尺寸初筛**（`PhotoLibrary.looksLikeScreenshotSize`）：短边 600–1500，长宽比 1.5–5.0。旧版用"iPhone 屏幕宽度白名单"，1280/810 这种微信压缩后的宽度全被漏掉，已废弃。
2. **文字量反证**（`PhotoLibrary.isPhotoLike`）：第一道闸必然放进"竖着裁过的照片"（1080×1919 随手拍的长宽比也是 1.78）。截图里一定有字，照片通常一个字都认不出来 —— OCR 少于 8 字就判为照片剔除。

这条线是拿 22 张真实素材的量出来的：19 张截图最少的一张 47 个字（王者荣耀局内聊天、和平精英排名条这种字少的也算），3 张照片全是 0 个字，中间没有灰区。

## 类目怎么分的

内置 13 类：收据/支付、验证码/取件码、二维码、游戏截图、聊天记录、社交/帖子、购物/物流、地图/行程、视频/影视、文章/网页、文档/表格、系统界面、其他。

判断是四级的（`Sources/CategoryEngine.swift`）：

1. **强特征词**：出现「验证码」「段位」「换乘」「已发货」这种词就直接定类，顺序即优先级
2. **计分**：没有强特征时，哪一类的普通词命中 ≥2 个算哪一类
3. **横屏判定**：宽高比 ≥1.6 的截图只可能是游戏 / 视频 / 横屏网页。视频在前一步已判掉，剩下的只要有 2 个游戏词（队友、闪现、信号区、存活…）就是游戏截图
4. **兜底**：**竖屏**长文 → 文章；横屏长文 → 其他（横屏没有"长文"，字多通常是对局结算面板）

**宁可归到"其他"，也不硬塞**。归错类会让用户按类目批量清理时删掉不该删的东西，所以「会议纪要」这类没有类别特征的截图就留在"其他"里。

类目和"该不该删"是两个独立维度：类目回答"这是什么"，系统建议回答"重复/已失效/凭证"。

| 系统建议 | 触发条件 |
|---|---|
| 建议删除 | 与更早截图 dHash 距离 ≤8（重复）；含「取件码/验证码/二维码」且超 2 天（已失效） |
| 建议保留 | 含「订单/金额/单号/凭证/发票/合同…」；宽高比 <0.38 的拼接长图 |
| 待确认 | 其余，卡片上附 34 字识别摘要 |

---

## 想改什么，改哪里

| 需求 | 文件 |
|---|---|
| 类目判断规则、关键词表 | `Sources/CategoryEngine.swift` |
| "该不该删"的规则 | `Sources/Decision.swift` |
| 滑动方向默认值 / 持久化 | `Sources/SwipeConfig.swift` |
| 四向手势、反馈、飞出动画 | `Sources/SwipeView.swift` |
| 类目网格、多选、批量标记 | `Sources/CategoryView.swift` |
| 待删池与提交删除 | `Sources/DeletePoolView.swift` |
| 扫描流水线、OCR 数量上限 | `Sources/Scanner.swift` |
| dHash 与 OCR 实现 | `Sources/Classifier.swift` |
| 换图标 | `Resources/Assets.xcassets/AppIcon.appiconset/icon-1024.png` |

规则层全是纯函数（`CategoryEngine` / `DecisionEngine`），改了跑测试就能知道有没有改坏，不用上模拟器一张张滑。

---

## 测试

```bash
cd ScreenshotSweeper
xcodebuild test -project ScreenshotSweeper.xcodeproj -scheme ScreenshotSweeper \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro' CODE_SIGNING_ALLOWED=NO
```

50 个用例：类目识别 17、删除建议 12、滑动方向映射 7、截图识别启发式 3、dHash 与真实图片 11。规则层 0.1 秒内跑完，真实图片与真实相册用例各需十几秒（要解码 PNG、要读模拟器相册）。

`Tests/RealImageTests.swift` 拿 `testshots/` 里的 12 张仿真截图 + 2 张相机照片跑完整识别链路，断言两类反例：截图要认出类目，相机照片不许被判成截图。`Tests/LiveLibraryTests.swift` 直接读模拟器相册，跑通"授权 → 取截图 → 分类 → 删除建议"全流程。

其中两个是回归测试：

- **长截图阈值** 曾经写成 0.62，而 iPhone 竖屏截图宽高比约 0.46 —— 等于所有截图都被判"长截图保留"，规则完全失效。现在是 0.38。
- **一篇文章曾被判成"社交/帖子"**，因为正文里出现"收藏"二字命中了强特征。现在平台泛词下移到计分表，并且长图文章在计分前就先判掉。

### 真实素材实测（2026-12-12）

拿 22 张从微信里存下来的真实图跑（王者荣耀局内聊天/结算、和平精英排名、挂号详情、群聊、天气日历、抖音、豆包、随手拍…）：

| 指标 | 结果 |
|---|---|
| 截图识别 | 19 / 19，3 张照片零误判 |
| 类目 | 游戏 5、其他 5、文章 4、收据 3、聊天 1、地图 1 |
| 扫描耗时 | 19 张含 OCR，约 8 秒 |

这一轮改出三件事：屏幕宽度白名单换成宽范围 + OCR 反证（原来 1280 宽的微信截图一张都认不出来）；补上王者/和平精英的真实词表；横屏长文不再当文章。另外修了两个只有真实数据才会暴露的排版 bug —— 横屏缩略图把自适应网格撑变形、滑卡卡片上下留大片空白。

---

## 必须接受的三个 iOS 事实

| 事实 | 后果 |
|---|---|
| 删除必须走 `PHAssetChangeRequest.deleteAssets`，系统一定弹确认框 | 不存在"后台自动删"；只能"自动挑 + 用户确认一次" |
| App 不能常驻后台定时运行 | 不存在"每天自动清"；定时只能靠快捷指令个人自动化 |
| 网页拿不到相册写入权限（读取也只能靠用户手动选图） | 这个能力只能是原生 App |

另外：**空间占用是估算**（`像素数 × 0.55`）。真实大小要走私有 KVC，上架会被拒。

---

## 已知短板（欢迎 PR）

- [ ] OCR 只跑前 60 张（`Scanner.ocrCoverage`），超出部分只有尺寸初筛、没有文字量反证
- [ ] 竖着裁过的照片如果碰巧有 8 个字以上（菜单牌、广告牌），仍会被当成截图
- [ ] 抖音/豆包这类内容流、"天气日历"长截图目前归到「文章 / 网页」；群聊截图 OCR 糊掉时也会落到文章
- [ ] 重复检测 O(n²) 两两比较，几千张会卡，应换 BK-tree 或按时间分桶
- [ ] 类目关键词表是中文场景堆出来的，换语言基本要重写
- [ ] 无撤销，依赖系统「最近删除」30 天
- [ ] 没有截图归档 / 全文搜索（OCR 结果没落盘）
- [ ] 无本地化，文案全中文写死
- [ ] `project.yml` 带 `OTHER_SWIFT_FLAGS = -disable-sandbox`。某些机器上 swift 宏插件服务在沙盒内起不来（`@State` 报 `malformed response`）。**你的环境正常就把这行删掉**

---

## 安装到自己的 iPhone

```bash
DEVELOPMENT_TEAM=ABCDE12345 ./install-to-iphone.sh
```

需要 Xcode 里登录过一次 Apple ID（`Xcode → Settings → Accounts`）。装完首次打开提示「未受信任的开发者」：设置 → 通用 → VPN与设备管理 → 信任对应证书。
只想让别人装、不编译：看 [TESTFLIGHT.md](TESTFLIGHT.md)（需付费开发者账号）。

---

## 目录

```
ScreenshotSweeper/
  project.yml               XcodeGen 工程定义（.xcodeproj 是产物，改配置改这里）
  Sources/
    App.swift               入口，注入 Store 与 SwipeConfig
    Models.swift            ShotCategory / Bucket / SwipeAction / SwipeDirection / ShotItem
    PhotoLibrary.swift      权限、取截图、缩略图、批量删除
    Classifier.swift        dHash + OCR + 关键词表
    CategoryEngine.swift    内容分类（纯函数）
    Decision.swift          删除建议（纯函数）
    Scanner.swift           扫描流水线
    SwipeConfig.swift       四向映射与持久化
    Store.swift             状态、待删池、决定记录
    HomeView.swift          类目总览
    CategoryView.swift      网格 + 多选 + 批量标记
    SwipeView.swift         四向滑卡 + 反馈 + 结果
    DeletePoolView.swift    待删池 + 提交
    SettingsView.swift      方向配置、识别开关、类目说明
    DemoData.swift          演示数据（只声明事实，分类走真实规则）
  Tests/
    CategoryEngineTests.swift
    DecisionTests.swift
    SwipeConfigTests.swift
    HashTests.swift          dHash 距离与阈值
    ScreenshotHeuristicTests.swift  尺寸初筛 + 文字量反证
    RealImageTests.swift     真实 PNG 跑全链路
    LiveLibraryTests.swift   读模拟器相册跑一次扫描
  testshots/                 12 张仿真截图 + 2 张相机照片 + 2 张屏幕比例照片
  import/                    同批图带 EXIF 日期，用于验证"已失效"（脚本生成，不入库）
  screenshots/               README 里的界面图
scripts/upload-testflight.sh  归档并上传 App Store Connect
scripts/probe-ocr.swift       一次性评估：打印每张图的尺寸与 OCR 字数
scripts/make-import.sh        生成带日期的 import/ 素材
scripts/package-ipa.sh        打未签名 ipa
```

`.xcodeproj` 由 `xcodegen generate` 生成，别直接改 pbxproj。

## 调试启动参数

参数只在冷启动时生效，**每次先 terminate**，否则 `simctl` 只是把已运行的 App 切到前台：

```bash
UDID=$(xcrun simctl list devices booted -j | grep -o '"udid" : "[^"]*"' | head -1 | cut -d'"' -f4)
run() { xcrun simctl terminate $UDID com.rhl.ScreenshotSweeper; sleep 1; xcrun simctl launch $UDID com.rhl.ScreenshotSweeper "$@"; }

run -review          # 进类目网格
run -review -select  # 多选态
run -review -swipe   # 滑卡页
run -review -swipe -drag     # 拖动中的反馈
run -review -swipe -result   # 看完一类的结果页
run -pending         # 待删池
run -settings        # 设置
```

想自己造数据：`xcrun simctl addmedia $UDID testshots/*.png`（`import/` 里是带日期的同一批图，用于验证"已失效"规则）。

## 免责声明

使用本软件前请仔细阅读以下条款。**下载、安装或使用本软件，即视为您已阅读、理解并同意本声明的全部内容。** 若不同意任何条款，请立即停止使用并删除本软件。

1. **工具性质**：本软件仅为相册整理辅助工具，所有删除操作均由用户本人确认后执行。软件的识别、分类与"建议删除"均为算法推断结果，**不构成任何形式的承诺或保证**，可能存在漏判、误判（例如把带文字的照片判成截图，或归错类目）。

2. **数据风险自担**：照片与截图属于用户的重要个人数据。用户因使用本软件删除任何照片所导致的**数据丢失、凭证遗失（如票据、合同、聊天记录截图）、或其他任何直接或间接损失，由用户自行承担全部责任**，开发者不承担任何赔偿义务。删除的照片默认进入系统「最近删除」保留 30 天，请知悉并善用。

3. **重要照片请先备份**：在使用任何批量删除功能前，强烈建议用户自行通过 iCloud 或其他方式完成备份。开发者未义务、也无能力为用户恢复任何已删除数据。

4. **不担保（AS IS）**：本软件按"现状"提供，开发者不对软件的适用性、无错误、不中断作任何明示或默示的保证，包括但不限于对特定用途的适用性、识别准确率的默示担保。

5. **责任上限**：在法律允许的最大范围内，开发者对用户使用本软件产生的任何损失（包括数据损失、利润损失、机会损失）**不承担任何直接、间接、附带或后果性责任**。

6. **隐私**：本软件不联网、不上传、不收集任何数据，所有识别与分类均在设备本地完成；相册权限仅用于本机读取与删除操作。

7. **条款变更**：开发者保留随时修改本声明的权利，修改后的内容以本仓库最新版本为准。

8. **适用法律**：本声明受中华人民共和国法律管辖。若其中任何条款被认定无效，不影响其余条款的效力。

## License

MIT
