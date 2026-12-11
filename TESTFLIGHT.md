# TestFlight 公测：从零到拿到链接

**结论先说：公测链接只能由 Apple 后台生成，任何人（包括 AI）都没法手写一个出来。**
`https://testflight.apple.com/join/XXXXXXXX` 里的 8 位码，是 App Store Connect 在你提交构建并过审后分配的。

## 你现在卡在哪

| 检查项 | 结果 |
|---|---|
| 钥匙串里的证书 | `Apple Development: jp_rtt@yeah.net` ✅ |
| `Apple Distribution` 证书 | 没有 ❌ |
| Xcode 账号列表 | 空 ❌ |
| 结论 | **没有付费开发者账号**，TestFlight 走不通 |

免费账号（Personal Team）只能签开发证书、装自己手机，**没有 TestFlight，也没有 App Store Connect**。

## 四个门槛与时间

| 步骤 | 操作 | 耗时 | 成本 |
|---|---|---|---|
| 1 | 加入 Apple Developer Program（developer.apple.com/programs，中国区 ¥688/年） | 1~2 天审核（个人账号需要身份证验证） | ¥688/年 |
| 2 | App Store Connect 创建 App，注册唯一 Bundle ID | 10 分钟 | 0 |
| 3 | `./scripts/upload-testflight.sh` 归档上传 | 10 分钟 | 0 |
| 4 | 填测试信息 → 外部测试群组 → 提交 Beta 审核 | 审核 1 天左右 | 0 |

**第 1 步是唯一的硬开销**，其余都是点点鼠标。

## 上传

```bash
export DEVELOPMENT_TEAM=ABCDE12345
export ASC_KEY_ID=XXXXXXXXXX
export ASC_ISSUER_ID=xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx
export ASC_KEY_PATH=~/Downloads/AuthKey_XXXXXXXXXX.p8
./scripts/upload-testflight.sh
```

API Key 在 App Store Connect → Users and Access → Integrations → App Store Connect API 里创建，权限选 **App Manager**。`.p8` 只能下载一次。

不想用 API Key 也行：Xcode → `Product > Archive` → `Distribute App` → `App Store Connect` → `Upload`，效果一样。

## 填哪些字（照抄，改一下即可）

**Beta 版描述**

```
截图管家 0.1（首个测试版）
扫描相册里的截图，自动分成「建议删除 / 待确认 / 建议保留」，左右滑动复核，一次确认批量删除。
所有识别在设备本地完成（Vision OCR + 感知哈希），不上传任何图片，App 内没有任何网络请求。
```

**测试重点（给测试员看的）**

```
1. 第一次打开是否正常申请相册权限；拒绝后是否有引导
2. 首页三个分类的数字，和你的实际感受是否吻合
3. 左滑删除、右滑保留是否跟手；判错的卡片点「结束复核」能不能退出
4. 最后那一次批量删除，系统是否只弹一次确认框
5. 有没有把你的凭证类截图（取件码、订单、票据）误判成「建议删除」
```

**审核备注（App Review Information → Notes）**

```
This app reads the photo library only to find screenshots (PHAsset.mediaSubtypes
.photoScreenshot). Users review a card stack and confirm deletions in one batch via
PHAssetChangeRequest.deleteAssets, which still shows the system confirmation dialog.
No image or text ever leaves the device; the app makes no network requests and has
no server. The "estimated space saved" figure is computed from pixel dimensions, not
from private APIs.
```

这段是**能不能过审的关键**。审核员对「删照片」类 App 很敏感，要明确三点：只读截图、删除有系统弹窗、无网络。

## 常见被打回的原因

| 原因 | 规避 |
|---|---|
| 用途描述太笼统（"优化体验"） | `NSPhotoLibraryUsageDescription` 写清"识别重复/过期截图，本机处理" |
| 首页出现"一键清空" | 文案改成"挑出来的这些"，不承诺自动化 |
| 声称"自动删除" | 实际无法绕过系统弹窗，属于功能描述不实，必被拒 |
| 没有隐私说明 | 加一页说明不做数据收集，或在描述里写清 |

## 审核通过之后

群组页面右上角会出现 **Public Link**，形如：

```
https://testflight.apple.com/join/aB3dE9fG
```

把它放到 README 第一行，任何人点开就能装。**不用 Mac、不用 Apple ID 开发者账号、不用信任证书**——这是 iOS 上唯一一个"点一下就能装"的渠道。

每个构建 90 天过期，到期前重新上传一次即可（版本号 `CFBundleVersion` 递增）。
