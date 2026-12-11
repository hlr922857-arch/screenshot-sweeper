import XCTest
import UIKit
@testable import ScreenshotSweeper

/// 用仓库里的 testshots 真实图片跑一遍「OCR → 规则 → 类目」，
/// 而不是只测纯函数。图不在仓库里时自动跳过（CI 上不会红）。
final class RealImageTests: XCTestCase {

    private var imageDir: String {
        ProcessInfo.processInfo.environment["SHOT_DIR"]
            ?? "/Users/rhl/WorkBuddy/2026-12-11-20-20-44/screenshot-sweeper/import"
    }

    private func load(_ name: String) -> UIImage? {
        let url = URL(fileURLWithPath: imageDir).appendingPathComponent(name)
        guard let data = try? Data(contentsOf: url) else { return nil }
        return UIImage(data: data)
    }

    /// 与 import/ 目录里写入 EXIF 的天数一致
    private let ages: [String: Int] = [
        "01-game.png": 4, "02-game-dup.png": 15, "03-bill.png": 3, "04-chat.png": 1,
        "05-qrpay.png": 20, "06-taobao.png": 5, "07-map.png": 12, "08-article.png": 9,
        "09-pickup.png": 6, "10-settings.png": 30, "11-video.png": 25, "12-doc.png": 2
    ]

    func testRealImagesClassification() throws {
        let names = [
            "01-game.png", "02-game-dup.png", "03-bill.png", "04-chat.png",
            "05-qrpay.png", "06-taobao.png", "07-map.png", "08-article.png",
            "09-pickup.png", "10-settings.png", "11-video.png", "12-doc.png"
        ]
        guard load(names[0]) != nil else {
            throw XCTSkip("没有找到测试图目录：\(imageDir)")
        }

        for name in names {
            guard let img = load(name) else { continue }
            let text = Classifier.ocr(img)
            let ratio = Double(img.size.width / img.size.height)
            let category = CategoryEngine.classify(
                CategoryEngine.Input(text: text, aspectRatio: ratio)
            )
            let keep = Rules.keepHit(text) ?? "-"
            let verdict = DecisionEngine.evaluate(
                DecisionEngine.Input(
                    ocrText: text,
                    aspectRatio: ratio,
                    ageDays: ages[name] ?? 0,
                    duplicateLabel: name == "02-game-dup.png" ? "12月7日" : nil
                )
            )
            print("[SHOT] \(name) | \(category.title) | \(verdict.bucket) · \(verdict.reason) | keep=\(keep) | ocr=\(text.prefix(48))")
        }
    }

    /// 长图必须仍是"长图"比例，否则 DecisionEngine 的长截图保护失效
    func testLongImageRatio() throws {
        guard let img = load("08-article.png") else {
            throw XCTSkip("没有测试图")
        }
        let ratio = Double(img.size.width / img.size.height)
        XCTAssertLessThan(ratio, 0.38, "拼接长图的宽高比应小于 0.38，实际 \(ratio)")
    }
}
