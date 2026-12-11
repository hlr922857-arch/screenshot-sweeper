import Foundation
import Photos
import UIKit

enum PhotoLibrary {

    static func currentStatus() -> PHAuthorizationStatus {
        PHPhotoLibrary.authorizationStatus(for: .readWrite)
    }

    static func requestAccess() async -> PHAuthorizationStatus {
        await withCheckedContinuation { cont in
            PHPhotoLibrary.requestAuthorization(for: .readWrite) { status in
                cont.resume(returning: status)
            }
        }
    }

    static func fetchScreenshots(includeImported: Bool = true) -> [PHAsset] {
        let options = PHFetchOptions()
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        let result = PHAsset.fetchAssets(with: .image, options: options)
        var out: [PHAsset] = []
        out.reserveCapacity(result.count)
        result.enumerateObjects { asset, _, _ in
            if asset.mediaSubtypes.contains(.photoScreenshot) {
                out.append(asset)
            } else if includeImported, looksLikeScreenshot(asset) {
                out.append(asset)
            }
        }
        return out
    }

    /// 真机上的截图自带 `.photoScreenshot` 标记，但**从电脑导入、从 iCloud 同步下来、
    /// 从备份恢复的截图没有这个标记**（系统只认"在这台设备上按出来的"）。
    /// 这类图片只能靠尺寸判断：真截图的短边一定等于某块 iPhone 屏幕的原生宽度，
    /// 且长宽比落在手机屏幕的范围内（16:9 的 1.78 到拼接长图的 4+）。
    /// 相机照片的常见比例是 3:2 / 4:3，不会被认成截图。
    static func looksLikeScreenshot(_ asset: PHAsset) -> Bool {
        guard asset.mediaType == .image else { return false }
        let w = CGFloat(asset.pixelWidth), h = CGFloat(asset.pixelHeight)
        guard w > 0, h > 0 else { return false }
        let shortEdge = min(w, h)
        let widths = iphoneScreenWidths.union([UIScreen.main.nativeBounds.width])
        guard widths.contains(shortEdge) else { return false }
        let ratio = max(w, h) / shortEdge
        return ratio >= 1.6 && ratio <= 5.0
    }

    /// 历代 iPhone 的原生像素宽度（竖屏时的宽度）。刻意不含 iPad 宽度：
    /// 系统自带的示例照片里就有 1668×2500（3:2），加进来会误判。
    private static let iphoneScreenWidths: Set<CGFloat> = [
        640, 750, 828, 1080, 1125, 1170, 1179, 1206, 1242, 1284, 1290
    ]

    static func thumbnail(for asset: PHAsset, maxPixel: CGFloat) async -> UIImage? {
        await withCheckedContinuation { (cont: CheckedContinuation<UIImage?, Never>) in
            let options = PHImageRequestOptions()
            options.deliveryMode = .highQualityFormat
            options.resizeMode = .fast
            options.isNetworkAccessAllowed = true

            let lock = NSLock()
            var resumed = false

            PHImageManager.default().requestImage(
                for: asset,
                targetSize: CGSize(width: maxPixel, height: maxPixel),
                contentMode: .aspectFit,
                options: options
            ) { image, info in
                lock.lock()
                if resumed { lock.unlock(); return }
                let cancelled = (info?[PHImageCancelledKey] as? Bool) ?? false
                let degraded = (info?[PHImageResultIsDegradedKey] as? Bool) ?? false
                if cancelled {
                    resumed = true
                    lock.unlock()
                    cont.resume(returning: nil)
                    return
                }
                if degraded { lock.unlock(); return }
                resumed = true
                lock.unlock()
                cont.resume(returning: image)
            }
        }
    }

    static func delete(_ assets: [PHAsset]) async throws {
        guard !assets.isEmpty else { return }
        try await PHPhotoLibrary.shared().performChanges {
            PHAssetChangeRequest.deleteAssets(assets as NSArray)
        }
    }
}
