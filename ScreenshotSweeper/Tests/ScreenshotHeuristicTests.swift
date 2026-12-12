import XCTest
@testable import ScreenshotSweeper

/// 截图识别两层门槛：尺寸初筛 + OCR 文字量反证。
/// 尺寸取自真机/微信转发过的真实素材（2026-12-12 实测）。
final class ScreenshotHeuristicTests: XCTestCase {

    func testRealScreenSizesPass() {
        let pass = [
            (1280, 2772),   // 微信转发的 iPhone 截图
            (2772, 1280),   // 横屏游戏截图
            (810, 1440),    // 安卓截图
            (1170, 2532),   // iPhone 13/14
            (1290, 2796),   // iPhone 15 Pro Max
            (640, 1136),    // iPhone SE 一代
            (1080, 1919),   // 竖裁照片也会混进来，靠 OCR 剔除
        ]
        for (w, h) in pass {
            XCTAssertTrue(PhotoLibrary.looksLikeScreenshotSize(width: w, height: h),
                          "\(w)x\(h) 应通过尺寸初筛")
        }
    }

    func testCameraAndCroppedPhotosRejected() {
        let fail = [
            (4032, 3024),   // iPhone 主摄 4:3
            (3024, 4032),
            (1280, 1706),   // 3:4 竖拍
            (2000, 2000),   // 方图
            (450, 800),     // 太小，像是表情包
            (3000, 2000),   // 3:2
            (0, 0),
        ]
        for (w, h) in fail {
            XCTAssertFalse(PhotoLibrary.looksLikeScreenshotSize(width: w, height: h),
                           "\(w)x\(h) 不该被判成截图")
        }
    }

    /// 截图里必然有文字；照片 OCR 一片空白 → 用它反证尺寸放行的照片
    func testPhotoLikeByTextVolume() {
        XCTAssertTrue(PhotoLibrary.isPhotoLike(ocrText: ""))
        XCTAssertTrue(PhotoLibrary.isPhotoLike(ocrText: "  \n "))
        XCTAssertTrue(PhotoLibrary.isPhotoLike(ocrText: "瑞幸"))
        XCTAssertFalse(PhotoLibrary.isPhotoLike(ocrText: "挂号详情 就诊时间 2026-11-28"))
        XCTAssertFalse(PhotoLibrary.isPhotoLike(ocrText: "QQ 音乐 正在播放"))
    }
}
