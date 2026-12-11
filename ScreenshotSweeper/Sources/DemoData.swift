import Foundation
import UIKit

enum DemoData {

    struct Spec {
        let title: String
        let body: String
        let reason: String
        let detail: String
        let bucket: Bucket
        let daysAgo: Int
        let tall: Bool
    }

    static var items: [ShotItem] {
        specs.enumerated().map { i, s in
            let image = render(title: s.title, body: s.body, tall: s.tall)
            return ShotItem(
                id: "demo-\(i)",
                asset: nil,
                image: image,
                bucket: s.bucket,
                reason: s.reason,
                detail: s.detail,
                created: Date().addingTimeInterval(TimeInterval(-s.daysAgo * 86400)),
                pixelSize: CGSize(width: 1179, height: s.tall ? 3800 : 2556)
            )
        }
    }

    static let specs: [Spec] = [
        .init(title: "微信", body: "明天几点到？\n大概八点半\n那我在 A 口等你\n好，到了给你打电话",
              reason: "重复截图", detail: "与 11月3日 的那张高度相似",
              bucket: .delete, daysAgo: 4, tall: false),
        .init(title: "10690329", body: "【菜鸟驿站】您的包裹已到 6 栋 2 单元快递柜，取件码 6-3-2019，请于 24 小时内取件。",
              reason: "已失效", detail: "含「取件码」，已过 6 天",
              bucket: .delete, daysAgo: 6, tall: false),
        .init(title: "账单详情", body: "¥ 3,280.00\n\n收款方  深圳市某某科技有限公司\n订单号  2026120588990012\n支付方式  余额宝",
              reason: "含「订单」", detail: "通常是要留的凭证",
              bucket: .keep, daysAgo: 3, tall: false),
        .init(title: "为什么我们存了上千张截图", body: "少数派\n\n截图是我们这个时代最廉价的收藏动作。按一下，信息就进了相册，然后再也不会被打开。\n\n清理的价值不在于删除，而在于让留下的东西可被找到。",
              reason: "长截图", detail: "信息密度高，重截成本大",
              bucket: .keep, daysAgo: 9, tall: true),
        .init(title: "订单已提交", body: "淘宝 · 12月8日\n\n已付款 ¥ 148.00\n收货地址 深圳市南山区\n运单号 7731 8820 9912",
              reason: "含「单号」", detail: "通常是要留的凭证",
              bucket: .keep, daysAgo: 3, tall: false),
        .init(title: "深圳地铁", body: "1号线 → 2号线\n市民中心 换乘\n预计 28 分钟",
              reason: "内容待判断", detail: "路线图，可能已经用完了",
              bucket: .confirm, daysAgo: 12, tall: false),
        .init(title: "扫一扫", body: "收款码\n有效期 5 分钟",
              reason: "已失效", detail: "含「有效期」，一次性码",
              bucket: .delete, daysAgo: 20, tall: false),
        .init(title: "视频", body: "第 12 集 已缓存\n画质 1080P",
              reason: "重复截图", detail: "同一画面截了 4 次",
              bucket: .delete, daysAgo: 15, tall: false),
        .init(title: "会议纪要", body: "周四 10:30 产品评审\n1. 首页信息层级\n2. 复核流程是否需要撤销\n3. 删除权限的文案",
              reason: "内容待判断", detail: "会议记录，建议确认后再删",
              bucket: .confirm, daysAgo: 2, tall: false)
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
