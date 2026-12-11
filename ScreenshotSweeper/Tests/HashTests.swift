import XCTest
import UIKit
@testable import ScreenshotSweeper

/// 感知哈希的回归测试。这里用的是"竖向长图 + 左上角对齐的文字块"，
/// 正是真机上截图的样子——早先的实现在这种图上会把不同内容判成重复。
final class HashTests: XCTestCase {

    private func tall(blocks: [(CGFloat, CGFloat, CGFloat, CGFloat)], size: CGSize = CGSize(width: 402, height: 874)) -> UIImage {
        let f = UIGraphicsImageRendererFormat()
        f.scale = 3
        return UIGraphicsImageRenderer(size: size, format: f).image { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
            UIColor(white: 0.2, alpha: 1).setFill()
            for b in blocks {
                ctx.fill(CGRect(x: b.0, y: b.1, width: b.2, height: b.3))
            }
        }
    }

    func testSameContentIsNearlyIdentical() {
        let blocks: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [
            (24, 60, 260, 20), (24, 96, 200, 16), (24, 130, 300, 16)
        ]
        let a = tall(blocks: blocks)
        let b = tall(blocks: blocks)
        guard let ha = Classifier.dHash(a), let hb = Classifier.dHash(b) else {
            return XCTFail("hash 计算失败")
        }
        XCTAssertLessThanOrEqual(Classifier.distance(ha, hb), 2)
    }

    func testDifferentLayoutsAreFarApart() {
        // 一张是横条纹（文字行），一张是竖条纹（图标列表），裁方后结构完全不同
        let size = CGSize(width: 402, height: 874)
        let f = UIGraphicsImageRendererFormat()
        f.scale = 3

        let rows = UIGraphicsImageRenderer(size: size, format: f).image { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
            UIColor(white: 0.2, alpha: 1).setFill()
            for i in 0..<12 {
                ctx.fill(CGRect(x: 24, y: 60 + CGFloat(i) * 60, width: 320, height: 22))
            }
        }
        let columns = UIGraphicsImageRenderer(size: size, format: f).image { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
            UIColor(white: 0.2, alpha: 1).setFill()
            for i in 0..<6 {
                ctx.fill(CGRect(x: 24 + CGFloat(i) * 62, y: 80, width: 26, height: 700))
            }
        }

        guard let h1 = Classifier.dHash(rows), let h2 = Classifier.dHash(columns) else {
            return XCTFail("hash 计算失败")
        }
        XCTAssertGreaterThan(Classifier.distance(h1, h2), 8,
                             "竖图上不同布局的截图必须落在重复阈值之外")
    }

    func testSmallEditStaysWithinDuplicateThreshold() {
        // 同一张图改一个字的场景：仍应判为重复
        let a = tall(blocks: [(24, 60, 260, 20), (24, 96, 200, 16), (24, 130, 300, 16)])
        let b = tall(blocks: [(24, 60, 262, 20), (24, 96, 200, 16), (24, 130, 300, 16)])
        guard let h1 = Classifier.dHash(a), let h2 = Classifier.dHash(b) else {
            return XCTFail("hash 计算失败")
        }
        XCTAssertLessThanOrEqual(Classifier.distance(h1, h2), 8)
    }

    /// 长图也要能算哈希（裁剪后不应崩、不应退化成全零）
    func testLongImageHashIsStable() {
        let size = CGSize(width: 402, height: 1400)
        let f = UIGraphicsImageRendererFormat()
        f.scale = 3
        let long = UIGraphicsImageRenderer(size: size, format: f).image { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
            UIColor(white: 0.2, alpha: 1).setFill()
            // 整页都是文字行，中间的方形区域才有内容可比
            for i in 0..<30 {
                ctx.fill(CGRect(x: 24, y: 40 + CGFloat(i) * 44, width: 300 - CGFloat(i % 4) * 40, height: 18))
            }
        }
        guard let h = Classifier.dHash(long) else { return XCTFail("长图 hash 失败") }
        XCTAssertNotEqual(h, 0, "长图不应退化成全零哈希")
    }
}
