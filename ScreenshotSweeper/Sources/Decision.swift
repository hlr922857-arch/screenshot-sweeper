import Foundation

/// 分堆裁决：把一张截图的客观事实，变成"建议删除 / 待确认 / 建议保留"加一句理由。
///
/// 这是整个 App 唯一的业务判断点。想改规则改这里就行，不用碰相册、UI、扫描流程。
/// 纯函数、无副作用、不依赖 UIKit，所以可以单测（见 Tests/DecisionTests.swift）。
enum DecisionEngine {

    struct Input {
        /// OCR 出的文字。没跑 OCR 或识别失败就是空串。
        var ocrText: String = ""
        /// 宽 / 高。iPhone 竖屏截图约 0.46，拼接长图往往低于 0.38。
        var aspectRatio: Double = 0.46
        /// 距今天数。
        var ageDays: Int = 0
        /// 若这张是重复截图，填入它指认的原图日期描述（如 "11月3日"）；不是重复则为 nil。
        var duplicateLabel: String? = nil
    }

    struct Output {
        var bucket: Bucket
        var reason: String
        var detail: String
    }

    /// 低于这个宽高比才算"长截图"。普通 iPhone 截图是 0.46 左右，
    /// 早期版本用 0.62 会把所有竖屏截图都当成长图，等于规则失效。
    static let longScreenshotRatio: Double = 0.38

    /// 时效类截图超过这么多天就认为失效（取件码、验证码几乎不会留超过两天）。
    static let expiryGraceDays: Int = 2

    /// 文字少于这个长度视为"几乎没内容"。
    static let minMeaningfulCharacters: Int = 4

    /// 超过这个字数就不按"时效类"处理。取件码、验证码截图的文字只有几十个字；
    /// 一篇讲取件码的文章有几百个字——早先的版本会把这种文章判成"已失效"。
    static let expiryMaxCharacters: Int = 240

    /// 判断顺序很重要：先确认事实（重复），再判断是否过期，最后才看内容价值。
    /// 任何一步说不准都往下走，走到最后是"待确认"，不会误判成删除。
    static func evaluate(_ input: Input, useExpiry: Bool = true) -> Output {
        // 1. 重复截图：最确定的一类，同一屏重截。
        if let label = input.duplicateLabel {
            return Output(bucket: .delete,
                          reason: "重复截图",
                          detail: "与 \(label) 的那张高度相似")
        }

        // 2. 时效类已过期：取件码、验证码、二维码这类，过了两天就没用了。
        //    只对"字少、不是长图"的截图成立——长文章里顺口提到"取件码"是常事，
        //    那种图不该被判成已失效。
        if useExpiry,
           input.ocrText.count <= expiryMaxCharacters,
           input.aspectRatio >= longScreenshotRatio,
           let hit = Rules.expireHit(input.ocrText),
           input.ageDays > expiryGraceDays {
            return Output(bucket: .delete,
                          reason: "已失效",
                          detail: "含「\(hit)」，已过 \(input.ageDays) 天")
        }

        // 3. 白名单关键词：凭证类的东西误删代价最大，优先保护。
        if let hit = Rules.keepHit(input.ocrText) {
            return Output(bucket: .keep,
                          reason: "含「\(hit)」",
                          detail: "通常是要留的凭证")
        }

        // 4. 长截图：重截成本高（要重新滚动、拼接），一律保留。
        if input.aspectRatio < longScreenshotRatio {
            return Output(bucket: .keep,
                          reason: "长截图",
                          detail: "信息密度高，重截成本大")
        }

        // 5. 没文字：大概率是图片、空白页、状态栏，交给用户看一眼。
        if input.ocrText.count < minMeaningfulCharacters {
            return Output(bucket: .confirm,
                          reason: "几乎没文字",
                          detail: "看不出内容，需要你判断")
        }

        // 6. 其余：附上识别出的摘要，让用户在滑卡时能快速判断。
        let snippet = input.ocrText
            .replacingOccurrences(of: "\n", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return Output(bucket: .confirm,
                      reason: "内容待判断",
                      detail: String(snippet.prefix(34)))
    }
}
