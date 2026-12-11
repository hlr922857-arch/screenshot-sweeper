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
        for k in keepKeywords where text.contains(k) { return k }
        return nil
    }

    static func expireHit(_ text: String) -> String? {
        for k in expireKeywords where text.contains(k) { return k }
        return nil
    }
}

enum Classifier {

    /// 9x8 灰度差分哈希，64 位
    static func dHash(_ image: UIImage) -> UInt64? {
        guard let cg = image.cgImage else { return nil }
        let w = 9, h = 8
        var pixels = [UInt8](repeating: 0, count: w * h)
        let space = CGColorSpaceCreateDeviceGray()
        guard let ctx = CGContext(
            data: &pixels, width: w, height: h, bitsPerComponent: 8,
            bytesPerRow: w, space: space, bitmapInfo: CGImageAlphaInfo.none.rawValue
        ) else { return nil }
        ctx.interpolationQuality = .low
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))

        var hash: UInt64 = 0
        var bit: UInt64 = 0
        for y in 0..<h {
            for x in 0..<(w - 1) {
                if pixels[y * w + x] > pixels[y * w + x + 1] {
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
        request.recognitionLevel = .fast
        request.usesLanguageCorrection = false
        request.recognitionLanguages = ["zh-Hans", "en-US"]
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
