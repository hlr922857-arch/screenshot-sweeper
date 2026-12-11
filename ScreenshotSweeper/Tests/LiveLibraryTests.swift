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

        XCTAssertEqual(summary.items.count, assets.count, "每张截图都应生成一条记录")
    }
}
