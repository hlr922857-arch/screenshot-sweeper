import XCTest
@testable import ScreenshotSweeper

/// 规则层测试。判断逻辑是纯函数，能脱离相册和 UI 单独验证，
/// 所以改规则以后先跑这个，比在模拟器里手动翻卡片快得多：
///   xcodebuild test -project ScreenshotSweeper.xcodeproj -scheme ScreenshotSweeper \
///     -destination 'platform=iOS Simulator,name=iPhone 18 Pro'
final class DecisionTests: XCTestCase {

    private func evaluate(
        text: String = "",
        ratio: Double = 0.46,
        age: Int = 0,
        dup: String? = nil,
        useExpiry: Bool = true
    ) -> DecisionEngine.Output {
        DecisionEngine.evaluate(
            .init(ocrText: text, aspectRatio: ratio, ageDays: age, duplicateLabel: dup),
            useExpiry: useExpiry
        )
    }

    // MARK: 重复优先

    func testDuplicateWinsOverEverything() {
        // 即使含凭证关键词、即使刚截的，是重复就判删。
        let out = evaluate(text: "订单号 123456 金额 ¥99", dup: "11月3日")
        XCTAssertEqual(out.bucket, .delete)
        XCTAssertEqual(out.reason, "重复截图")
        XCTAssertTrue(out.detail.contains("11月3日"))
    }

    // MARK: 时效过期

    func testExpiredPickupCodeIsDeleted() {
        let out = evaluate(text: "取件码 8-2-1234", age: 5)
        XCTAssertEqual(out.bucket, .delete)
        XCTAssertEqual(out.reason, "已失效")
    }

    func testFreshVerificationCodeIsNotDeleted() {
        // 当天的验证码可能还在用，不能删。
        let out = evaluate(text: "验证码 5521，5分钟内有效", age: 0)
        XCTAssertNotEqual(out.bucket, .delete)
    }

    func testExpiryRuleCanBeDisabled() {
        let out = evaluate(text: "取件码 8-2-1234", age: 5, useExpiry: false)
        XCTAssertNotEqual(out.bucket, .delete)
        XCTAssertEqual(out.bucket, .confirm)
    }

    // MARK: 白名单保留

    func testReceiptIsKept() {
        for text in ["订单号 12345", "合计金额 ¥1,280.00", "电子发票", "保单号 SF2026"] {
            XCTAssertEqual(evaluate(text: text).bucket, .keep, "「\(text)」应判保留")
        }
    }

    func testKeepBeatsLongScreenshotRule() {
        // 凭证优先于"长截图"，两者都命中时说清楚是因为凭证。
        let out = evaluate(text: "订单详情 已支付 ¥299", ratio: 0.2)
        XCTAssertEqual(out.bucket, .keep)
        XCTAssertTrue(out.reason.contains("订单"))
    }

    // MARK: 长截图

    func testNormalIPhoneScreenshotIsNotTreatedAsLong() {
        // 回归测试：iPhone 竖屏截图宽高比约 0.46，
        // 早期版本阈值写成 0.62，导致所有截图都被判成"长截图保留"，规则形同失效。
        XCTAssertEqual(evaluate(text: "这是一段普通网页的截图内容").bucket, .confirm)
        XCTAssertEqual(evaluate(text: "这是一段普通网页的截图内容", ratio: 0.4616).bucket, .confirm)
    }

    func testLongScreenshotIsKept() {
        // 拼接长图常见 0.10 ~ 0.35，默认 0.46 是普通截图、不该判保留。
        XCTAssertEqual(evaluate(text: "这是一段很长的拼接内容", ratio: 0.15).bucket, .keep)
        XCTAssertEqual(evaluate(text: "这是一段很长的拼接内容", ratio: 0.30).bucket, .keep)
    }

    func testThresholdBoundary() {
        let justAbove = DecisionEngine.longScreenshotRatio + 0.01
        let justBelow = DecisionEngine.longScreenshotRatio - 0.01
        XCTAssertEqual(evaluate(text: "正文内容若干字", ratio: justBelow).bucket, .keep)
        XCTAssertEqual(evaluate(text: "正文内容若干字", ratio: justAbove).bucket, .confirm)
    }

    // MARK: 空内容

    func testTextlessScreenshotNeedsConfirmation() {
        XCTAssertEqual(evaluate(text: "").bucket, .confirm)
        XCTAssertEqual(evaluate(text: "").reason, "几乎没文字")
    }

    func testSnippetIsTruncated() {
        let long = String(repeating: "很长的内容", count: 30)
        let out = evaluate(text: long)
        XCTAssertEqual(out.bucket, .confirm)
        XCTAssertLessThanOrEqual(out.detail.count, 34)
    }

    // MARK: 哈希

    func testHashDistanceIsSymmetric() {
        XCTAssertEqual(Classifier.distance(0, UInt64.max), 64)
        XCTAssertEqual(Classifier.distance(0b1010, 0b1000), 1)
        XCTAssertEqual(Classifier.distance(42, 42), 0)
    }

    // MARK: 时效规则不能误伤长文

    /// 一篇讲"取件码该不该删"的长文，正文里出现"取件码"三个字，
    /// 早先的版本会把它判成"已失效"并建议删除。文字量大的图不该走时效规则。
    func testLongArticleMentioningCodeIsNotExpired() {
        let article = String(repeating: "取件码过期之后应该怎么清理，这一点很值得讨论。", count: 12)
        XCTAssertGreaterThan(article.count, DecisionEngine.expiryMaxCharacters)
        let out = evaluate(text: article, age: 30)
        XCTAssertNotEqual(out.bucket, .delete, "长文不应因为提到「取件码」被判为已失效")
    }

    /// 真正的取件码短信只有几十个字，仍然要判已失效
    func testShortCodeScreenshotIsExpired() {
        let sms = "【菜鸟驿站】您的包裹已到 6 栋 2 单元快递柜，取件码 6-3-2019，请于 24 小时内取件。"
        let out = evaluate(text: sms, age: 6)
        XCTAssertEqual(out.bucket, .delete)
        XCTAssertEqual(out.reason, "已失效")
    }

    // MARK: 金额关键词只认真金额

    func testCurrencyWithoutAmountIsNotKeepKeyword() {
        // 导航截图里的地铁票价，不该被当成"要留的凭证"
        XCTAssertNil(Rules.keepHit("地铁 1号线 ¥5 步行+公交 41 分钟"))
        // 有小数或千分位的才算金额
        XCTAssertEqual(Rules.keepHit("¥ 3,280.00 交易成功"), "¥")
        XCTAssertEqual(Rules.keepHit("合计 ¥148.00"), "¥")
    }
}
