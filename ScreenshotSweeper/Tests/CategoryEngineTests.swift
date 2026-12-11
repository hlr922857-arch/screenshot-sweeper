import XCTest
@testable import ScreenshotSweeper

/// 类目识别测试。用户会按类目批量清理，所以**归错类比漏归类更糟**：
/// 一张收据被归到"游戏"，他一键清空游戏截图时就把它删了。
final class CategoryEngineTests: XCTestCase {

    private func classify(_ text: String, ratio: Double = 0.46) -> ShotCategory {
        CategoryEngine.classify(.init(text: text, aspectRatio: ratio))
    }

    // MARK: 用户明确要求内置的三类

    func testReceipt() {
        XCTAssertEqual(classify("账单详情 ¥ 3,280.00 收款方 某某科技 订单号 2026120588"), .receipt)
        XCTAssertEqual(classify("支付成功 实付 ￥28.00"), .receipt)
        XCTAssertEqual(classify("电子发票 合计 1,280 元"), .receipt)
    }

    func testGame() {
        XCTAssertEqual(classify("MVP 12/3/8 三杀 连击 胜利 段位 星耀 III"), .game)
        XCTAssertEqual(classify("抽卡 十连 保底 出金"), .game)
        XCTAssertEqual(classify("战力 68420 副本 通关 结算奖励"), .game)
    }

    func testQRCode() {
        XCTAssertEqual(classify("扫一扫上面的二维码，加我为好友"), .qrCode)
        XCTAssertEqual(classify("收款码 请出示付款码"), .qrCode)
        XCTAssertEqual(classify("条形码 6901234567892"), .qrCode)
    }

    // MARK: 其余类目

    func testVerificationCodeBeatsEverything() {
        // 同时含"二维码"和"验证码"时，验证码更具体
        XCTAssertEqual(classify("短信验证码 5521，5 分钟内有效"), .code)
        XCTAssertEqual(classify("取件码 6-3-2019，请于 24 小时内取件"), .code)
    }

    func testChat() {
        XCTAssertEqual(classify("对方正在输入… 群聊 拍了拍我"), .chat)
    }

    func testMap() {
        XCTAssertEqual(classify("1号线 → 2号线 市民中心 换乘 预计 28 分钟"), .map)
    }

    func testVideo() {
        XCTAssertEqual(classify("第 12 集 已缓存 1080P 倍速 弹幕"), .video)
    }

    func testShopping() {
        XCTAssertEqual(classify("已发货 运单号 7731 8820 9912 快递 物流"), .shopping)
    }

    func testSystem() {
        XCTAssertEqual(classify("关于本机 存储空间 128 GB 电池健康 蜂窝网络"), .system)
    }

    // MARK: 兜底

    func testLongTextFallsBackToArticle() {
        let long = String(repeating: "这是一段正文内容。", count: 20)
        XCTAssertEqual(classify(long), .article)
    }

    func testTallScreenshotWithEnoughTextIsArticle() {
        // 0.31 是拼接长图的典型比例；文字够多才当文章，避免把长图照片也塞进来
        let text = String(repeating: "正文内容若干字。", count: 6)
        XCTAssertEqual(classify(text, ratio: 0.31), .article)
    }

    func testTallScreenshotWithLittleTextStaysOther() {
        // 长图但只有几个字：可能是拼接的图片，不硬塞成文章
        XCTAssertEqual(classify("一些正文文字内容若干", ratio: 0.31), .other)
    }

    func testNoTextIsOther() {
        XCTAssertEqual(classify(""), .other)
        XCTAssertEqual(classify("  \n "), .other)
    }

    func testGenericTextIsOtherRatherThanGuessing() {
        XCTAssertEqual(classify("今天天气不错"), .other)
    }

    func testUnknownNeverBecomesReceiptJustBecauseOfCurrencyLookingText() {
        // 单个"元"字不足以判收据
        XCTAssertEqual(classify("三元桥"), .other)
    }

    // MARK: 演示数据必须覆盖这些类目

    func testDemoDataCoversRequiredCategories() {
        let demo = DemoData.items
        let cats = Set(demo.map(\.category))
        XCTAssertTrue(cats.contains(.game), "演示数据应包含游戏截图")
        XCTAssertTrue(cats.contains(.receipt), "演示数据应包含收据/支付")
        XCTAssertTrue(cats.contains(.qrCode), "演示数据应包含二维码")
        XCTAssertGreaterThanOrEqual(cats.count, 6, "演示数据应覆盖至少 6 个类目")
    }

    /// 逐条核对演示数据会被归到哪一类。
    /// 期望值按"人看到这张图会怎么叫它"写，跑一次就知道规则哪里偏了。
    func testDemoSpecsAreClassifiedAsExpected() {
        let expected: [ShotCategory] = [
            .chat,      // 微信聊天
            .code,      // 菜鸟驿站取件码
            .receipt,   // 账单详情
            .article,   // 少数派长文（长图）
            .shopping,  // 淘宝订单 + 运单号
            .map,       // 地铁换乘
            .qrCode,    // 收款码
            .chat,      // 微信（重复的原图）
            .other,     // 会议纪要：没有类别特征
            .game,      // 王者荣耀战绩
            .game,      // 王者荣耀（重复）
            .qrCode,    // 加好友二维码
            .system     // 设置 / 关于本机
        ]
        XCTAssertEqual(DemoData.specs.count, expected.count)

        for (i, spec) in DemoData.specs.enumerated() where i < expected.count {
            let text = spec.title + "\n" + spec.body
            let ratio = 1179.0 / (spec.tall ? 3800.0 : 2556.0)
            let got = CategoryEngine.classify(.init(text: text, aspectRatio: ratio))
            XCTAssertEqual(got, expected[i], "第 \(i) 条「\(spec.title)」应归到 \(expected[i].title)，实际是 \(got.title)")
        }
    }
}
