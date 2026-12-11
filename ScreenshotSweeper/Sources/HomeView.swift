import SwiftUI
import Photos
import UIKit

struct HomeView: View {
    @EnvironmentObject var store: SweeperStore
    @State private var path = NavigationPath()
    @State private var showSettings = false

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(spacing: 14) {
                    if store.isDemo { demoBanner }
                    if store.auth == .denied || store.auth == .restricted { authBanner }
                    heroCard
                    bucketList
                    explainerCard
                    privacyNote
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 20)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("截图管家")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showSettings = true } label: {
                        Image(systemName: "gearshape")
                    }
                }
            }
            .navigationDestination(for: Bucket.self) { bucket in
                ReviewView(bucket: bucket)
            }
            .safeAreaInset(edge: .bottom) { bottomBar }
        }
        .sheet(isPresented: $showSettings) { SettingsView() }
        .task {
            if store.items.isEmpty { await store.scan() }
            if ProcessInfo.processInfo.arguments.contains("-review"), path.isEmpty {
                path.append(Bucket.delete)
            }
            if ProcessInfo.processInfo.arguments.contains("-settings") {
                showSettings = true
            }
        }
    }

    // MARK: - 卡片

    private var heroCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("\(store.items.count)")
                    .font(.system(size: 42, weight: .semibold, design: .default))
                    .monospacedDigit()
                Text("张截图")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Spacer()
            }
            Text("约 \(formatBytes(store.totalBytes)) · \(lastScanText)")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding(.top, 4)

            ProgressView(value: cleanRatio)
                .tint(.red)
                .padding(.top, 16)

            Text("其中 \(store.count(.delete)) 张可以清理，清完省 \(formatBytes(store.bytes(.delete)))")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding(.top, 8)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 20).fill(Color(.secondarySystemGroupedBackground)))
    }

    private var bucketList: some View {
        VStack(spacing: 0) {
            ForEach(Bucket.allCases) { bucket in
                NavigationLink(value: bucket) {
                    HStack(spacing: 12) {
                        Circle()
                            .fill(bucket.color)
                            .frame(width: 9, height: 9)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(bucket.title)
                                .font(.body)
                                .foregroundStyle(.primary)
                            Text(bucket.blurb)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        Spacer()
                        Text("\(store.count(bucket))")
                            .font(.body)
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 14)
                }
                .buttonStyle(.plain)
                .disabled(store.count(bucket) == 0)
                .opacity(store.count(bucket) == 0 ? 0.45 : 1)

                if bucket != Bucket.allCases.last {
                    Divider().padding(.leading, 16)
                }
            }
        }
        .background(RoundedRectangle(cornerRadius: 16).fill(Color(.secondarySystemGroupedBackground)))
    }

    private var explainerCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("为什么不是「一键自动删」")
                .font(.subheadline.weight(.semibold))
            Text("iOS 不允许 App 在后台静默删除照片，每次删除都必须由系统弹窗确认。所以这里做的是：把要删的挑出来，你只确认一次。")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 16).fill(Color(.secondarySystemGroupedBackground)))
        .padding(.top, 2)
    }

    private var privacyNote: some View {
        Text("识别全部在本机完成，App 没有网络权限。截图里的聊天、验证码、余额不会离开这台手机。")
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
            Text("只读取截图，不会浏览其他照片。")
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
                        Text("扫描相册截图")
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

            Text("删除前会由系统弹窗确认一次，这是 iOS 的硬限制。")
                .font(.caption2)
                .foregroundStyle(.tertiary)
                .padding(.top, 8)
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
}

func formatBytes(_ bytes: Int64) -> String {
    let mb = Double(bytes) / 1_048_576
    if mb >= 1024 { return String(format: "%.2f GB", mb / 1024) }
    return String(format: "%.0f MB", mb)
}
