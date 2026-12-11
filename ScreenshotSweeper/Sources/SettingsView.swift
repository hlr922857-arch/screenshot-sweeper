import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var store: SweeperStore
    @EnvironmentObject var swipe: SwipeConfig

    @AppStorage("rule.dedup") private var useDedup = true
    @AppStorage("rule.ocr") private var useOCR = true
    @AppStorage("rule.expiry") private var useExpiry = true
    @AppStorage("rule.imported") private var useImported = true

    @State private var notice: String?

    var body: some View {
        NavigationStack {
            Form {
                swipeSection
                ruleSection
                categorySection
                privacySection
                testSection
                aboutSection
            }
            .navigationTitle("设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
            .alert("方向已调整", isPresented: Binding(
                get: { notice != nil },
                set: { if !$0 { notice = nil } }
            )) {
                Button("知道了", role: .cancel) {}
            } message: {
                Text(notice ?? "")
            }
        }
    }

    // MARK: - 滑动方向

    private var swipeSection: some View {
        Section {
            ForEach(SwipeDirection.allCases) { direction in
                Picker(selection: binding(for: direction)) {
                    Text("不设置").tag(SwipeAction?.none)
                    ForEach(SwipeAction.allCases) { action in
                        Text(action.title).tag(SwipeAction?.some(action))
                    }
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: direction.symbol)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .frame(width: 22)
                        Text(direction.title)
                    }
                }
            }

            Button("恢复默认（下保留 · 左删除 · 上跳过）") {
                swipe.reset()
            }
            .font(.subheadline)
        } header: {
            Text("滑动方向")
        } footer: {
            Text("每个方向可以绑一个动作，同一动作只能绑在一个方向上——绑到新方向时，原来那个方向会自动变成「不设置」。滑卡时拖到未设置的方向，卡片会弹回，不会误操作。")
        }
    }

    private func binding(for direction: SwipeDirection) -> Binding<SwipeAction?> {
        Binding(
            get: { swipe.action(for: direction) },
            set: { newValue in
                let displaced = swipe.set(newValue, for: direction)
                if let displaced, let action = newValue {
                    notice = "「\(action.title)」已从「\(displaced.title)」移到「\(direction.title)」，原方向现在是「不设置」。"
                }
            }
        )
    }

    // MARK: - 识别规则

    private var ruleSection: some View {
        Section {
            Toggle("重复截图去重", isOn: $useDedup)
            Toggle("文字识别 OCR", isOn: $useOCR)
            Toggle("过期取件码 / 验证码", isOn: $useExpiry)
            Toggle("识别从电脑导入的截图", isOn: $useImported)
            Button("重新扫描并重新分类") {
                Task { await store.scan() }
                dismiss()
            }
            .font(.subheadline)
        } header: {
            Text("识别规则")
        } footer: {
            Text("关闭开关后要重新扫描才生效。类目识别依赖 OCR，关掉文字识别后大部分截图会进「其他截图」。\n\n「识别从电脑导入的截图」：系统只给本机按出来的截图打标记，AirDrop、iCloud 同步、从备份恢复的截图不带这个标记。打开后会按「短边等于某块 iPhone 屏幕宽度」再兜一层，相机照片不会被误认。")
        }
    }

    // MARK: - 类目说明

    private var categorySection: some View {
        Section {
            ForEach(ShotCategory.allCases) { category in
                HStack(spacing: 10) {
                    Image(systemName: category.symbol)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(category.color)
                        .frame(width: 22)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(category.title)
                            .font(.subheadline)
                        Text(category.blurb)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text("\(store.count(category))")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
            }
        } header: {
            Text("类目")
        } footer: {
            Text("类目由 OCR 文字里的关键词判断，认不出内容的一律归到「其他截图」，不会硬塞进某个类目。")
        }
    }

    // MARK: - 其余

    private var privacySection: some View {
        Section {
            LabeledContent("网络访问", value: "未使用")
            LabeledContent("照片读取", value: "仅截图")
            LabeledContent("识别位置", value: "本机")
            LabeledContent("相册权限", value: authText)
        } header: {
            Text("隐私")
        } footer: {
            Text("截图里的聊天、验证码、余额都不会离开这台手机。")
        }
    }

    private var testSection: some View {
        Section("测试") {
            Button("载入演示数据") {
                store.loadDemo()
                dismiss()
            }
        }
    }

    private var aboutSection: some View {
        Section {
            LabeledContent("版本", value: "0.2")
            LabeledContent("形态", value: "可编译工程 / 开发中")
        } footer: {
            Text("0.2 改成了按内容类目浏览：网格多选批量处理 + 四向滑卡逐张处理 + 待删池统一确认。")
        }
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
