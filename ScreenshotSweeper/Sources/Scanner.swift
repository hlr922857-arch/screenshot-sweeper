import Foundation
import Photos
import UIKit

enum Scanner {

    /// OCR 只跑前 N 张：Vision 单张 ~0.3s，几百张会等到怀疑人生。
    /// 超出这个范围的图只有尺寸初筛，没有文字量反证。
    static let ocrCoverage = 60

    static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "M月d日"
        return f
    }()

    static func scan(
        useOCR: Bool,
        useDedup: Bool,
        useExpiry: Bool,
        includeImported: Bool = true,
        progress: @escaping (Double) -> Void
    ) async -> ScanSummary {

        var assets = PhotoLibrary.fetchScreenshots(includeImported: includeImported)
        guard !assets.isEmpty else { return ScanSummary() }

        var hashes: [String: UInt64] = [:]
        var images: [String: UIImage] = [:]
        var texts: [String: String] = [:]
        var sizes: [String: CGSize] = [:]

        let total = Double(assets.count)
        for (i, asset) in assets.enumerated() {
            if Task.isCancelled { return ScanSummary() }
            if let img = await PhotoLibrary.thumbnail(for: asset, maxPixel: 260) {
                images[asset.localIdentifier] = img
                if let h = Classifier.dHash(img) { hashes[asset.localIdentifier] = h }
            }
            sizes[asset.localIdentifier] = CGSize(width: asset.pixelWidth, height: asset.pixelHeight)
            progress(Double(i + 1) / total * (useOCR ? 0.55 : 1.0))
        }

        if useOCR {
            let candidates = Array(assets.prefix(ocrCoverage))
            let ocrTotal = Double(candidates.count)
            var processed = 0
            // Vision 每次请求都是独立的，可以小批并发。串行跑 12 张要 10 秒以上，
            // 几百张时用户会以为卡死。批大小 4 在实际设备上不会把内存顶上去。
            let batch = 4
            var index = 0
            while index < candidates.count {
                if Task.isCancelled { break }
                let chunk = Array(candidates[index..<min(index + batch, candidates.count)])
                await withTaskGroup(of: (String, String).self) { group in
                    for asset in chunk {
                        group.addTask {
                            guard let img = await PhotoLibrary.thumbnail(for: asset, maxPixel: 800) else {
                                return (asset.localIdentifier, "")
                            }
                            return (asset.localIdentifier, Classifier.ocr(img))
                        }
                    }
                    for await (id, text) in group {
                        if !text.isEmpty { texts[id] = text }
                        processed += 1
                        progress(0.55 + (Double(processed) / ocrTotal) * 0.42)
                    }
                }
                index += batch
            }
        }

        // 尺寸初筛会把"竖着裁过的照片"一起放进来（1080×1919 的随手拍长宽比也是 1.78）。
        // 只在 OCR 真正跑过的范围内用文字量反证，否则会把没跑 OCR 的截图误杀。
        var photoLike: Set<String> = []
        if useOCR {
            for asset in assets.prefix(ocrCoverage) where !PhotoLibrary.isSystemFlagged(asset) {
                if PhotoLibrary.isPhotoLike(ocrText: texts[asset.localIdentifier] ?? "") {
                    photoLike.insert(asset.localIdentifier)
                }
            }
        }
        let kept = assets.filter { !photoLike.contains($0.localIdentifier) }
        guard !kept.isEmpty else { return ScanSummary() }
        assets = kept

        // 相似度分组：assets 已按时间倒序，靠前的视为原图
        var duplicateOf: [String: String] = [:]
        if useDedup {
            let ids = assets.map(\.localIdentifier)
            for i in 0..<ids.count {
                if duplicateOf[ids[i]] != nil { continue }
                guard let h = hashes[ids[i]] else { continue }
                for j in (i + 1)..<ids.count {
                    if duplicateOf[ids[j]] != nil { continue }
                    guard let hj = hashes[ids[j]] else { continue }
                    if Classifier.distance(h, hj) <= 8 {
                        duplicateOf[ids[j]] = ids[i]
                    }
                }
            }
        }

        var items: [ShotItem] = []
        items.reserveCapacity(assets.count)

        // 原图 id -> 日期描述，给"重复截图"的理由用
        var dateLabel: [String: String] = [:]

        for asset in assets {
            let id = asset.localIdentifier
            let created = asset.creationDate ?? Date()
            dateLabel[id] = dateFormatter.string(from: created)

            let text = texts[id] ?? ""
            let px = sizes[id] ?? CGSize(width: asset.pixelWidth, height: asset.pixelHeight)
            let ratio = px.height > 0 ? Double(px.width / px.height) : 1
            let ageDays = Int(Date().timeIntervalSince(created) / 86400)

            let verdict = DecisionEngine.evaluate(
                DecisionEngine.Input(
                    ocrText: text,
                    aspectRatio: ratio,
                    ageDays: ageDays,
                    duplicateLabel: duplicateOf[id].map { dateLabel[$0] ?? "较新的那张" }
                ),
                useExpiry: useExpiry
            )

            // 类目和"该不该删"是两个独立判断：先归到哪个类目，再决定建议
            let category = CategoryEngine.classify(
                CategoryEngine.Input(text: text, aspectRatio: ratio)
            )

            items.append(ShotItem(
                id: id,
                asset: asset,
                image: images[id],
                category: category,
                bucket: verdict.bucket,
                reason: verdict.reason,
                detail: verdict.detail,
                created: created,
                pixelSize: px
            ))
        }

        items.sort { a, b in
            if a.bucket != b.bucket {
                return order(a.bucket) < order(b.bucket)
            }
            return a.created > b.created
        }

        let bytes = items.reduce(Int64(0)) { $0 + $1.estimatedBytes }
        progress(1.0)
        return ScanSummary(items: items, totalBytes: bytes)
    }

    static func order(_ b: Bucket) -> Int {
        switch b {
        case .delete: return 0
        case .confirm: return 1
        case .keep: return 2
        }
    }
}
