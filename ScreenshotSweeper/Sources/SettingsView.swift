import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var store: SweeperStore

    @AppStorage("rule.dedup") private var useDedup = true
    @AppStorage("rule.ocr") private var useOCR = true
    @AppStorage("rule.expiry") private var useExpiry = true

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("重复截图去重", isOn: $useDedup)
                    Toggle("文字识别 OCR", isOn: $useOCR)
                    Toggle("过期取件码 / 验证码", isOn: $useExpiry)
                } header: {
                    Text("识别规则")
                } footer: {
                    Text("关闭后需要重新扫描才会生效。")
                }

                Section {
                    Text(Rules.keepKeywords.joined(separator: " · "))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } header: {
                    Text("白名单关键词")
                } footer: {
                    Text("截图里出现这些词，会被判定为「建议保留」，默认不会被勾选删除。")
                }

                Section {
                    step(1, "打开「快捷指令」，进入「自动化」，新建个人自动化")
                    step(2, "触发条件选时间，每天 08:00，关闭「运行前询问」")
                    step(3, "添加动作「查找照片」：媒体类型 = 截屏，按创建日期排序")
                    step(4, "添加动作「删除照片」，或只做提醒、回到本 App 点一次")
                } header: {
                    Text("每日自动化")
                } footer: {
                    Text("iOS 不允许 App 在后台静默删照片，删除动作最后仍会经过一次系统确认。快捷指令能把「什么时候扫、扫哪些」自动化，确认这一步绕不过去。")
                }

                Section {
                    LabeledContent("网络访问", value: "未使用")
                    LabeledContent("照片读取", value: "仅截图")
                    LabeledContent("识别位置", value: "本机")
                    LabeledContent("相册权限", value: authText)
                } header: {
                    Text("隐私")
                }

                Section("测试") {
                    Button("载入演示数据") {
                        store.loadDemo()
                        dismiss()
                    }
                }

                Section {
                    LabeledContent("版本", value: "0.1")
                    LabeledContent("形态", value: "原型 / 可编译工程")
                } footer: {
                    Text("这一版是为了验证交互：扫描结果分三堆、滑卡复核、一次确认批量删除。截图收纳（OCR 归档、搜索）是下一版。")
                }
            }
            .navigationTitle("设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }

    private func step(_ n: Int, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text("\(n)")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.blue)
                .frame(width: 18, height: 18)
                .background(Circle().fill(Color.blue.opacity(0.12)))
            Text(text).font(.footnote)
        }
        .padding(.vertical, 2)
    }

    private var authText: String {
        switch store.auth {
        case .authorized: return "完全访问"
        case .limited: return "部分照片"
        case .denied: return "已拒绝"
        case .restricted: return "受限"
        case .notDetermined: return "未决定"
        @unknown default: return "未知"
        }
    }
}
