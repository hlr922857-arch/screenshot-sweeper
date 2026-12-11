import Foundation
import UIKit
import Vision

enum Rules {
    static let keepKeywords = [
        "订单", "单号", "金额", "¥", "￥", "付款", "支付", "发票", "凭证", "回执",
        "合同", "保修", "航班", "车票", "座位", "酒店", "预订", "预约", "报名",
        "收据", "账号", "余额", "流水", "报销", "工单", "病历", "保单"
    ]

    static let expireKeywords = [
        "取件码", "验证码", "取货码", "提货码", "二维码", "扫码", "有效期",
        "请在", "小时内", "临时密码"
    ]

    static func keepHit(_ text: String) -> String? {
        for k in keepKeywords {
            if k == "¥" || k == "￥" {
                // 只认真金额：`¥ 3,280.00` 算，地铁票价 `¥5` 不算。
                // 否则一张导航截图里的"预计 ¥5"就会被当成要留的凭证。
                if let r = text.range(of: "¥|￥", options: .regularExpression) {
                    let after = text[r.upperBound...].trimmingCharacters(in: .whitespaces)
                    if let first = after.first, first.isNumber,
                       after.dropFirst().contains(where: { $0 == "." || $0 == "," }) {
                        return k
                    }
                }
                continue
            }
            if text.contains(k) { return k }
        }
        return nil
    }

    static func expireHit(_ text: String) -> String? {
        for k in expireKeywords where text.contains(k) { return k }
        return nil
    }
}

enum Classifier {

    /// 9x8 灰度差分哈希，64 位
    ///
    /// 必须先按中心裁成正方形再缩到 9x8。直接把 1206x2622 的竖屏截图压成 9x8，
    /// 每格要吃掉几百行像素，左边对齐的文字布局几乎一样，实测不同内容只差 1~11 位，
    /// 阈值 8 会把购物、二维码、取件码统统判成"同一张的重复"。
    /// 裁方之后：真重复 = 0~1 位，不同内容 ≥13 位，阈值才有意义。
    static func dHash(_ image: UIImage) -> UInt64? {
        guard let cg = image.cgImage else { return nil }
        let w = CGFloat(cg.width), h = CGFloat(cg.height)
        let side = min(w, h)
        let square = cg.cropping(to: CGRect(x: (w - side) / 2, y: (h - side) / 2,
                                            width: side, height: side)) ?? cg

        let gw = 9, gh = 8
        var pixels = [UInt8](repeating: 0, count: gw * gh)
        let space = CGColorSpaceCreateDeviceGray()
        guard let ctx = CGContext(
            data: &pixels, width: gw, height: gh, bitsPerComponent: 8,
            bytesPerRow: gw, space: space, bitmapInfo: CGImageAlphaInfo.none.rawValue
        ) else { return nil }
        ctx.interpolationQuality = .high
        ctx.draw(square, in: CGRect(x: 0, y: 0, width: gw, height: gh))

        var hash: UInt64 = 0
        var bit: UInt64 = 0
        for y in 0..<gh {
            for x in 0..<(gw - 1) {
                if pixels[y * gw + x] > pixels[y * gw + x + 1] {
                    hash |= (UInt64(1) << bit)
                }
                bit += 1
            }
        }
        return hash
    }

    static func distance(_ a: UInt64, _ b: UInt64) -> Int {
        (a ^ b).nonzeroBitCount
    }

    static func ocr(_ image: UIImage) -> String {
        guard let cg = image.cgImage else { return "" }
        let request = VNRecognizeTextRequest()
        // 必须是 .accurate：.fast 对中文几乎不可用，
        // 同一张账单图 .fast 出来是 "iIEtJiiffjxx?ai**FR/tsXI"，.accurate 才能出 "账单详情 收款方 订单号"。
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = false
        request.recognitionLanguages = ["zh-Hans", "en-US"]
        request.minimumTextHeight = 0.008
        let handler = VNImageRequestHandler(cgImage: cg, orientation: .up, options: [:])
        do {
            try handler.perform([request])
        } catch {
            return ""
        }
        let observations = request.results ?? []
        return observations.compactMap { $0.topCandidates(1).first?.string }.joined(separator: " ")
    }
}
