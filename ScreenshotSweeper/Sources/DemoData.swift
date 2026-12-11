import Foundation
import UIKit

/// 相册里没有截图时用的演示数据。
///
/// 关键点：这里**只声明事实**（内容、尺寸、多少天前、是不是重复），
/// 分类结果全部交给 `DecisionEngine` 算。所以改规则以后，模拟器上的演示数据
/// 会立刻跟着变——它同时也是规则的可视化验收，不是写死的假数据。
enum DemoData {

    struct Spec {
        let title: String
        let body: String
        let daysAgo: Int
        /// 拼接长图（渲染更高，像素尺寸也更长）
        var tall: Bool = false
        /// 指向同一数组里较早的那张，表示"重复截图"
        var duplicateOf: Int? = nil
    }

    static var items: [ShotItem] {
        specs.enumerated().map { i, s in
            let created = Date().addingTimeInterval(TimeInterval(-s.daysAgo * 86400))
            let pixel = CGSize(width: 1179, height: s.tall ? 3800 : 2556)

            var duplicateLabel: String?
            if let idx = s.duplicateOf {
                let original = Date().addingTimeInterval(TimeInterval(-specs[idx].daysAgo * 86400))
                duplicateLabel = Scanner.dateFormatter.string(from: original)
            }

            let verdict = DecisionEngine.evaluate(
                DecisionEngine.Input(
                    ocrText: s.title + "\n" + s.body,
                    aspectRatio: Double(pixel.width / pixel.height),
                    ageDays: s.daysAgo,
                    duplicateLabel: duplicateLabel
                )
            )

            let category = CategoryEngine.classify(
                CategoryEngine.Input(
                    text: s.title + "\n" + s.body,
                    aspectRatio: Double(pixel.width / pixel.height)
                )
            )

            return ShotItem(
                id: "demo-\(i)",
                asset: nil,
                image: render(title: s.title, body: s.body, tall: s.tall),
                category: category,
                bucket: verdict.bucket,
                reason: verdict.reason,
                detail: verdict.detail,
                created: created,
                pixelSize: pixel
            )
        }
    }

    static let specs: [Spec] = [
        .init(title: "微信", body: "明天几点到？\n大概八点半\n那我在 A 口等你\n好，到了给你打电话",
              daysAgo: 4, duplicateOf: 7),
        .init(title: "10690329", body: "【菜鸟驿站】您的包裹已到 6 栋 2 单元快递柜，取件码 6-3-2019，请于 24 小时内取件。",
              daysAgo: 6),
        .init(title: "账单详情", body: "¥ 3,280.00\n\n收款方  深圳市某某科技有限公司\n订单号  2026120588990012\n支付方式  余额宝",
              daysAgo: 3),
        .init(title: "为什么我们存了上千张截图", body: "少数派\n\n截图是我们这个时代最廉价的收藏动作。按一下，信息就进了相册，然后再也不会被打开。\n\n清理的价值不在于删除，而在于让留下的东西可被找到。",
              daysAgo: 9, tall: true),
        .init(title: "订单已提交", body: "淘宝 · 12月8日\n\n已付款 ¥ 148.00\n收货地址 深圳市南山区\n运单号 7731 8820 9912",
              daysAgo: 3),
        .init(title: "深圳地铁", body: "1号线 → 2号线\n市民中心 换乘\n预计 28 分钟",
              daysAgo: 12),
        .init(title: "扫一扫", body: "收款码\n有效期 5 分钟",
              daysAgo: 20),
        .init(title: "微信", body: "明天几点到？\n大概八点半\n那我在 A 口等你",
              daysAgo: 15),
        .init(title: "会议纪要", body: "周四 10:30 产品评审\n1. 首页信息层级\n2. 复核流程是否需要撤销\n3. 删除权限的文案",
              daysAgo: 2),
        .init(title: "王者荣耀", body: "MVP  12/3/8\n三杀 · 连击\n胜利\n段位 星耀 III 2 星  战力 68,420",
              daysAgo: 3),
        .init(title: "王者荣耀", body: "MVP  12/3/8\n三杀 · 连击\n胜利\n段位 星耀 III 2 星",
              daysAgo: 1, duplicateOf: 9),
        .init(title: "加好友", body: "扫一扫上面的二维码，加我为好友\n微信号：wxid_8fk2m",
              daysAgo: 3),
        .init(title: "设置", body: "关于本机\n存储空间 128 GB\n电池健康 89%\n蜂窝网络\nWi-Fi",
              daysAgo: 30)
    ]

    static func render(title: String, body: String, tall: Bool) -> UIImage {
        let size = CGSize(width: 620, height: tall ? 1300 : 1100)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: size, format: format)

        return renderer.image { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(origin: .zero, size: size))

            let topBar = UIBezierPath(rect: CGRect(x: 0, y: 0, width: size.width, height: 64))
            UIColor(white: 0.96, alpha: 1).setFill()
            topBar.fill()

            let titleAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 26, weight: .semibold),
                .foregroundColor: UIColor.black
            ]
            (title as NSString).draw(at: CGPoint(x: 36, y: 20), withAttributes: titleAttrs)

            let bodyAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 22),
                .foregroundColor: UIColor(white: 0.18, alpha: 1)
            ]
            let bodyRect = (body as NSString).boundingRect(
                with: CGSize(width: size.width - 72, height: .greatestFiniteMagnitude),
                options: [.usesLineFragmentOrigin],
                attributes: bodyAttrs,
                context: nil
            )
            (body as NSString).draw(
                in: CGRect(x: 36, y: 110, width: size.width - 72, height: bodyRect.height),
                withAttributes: bodyAttrs
            )

            // 用灰条把页面填满，模拟正文内容
            UIColor(white: 0.93, alpha: 1).setFill()
            var y = 110 + bodyRect.height + 46
            var i = 0
            while y < size.height - 60 {
                let w = size.width * (0.52 + CGFloat((i * 7) % 5) * 0.09)
                UIBezierPath(roundedRect: CGRect(x: 36, y: y, width: w, height: 13), cornerRadius: 6).fill()
                y += 44
                i += 1
            }
        }
    }
}
