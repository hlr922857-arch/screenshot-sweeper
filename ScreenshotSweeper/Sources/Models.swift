import Foundation
import SwiftUI
import Photos
import UIKit

enum Bucket: String, CaseIterable, Identifiable, Hashable {
    case delete, confirm, keep

    var id: String { rawValue }

    var title: String {
        switch self {
        case .delete: return "建议删除"
        case .confirm: return "待确认"
        case .keep: return "建议保留"
        }
    }

    var blurb: String {
        switch self {
        case .delete: return "重复、已失效、相册里已有原图"
        case .confirm: return "信息说不准，交给你看一眼"
        case .keep: return "含金额、单号、凭证，通常有用"
        }
    }

    var color: Color {
        switch self {
        case .delete: return .red
        case .confirm: return .orange
        case .keep: return .green
        }
    }

    var symbol: String {
        switch self {
        case .delete: return "trash.fill"
        case .confirm: return "questionmark.circle.fill"
        case .keep: return "checkmark.shield.fill"
        }
    }
}

struct ShotItem: Identifiable, Hashable {
    let id: String
    var asset: PHAsset?
    var image: UIImage?
    var bucket: Bucket
    var reason: String
    var detail: String
    var created: Date
    var pixelSize: CGSize

    var estimatedBytes: Int64 {
        Int64(pixelSize.width * pixelSize.height * 0.55)
    }

    func hash(into hasher: inout Hasher) { hasher.combine(id) }

    static func == (lhs: ShotItem, rhs: ShotItem) -> Bool { lhs.id == rhs.id }
}

struct ScanSummary {
    var items: [ShotItem] = []
    var totalBytes: Int64 = 0

    func count(_ bucket: Bucket) -> Int { items.filter { $0.bucket == bucket }.count }
    func bytes(_ bucket: Bucket) -> Int64 {
        items.filter { $0.bucket == bucket }.reduce(0) { $0 + $1.estimatedBytes }
    }
}
