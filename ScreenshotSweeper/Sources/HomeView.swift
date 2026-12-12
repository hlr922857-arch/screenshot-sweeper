import SwiftUI
import Photos
import UIKit

/// 首页：按内容类目浏览截图。
/// 每个类目的处置策略不同，所以先让人看清"我有哪些类型的截图"，再进类目处理。
struct HomeView: View {
    @EnvironmentObject var store: SweeperStore
    @State private var path = NavigationPath()
    @State private var showSettings = false

    enum Route: Hashable {
        case category(ShotCategory)
        case swipe(ShotCategory)
        case pending
        case photoManage
    }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(spacing: 14) {
                    if store.isDemo { demoBanner }
                    if store.auth == .denied || store.auth == .restricted { authBanner }
                    heroCard
                    if !store.pendingDeletion.isEmpty { pendingBanner }
                    photoManageCard
                    categoryList
                    privacyNote
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 20)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("相册清理")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showSettings = true } label: {
                        Image(systemName: "gearshape")
                    }
                }
            }
            .navigationDestination(for: Route.self) { route in
                switch route {
                case .category(let category):
                    CategoryView(category: category)
                case .swipe(let category):
                    SwipeView(category: category)
                case .pending:
                    DeletePoolView()
                case .photoManage:
                    PhotoManageView()
                }
            }
            .safeAreaInset(edge: .bottom) { bottomBar }
        }
        .sheet(isPresented: $showSettings) { SettingsView() }
        .task {
            if store.items.isEmpty { await store.scan() }
            handleLaunchArguments()
        }
    }

    // MARK: - 卡片

    private var heroCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("\(store.items.count)")
                    .font(.system(size: 42, weight: .semibold))
                    .monospacedDigit()
                Text("张截图")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Spacer()
                Text("\(store.populatedCategories().count) 个类目")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Text("约 \(formatBytes(store.totalBytes)) · \(lastScanText)")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding(.top, 4)

            ProgressView(value: cleanRatio)
                .tint(.red)
                .padding(.top, 16)

            Text("系统建议删除 \(store.count(.delete)) 张，可省 \(formatBytes(store.bytes(.delete)))")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding(.top, 8)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 20).fill(Color(.secondarySystemGroupedBackground)))
    }

    private var pendingBanner: some View {
        Button {
            path.append(Route.pending)
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "trash.circle.fill")
                    .font(.title3)
                    .foregroundStyle(.red)
                VStack(alignment: .leading, spacing: 2) {
                    Text("待删池 \(store.pendingDeletion.count) 张")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                    Text("约 \(formatBytes(store.pendingBytes))，确认后一次删掉")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(RoundedRectangle(cornerRadius: 16).fill(Color.red.opacity(0.08)))
        }
        .buttonStyle(.plain)
    }

    private var categoryList: some View {
        VStack(spacing: 0) {
            ForEach(Array(store.populatedCategories().enumerated()), id: \.element.category) { i, entry in
                NavigationLink(value: Route.category(entry.category)) {
                    categoryRow(entry.category, count: entry.items.count)
                }
                .buttonStyle(.plain)

                if i < store.populatedCategories().count - 1 {
                    Divider().padding(.leading, 64)
                }
            }
        }
        .background(RoundedRectangle(cornerRadius: 16).fill(Color(.secondarySystemGroupedBackground)))
    }

    private func categoryRow(_ category: ShotCategory, count: Int) -> some View {
        HStack(spacing: 12) {
            Image(systemName: category.symbol)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(category.color)
                .frame(width: 36, height: 36)
                .background(RoundedRectangle(cornerRadius: 10).fill(category.color.opacity(0.12)))

            VStack(alignment: .leading, spacing: 3) {
                Text(category.title)
                    .font(.body)
                    .foregroundStyle(.primary)
                Text(category.blurb)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                Text("\(count)")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                let suggestion = store.items(in: category).filter { $0.bucket == .delete }.count
                if suggestion > 0 {
                    Text("建议删 \(suggestion)")
                        .font(.caption2)
                        .foregroundStyle(.red.opacity(0.8))
                }
            }

            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    /// 照片管理：第二个功能的入口，独立页面，不扫截图
    private var photoManageCard: some View {
        NavigationLink(value: Route.photoManage) {
            HStack(spacing: 12) {
                Image(systemName: "photo.on.rectangle.angled")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.blue)
                    .frame(width: 36, height: 36)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Color.blue.opacity(0.12)))
                VStack(alignment: .leading, spacing: 3) {
                    Text("照片管理")
                        .font(.body)
                        .foregroundStyle(.primary)
                    Text("逐张浏览全部照片 · 下滑翻页 · 左右滑删除")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(RoundedRectangle(cornerRadius: 16).fill(Color(.secondarySystemGroupedBackground)))
        }
        .buttonStyle(.plain)
    }

    private var privacyNote: some View {
        Text("识别全部在本机完成，App 没有网络请求。截图里的聊天、验证码、余额不会离开这台手机。")
            .font(.caption)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 4)
    }

    private var demoBanner: some View {
        HStack(spacing: 8) {
            Image(systemName: "sparkles")
            Text("相册里没有找到截图，当前展示的是演示数据")
                .font(.caption)
            Spacer()
        }
        .foregroundStyle(.orange)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.orange.opacity(0.1)))
    }

    private var authBanner: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("需要相册访问权限")
                .font(.subheadline.weight(.semibold))
            Text("照片与截图都只在本机读取，不会上传。")
                .font(.caption)
                .foregroundStyle(.secondary)
            Button("去设置授权") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
            .font(.subheadline.weight(.medium))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.blue.opacity(0.08)))
    }

    private var bottomBar: some View {
        VStack(spacing: 0) {
            Button {
                Task { await store.scan() }
            } label: {
                HStack(spacing: 8) {
                    if store.isScanning {
                        ProgressView().tint(.white)
                        Text("扫描中 \(Int(scanProgress * 100))%")
                    } else {
                        Image(systemName: "arrow.triangle.2.circlepath")
                        Text("重新扫描截图")
                    }
                }
                .font(.headline)
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .foregroundStyle(.white)
                .background(
                    RoundedRectangle(cornerRadius: 14)
                        .fill(store.isScanning ? Color.blue.opacity(0.6) : Color.blue)
                )
            }
            .disabled(store.isScanning)
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 6)
        .background(.ultraThinMaterial)
    }

    // MARK: - 计算

    private var scanProgress: Double {
        if case .scanning(let p) = store.phase { return p }
        return 0
    }

    private var cleanRatio: Double {
        guard !store.items.isEmpty else { return 0 }
        return Double(store.count(.delete)) / Double(store.items.count)
    }

    private var lastScanText: String {
        guard let d = store.lastScan else { return "还没扫描" }
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return "扫描于 \(f.string(from: d))"
    }

    /// 截图验证用的启动参数
    private func handleLaunchArguments() {
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-settings") { showSettings = true }
        if args.contains("-pending") {
            if store.pendingDeletion.isEmpty {
                // 截图 / 演示用：先把建议删除的几张放进待删池，好看清界面
                store.addToPending(Set(store.items.filter { $0.bucket == .delete }.prefix(4).map(\.id)))
            }
            if path.isEmpty { path.append(Route.pending) }
            return
        }
        if args.contains("-photos"), path.isEmpty {
            path.append(Route.photoManage)
            return
        }
        if args.contains("-review") {
            // 优先进有"建议删除"的类目，便于验证滑卡与标记
            let target = store.populatedCategories()
                .first { $0.items.contains { $0.bucket == .delete } }?.category
                ?? store.populatedCategories().first?.category
            guard let target, path.isEmpty else { return }
            if args.contains("-swipe") {
                path.append(Route.swipe(target))
            } else {
                path.append(Route.category(target))
            }
        }
    }
}

func formatBytes(_ bytes: Int64) -> String {
    let mb = Double(bytes) / 1_048_576
    if mb >= 1024 { return String(format: "%.2f GB", mb / 1024) }
    return String(format: "%.0f MB", mb)
}
