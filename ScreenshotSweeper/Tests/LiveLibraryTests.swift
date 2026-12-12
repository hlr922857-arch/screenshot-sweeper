import XCTest
import Photos
@testable import ScreenshotSweeper

/// 直接扫模拟器/真机相册，打印每张截图的类目与裁决。
/// 相册里没有截图时自动跳过，不会让 CI 变红。
final class LiveLibraryTests: XCTestCase {

    func testScanRealLibrary() async throws {
        let status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        guard status == .authorized || status == .limited else {
            throw XCTSkip("没有相册权限（状态 \(status.rawValue)），跳过")
        }
        let assets = PhotoLibrary.fetchScreenshots()
        guard !assets.isEmpty else {
            throw XCTSkip("相册里没有截图")
        }

        let t0 = Date()
        let summary = await Scanner.scan(useOCR: true, useDedup: true, useExpiry: true) { _ in }
        let cost = Date().timeIntervalSince(t0)

        print("[LIVE] 共 \(summary.items.count) 张，扫描耗时 \(String(format: "%.1f", cost))s")
        for item in summary.items.sorted(by: { $0.created > $1.created }) {
            let d = DateFormatter()
            d.dateFormat = "MM-dd"
            print("[LIVE] \(d.string(from: item.created)) | \(item.category.title) | \(item.bucket) · \(item.reason) · \(item.detail)")
        }

        XCTAssertLessThanOrEqual(summary.items.count, assets.count,
                                 "扫描结果不能比候选集还多")
        let dropped = assets.count - summary.items.count
        print("[LIVE] 尺寸像截图但被 OCR 反证剔除：\(dropped) 张")
        // 素材固定为 22 张（19 张真实截图 + 3 张照片），照片必须全部被剔除
        XCTAssertEqual(dropped, 3, "22 张素材里有 3 张是照片，应全部被文字量反证剔除")
    }
}
