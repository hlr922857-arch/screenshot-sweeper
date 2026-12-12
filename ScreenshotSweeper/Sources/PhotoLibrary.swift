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

    /// 全部照片（照片管理页用）：不筛截图，按拍摄时间倒序。
    static func fetchAllPhotos() -> [PHAsset] {
        let options = PHFetchOptions()
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        options.predicate = NSPredicate(format: "mediaType == %d", PHAssetMediaType.image.rawValue)
        let result = PHAsset.fetchAssets(with: .image, options: options)
        var out: [PHAsset] = []
        out.reserveCapacity(result.count)
        result.enumerateObjects { asset, _, _ in out.append(asset) }
        return out
    }

    /// 照片管理页只需要能读；limited（部分照片）也允许
    static func isReadable(_ status: PHAuthorizationStatus) -> Bool {
        status == .authorized || status == .limited
    }

    /// 真机截图自带 `.photoScreenshot` 标记，但**从电脑导入、经微信/QQ 转过一手、
    /// 从 iCloud 同步或备份恢复的截图没有这个标记**（系统只认"在这台设备上按出来的"）。
    static func isSystemFlagged(_ asset: PHAsset) -> Bool {
        asset.mediaSubtypes.contains(.photoScreenshot)
    }

    /// 没有系统标记时的**尺寸初筛**：手机屏幕的短边在 600–1500 之间，
    /// 长宽比 1.5（4:3 之外）到 5.0（拼接长图）。比旧版的"屏幕宽度白名单"宽，
    /// 因为微信转发的截图会被压到 1280 宽、安卓机是 1080/810，白名单永远列不全。
    ///
    /// 尺寸初筛一定会放进"竖着裁过的照片"（1080×1919 的随手拍就是 1.78，和屏幕一样）。
    /// 这层交给 OCR 兜：截图里必然有文字，照片通常一个都认不出来，
    /// 见 `Scanner` 里的 `isPhotoLike` 剔除。
    static func looksLikeScreenshot(_ asset: PHAsset) -> Bool {
        guard asset.mediaType == .image else { return false }
        return looksLikeScreenshotSize(width: asset.pixelWidth, height: asset.pixelHeight)
    }

    /// 纯尺寸判断，抽出来是为了能单测（PHAsset 在单测里造不出来）
    static func looksLikeScreenshotSize(width: Int, height: Int) -> Bool {
        guard width > 0, height > 0 else { return false }
        let shortEdge = CGFloat(min(width, height))
        guard shortEdge >= 600, shortEdge <= 1500 else { return false }
        let ratio = CGFloat(max(width, height)) / shortEdge
        return ratio >= 1.5 && ratio <= 5.0
    }

    /// 尺寸像截图、但 OCR 几乎认不出字 → 判为照片。阈值来自实测：
    /// 22 张真实截图里最少的也有 47 个字，3 张照片全是 0。
    static func isPhotoLike(ocrText: String) -> Bool {
        let chars = ocrText.unicodeScalars.filter { !CharacterSet.whitespacesAndNewlines.contains($0) }.count
        return chars < 8
    }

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
