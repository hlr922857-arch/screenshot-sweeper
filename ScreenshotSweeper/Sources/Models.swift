import Foundation
import SwiftUI
import Photos
import UIKit

// MARK: - 内容类目

/// 按内容把截图归类。用户按类目浏览和清理，比"删 / 不删"两堆更符合直觉：
/// 游戏截图可以全清，收据要留，验证码看完就废——每个类目的处置策略本来就不同。
enum ShotCategory: String, CaseIterable, Identifiable, Hashable {
    case receipt    // 收据 / 支付记录
    case code       // 验证码 / 取件码
    case qrCode     // 二维码 / 条码
    case game       // 游戏截图
    case chat       // 聊天记录
    case social     // 社交 / 帖子
    case shopping   // 购物 / 物流
    case map        // 地图 / 行程
    case video      // 视频 / 影视
    case article    // 文章 / 网页
    case document   // 文档 / 表格
    case system     // 设置 / 系统界面
    case other      // 其他

    var id: String { rawValue }

    var title: String {
        switch self {
        case .receipt:  return "收据 / 支付"
        case .code:     return "验证码 / 取件码"
        case .qrCode:   return "二维码"
        case .game:     return "游戏截图"
        case .chat:     return "聊天记录"
        case .social:   return "社交 / 帖子"
        case .shopping: return "购物 / 物流"
        case .map:      return "地图 / 行程"
        case .video:    return "视频 / 影视"
        case .article:  return "文章 / 网页"
        case .document: return "文档 / 表格"
        case .system:   return "系统界面"
        case .other:    return "其他截图"
        }
    }

    /// 网格与列表里的一行说明
    var blurb: String {
        switch self {
        case .receipt:  return "账单、小票、付款成功页，建议留"
        case .code:     return "看完就没用，过两天自动失效"
        case .qrCode:   return "一次性码居多，扫过即可清"
        case .game:     return "结算、抽卡、战绩，通常可批量清"
        case .chat:     return "聊天片段，多数是转给别人的临时截图"
        case .social:   return "点赞、评论、帖子截图"
        case .shopping: return "订单、物流、商品页"
        case .map:      return "路线、导航、行程"
        case .video:    return "播放页、剧集、缓存界面"
        case .article:  return "长文、公众号、网页正文"
        case .document: return "表格、合同、附件预览"
        case .system:   return "设置页、关于本机、存储空间"
        case .other:    return "没认出内容，交给你判断"
        }
    }

    var symbol: String {
        switch self {
        case .receipt:  return "doc.text.fill"
        case .code:     return "number.square.fill"
        case .qrCode:   return "qrcode"
        case .game:     return "gamecontroller.fill"
        case .chat:     return "bubble.left.and.bubble.right.fill"
        case .social:   return "heart.text.square.fill"
        case .shopping: return "bag.fill"
        case .map:      return "map.fill"
        case .video:    return "play.rectangle.fill"
        case .article:  return "text.alignleft"
        case .document: return "tablecells.fill"
        case .system:   return "gearshape.fill"
        case .other:    return "photo.on.rectangle"
        }
    }

    var color: Color {
        switch self {
        case .receipt:  return .green
        case .code:     return .orange
        case .qrCode:   return .teal
        case .game:     return .purple
        case .chat:     return .blue
        case .social:   return .pink
        case .shopping: return .indigo
        case .map:      return .cyan
        case .video:    return .red
        case .article:  return .brown
        case .document: return .mint
        case .system:   return .gray
        case .other:    return .secondary
        }
    }
}

// MARK: - 系统建议

/// 系统对单张截图的处置建议。和类目是两个独立维度：
/// 类目回答"这是什么"，建议回答"该不该删"。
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

// MARK: - 滑动动作与方向

/// 用户对一张图做出的处置。第三个选项是"跳过"——这一张先不决定，放回队尾。
enum SwipeAction: String, CaseIterable, Identifiable, Hashable {
    case keep, delete, skip

    var id: String { rawValue }

    var title: String {
        switch self {
        case .keep:   return "保留"
        case .delete: return "删除"
        case .skip:   return "跳过"
        }
    }

    var shortTitle: String { title }

    var symbol: String {
        switch self {
        case .keep:   return "checkmark"
        case .delete: return "trash"
        case .skip:   return "arrow.uturn.forward"
        }
    }

    var color: Color {
        switch self {
        case .keep:   return .green
        case .delete: return .red
        case .skip:   return .gray
        }
    }
}

enum SwipeDirection: String, CaseIterable, Identifiable, Hashable {
    case up, down, left, right

    var id: String { rawValue }

    var title: String {
        switch self {
        case .up:    return "向上"
        case .down:  return "向下"
        case .left:  return "向左"
        case .right: return "向右"
        }
    }

    var symbol: String {
        switch self {
        case .up:    return "arrow.up"
        case .down:  return "arrow.down"
        case .left:  return "arrow.left"
        case .right: return "arrow.right"
        }
    }

    /// 卡片飞出动画的终点偏移
    var exitOffset: CGSize {
        switch self {
        case .up:    return CGSize(width: 0, height: -900)
        case .down:  return CGSize(width: 0, height: 900)
        case .left:  return CGSize(width: -700, height: 0)
        case .right: return CGSize(width: 700, height: 0)
        }
    }

    /// 卡片飞出时的旋转角度
    var exitRotation: Double {
        switch self {
        case .left:  return -16
        case .right: return 16
        default:     return 0
        }
    }
}

// MARK: - 条目

struct ShotItem: Identifiable, Hashable {
    let id: String
    var asset: PHAsset?
    var image: UIImage?
    var category: ShotCategory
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
    func count(_ category: ShotCategory) -> Int {
        items.filter { $0.category == category }.count
    }
}
