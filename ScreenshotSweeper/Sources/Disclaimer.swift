import SwiftUI

/// 免责声明文案：与 README.md「免责声明」章节保持一致，改这里要同步改那边。
enum Disclaimer {
    static let items: [(title: String, body: String)] = [
        ("工具性质", "本软件仅为相册整理辅助工具，所有删除操作均由用户本人确认后执行。软件的识别、分类与「建议删除」均为算法推断结果，不构成任何形式的承诺或保证，可能存在漏判、误判（例如把带文字的照片判成截图，或归错类目）。"),
        ("数据风险自担", "照片与截图属于您的重要个人数据。因使用本软件删除任何照片所导致的数据丢失、凭证遗失（如票据、合同、聊天记录截图）、或其他任何直接或间接损失，由您自行承担全部责任，开发者不承担任何赔偿义务。删除的照片默认进入系统「最近删除」保留 30 天，请知悉并善用。"),
        ("重要照片请先备份", "在使用任何批量删除功能前，强烈建议您先通过 iCloud 或其他方式完成备份。开发者没有义务、也无能力为您恢复任何已删除数据。"),
        ("不担保（AS IS）", "本软件按「现状」提供，开发者不对软件的适用性、无错误、不中断作任何明示或默示的保证，包括但不限于对特定用途的适用性、识别准确率的默示担保。"),
        ("责任上限", "在法律允许的最大范围内，开发者对您使用本软件产生的任何损失（包括数据损失、利润损失、机会损失）不承担任何直接、间接、附带或后果性责任。"),
        ("隐私", "本软件不联网、不上传、不收集任何数据，所有识别与分类均在设备本地完成；相册权限仅用于本机读取与删除操作。"),
        ("条款变更", "开发者保留随时修改本声明的权利，修改后的内容以软件最新版本及项目仓库为准。"),
        ("适用法律", "本声明受中华人民共和国法律管辖。若其中任何条款被认定无效，不影响其余条款的效力。")
    ]
}

/// 免责声明页：设置页入口，也可在别处复用。
struct DisclaimerView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("使用本软件前请仔细阅读以下条款。下载、安装或使用本软件，即视为您已阅读、理解并同意本声明的全部内容；若不同意任何条款，请立即停止使用并删除本软件。")
                    .font(.subheadline)
                    .foregroundStyle(.primary)

                ForEach(Disclaimer.items, id: \.title) { item in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(item.title)
                            .font(.subheadline.weight(.semibold))
                        Text(item.body)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .navigationTitle("免责声明")
        .navigationBarTitleDisplayMode(.inline)
        .background(Color(.systemGroupedBackground))
    }
}
