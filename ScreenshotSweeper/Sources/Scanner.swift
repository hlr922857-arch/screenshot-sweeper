import Foundation
import Photos
import UIKit

enum Scanner {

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
        progress: @escaping (Double) -> Void
    ) async -> ScanSummary {

        let assets = PhotoLibrary.fetchScreenshots()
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
            let candidates = Array(assets.prefix(60))
            let ocrTotal = Double(candidates.count)
            for (i, asset) in candidates.enumerated() {
                if Task.isCancelled { break }
                if let img = await PhotoLibrary.thumbnail(for: asset, maxPixel: 640) {
                    let text = Classifier.ocr(img)
                    if !text.isEmpty { texts[asset.localIdentifier] = text }
                }
                progress(0.55 + (Double(i + 1) / ocrTotal) * 0.42)
            }
        }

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

        for asset in assets {
            let id = asset.localIdentifier
            let text = texts[id] ?? ""
            let px = sizes[id] ?? CGSize(width: asset.pixelWidth, height: asset.pixelHeight)
            let ratio = px.height > 0 ? px.width / px.height : 1
            let created = asset.creationDate ?? Date()
            let ageDays = Int(Date().timeIntervalSince(created) / 86400)

            var bucket: Bucket = .confirm
            var reason = "内容待判断"
            var detail = ""

            if let originalId = duplicateOf[id] {
                bucket = .delete
                reason = "重复截图"
                if let original = items.first(where: { $0.id == originalId }) {
                    detail = "与 \(dateFormatter.string(from: original.created)) 的那张高度相似"
                } else {
                    detail = "与较新的一张高度相似"
                }
            } else if useExpiry, let hit = Rules.expireHit(text), ageDays > 2 {
                bucket = .delete
                reason = "已失效"
                detail = "含「\(hit)」，已过 \(ageDays) 天"
            } else if let hit = Rules.keepHit(text) {
                bucket = .keep
                reason = "含「\(hit)」"
                detail = "通常是要留的凭证"
            } else if ratio < 0.62 {
                bucket = .keep
                reason = "长截图"
                detail = "信息密度高，重截成本大"
            } else if text.count < 4 {
                bucket = .confirm
                reason = "几乎没文字"
                detail = "看不出内容，需要你判断"
            } else {
                bucket = .confirm
                reason = "内容待判断"
                let snippet = text.replacingOccurrences(of: "\n", with: " ")
                detail = String(snippet.prefix(34))
            }

            items.append(ShotItem(
                id: id,
                asset: asset,
                image: images[id],
                bucket: bucket,
                reason: reason,
                detail: detail,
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
