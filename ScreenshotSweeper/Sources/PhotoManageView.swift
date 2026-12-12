import SwiftUI
import Photos
import UIKit

/// 照片管理：浏览相册里的全部照片，不区分截图。
/// 下滑翻到下一张；左/右滑「标记删除」——不打断浏览，全程零弹窗。
/// 标记攒在待删队列里，点「删除 N 张」一次性提交，
/// 只弹一次 iOS 系统确认框（系统硬限制：每次 deleteAssets 调用必弹一次）。
struct PhotoManageView: View {
    @EnvironmentObject var store: SweeperStore

    @State private var deck: [PHAsset] = []
    @State private var marked: [PHAsset] = []          // 待删队列
    @State private var history: [(PHAsset, Op)] = []   // 操作历史，供上滑撤销
    @State private var loaded = false
    @State private var currentImage: UIImage?
    @State private var viewedCount = 0
    @State private var deletedCount = 0
    @State private var busy = false
    @State private var drag: CGSize = .zero
    @State private var finished = false
    @State private var loadFailed = false

    /// 单步操作类型：浏览过 / 已标记删除
    private enum Op { case viewed, marked }

    /// 触发判定的位移阈值
    private let threshold: CGFloat = 90
    /// 开始显示方向反馈的起判距离
    private let feedbackStart: CGFloat = 18

    var body: some View {
        Group {
            if !loaded {
                loadingState
            } else if deck.isEmpty && !finished {
                emptyState
            } else if finished {
                endState
            } else {
                cardArea
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemGroupedBackground))
        .navigationTitle("照片管理")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    // MARK: - 卡片区

    private var cardArea: some View {
        VStack(spacing: 0) {
            progressHeader
            card
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    VStack(spacing: 10) {
                        if !marked.isEmpty { flushBar }
                        legend
                    }
                    .padding(.bottom, 82)   // 给悬浮玻璃 Tab 栏留位
                }
        }
    }

    /// 待删队列非空时出现：一键提交，N 张只弹一次系统确认框
    private var flushBar: some View {
        Button {
            Task { await flush() }
        } label: {
            HStack(spacing: 8) {
                if busy {
                    ProgressView().tint(.white)
                    Text("删除中…")
                } else {
                    Image(systemName: "trash.fill")
                    Text("删除 \(marked.count) 张")
                }
            }
            .font(.headline)
            .frame(maxWidth: .infinity)
            .frame(height: 48)
            .foregroundStyle(.white)
            .background(RoundedRectangle(cornerRadius: 14).fill(Color.red))
        }
        .disabled(busy)
        .padding(.horizontal, 20)
    }

    private var progressHeader: some View {
        HStack {
            Text("剩 \(deck.count) 张")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .monospacedDigit()
            Spacer()
            if !marked.isEmpty || !history.isEmpty {
                // 撤销：误标/误翻的那张回到最前面
                Button {
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.8)) { undoLast() }
                } label: {
                    Label(marked.isEmpty ? "撤销" : "已标 \(marked.count) 张 · 撤销",
                          systemImage: "arrow.uturn.backward")
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(marked.isEmpty ? .blue : .red)
                }
                .buttonStyle(.plain)
                .disabled(history.isEmpty)
            } else if deletedCount > 0 {
                Label("\(deletedCount)", systemImage: "trash.fill")
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(.red)
                    .labelStyle(.titleAndIcon)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 4)
    }

    private var card: some View {
        GeometryReader { geo in
            ZStack {
                RoundedRectangle(cornerRadius: 20)
                    .fill(Color(.secondarySystemGroupedBackground))
                    .shadow(color: .black.opacity(0.12), radius: 18, y: 8)

                if let image = currentImage {
                    // fit：整张看清，不裁掉关键内容
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: 20))
                        .padding(10)
                } else {
                    ProgressView()
                }

                overlay

                // 右上角标记删除：不打断浏览，同样进待删队列
                VStack {
                    HStack {
                        Spacer()
                        deleteButton
                    }
                    Spacer()
                }
            }
            // 宽度扣掉左右各 16pt 内边距，再由 padding 补回，
            // 保证卡片在 GeometryReader 里正好占满且左右对称
            .frame(width: geo.size.width - 32, height: geo.size.height)
            .padding(.horizontal, 16)
            .offset(drag)
            .rotationEffect(.degrees(rotation))
            .gesture(gesture)
        }
        .padding(.vertical, 8)
        .task(id: currentAsset?.localIdentifier) { await loadCurrentImage() }
    }

    private var deleteButton: some View {
        Button {
            withAnimation(.easeOut(duration: 0.18)) { markCurrent() }
        } label: {
            Image(systemName: "trash.fill")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.red)
                .frame(width: 34, height: 34)
                .background(Circle().fill(.regularMaterial))
                .overlay(Circle().strokeBorder(.white.opacity(0.4), lineWidth: 0.6))
                .shadow(color: .black.opacity(0.15), radius: 4, y: 2)
        }
        .disabled(busy || currentAsset == nil)
        .accessibilityLabel("标记删除这张照片")
    }

    /// 拖动中的中央提示
    private var overlay: some View {
        VStack(spacing: 8) {
            switch pendingDirection {
            case .delete:
                Image(systemName: "trash.fill")
                    .font(.system(size: 34, weight: .bold))
                Text("松手标记删除")
                    .font(.headline)
            case .next:
                Image(systemName: "arrow.down")
                    .font(.system(size: 34, weight: .bold))
                Text("下一张")
                    .font(.headline)
            case .back:
                Image(systemName: "arrow.uturn.backward")
                    .font(.system(size: 34, weight: .bold))
                Text("松手撤销上一步")
                    .font(.headline)
            case nil:
                EmptyView()
            }
        }
        .foregroundStyle(overlayColor)
        .padding(.horizontal, 24)
        .padding(.vertical, 18)
        .background(
            RoundedRectangle(cornerRadius: 18)
                .fill(.ultraThinMaterial)
                .overlay(RoundedRectangle(cornerRadius: 18).fill(overlayColor.opacity(0.12)))
        )
        .opacity(pendingDirection == nil ? 0 : 1)
        .allowsHitTesting(false)
    }

    private var overlayColor: Color {
        switch pendingDirection {
        case .delete: return .red
        case .next:   return .blue
        case .back:   return .orange
        case nil:     return .blue
        }
    }

    /// 底部方向图例（极简）
    private var legend: some View {
        HStack(spacing: 8) {
            legendItem("arrow.down", "下一张", .blue)
            legendItem("arrow.left", "删除", .red)
            legendItem("arrow.right", "删除", .red)
            legendItem("arrow.up", "撤销", .orange)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial)
    }

    private func legendItem(_ symbol: String, _ title: String, _ color: Color) -> some View {
        HStack(spacing: 5) {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .bold))
            Text(title)
                .font(.system(size: 11, weight: .medium))
        }
        .foregroundStyle(color)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(Capsule().fill(color.opacity(0.1)))
    }

    // MARK: - 状态页

    private var loadingState: some View {
        VStack(spacing: 12) {
            ProgressView()
            Text(loadFailed ? "读取照片失败" : "正在读取照片…")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "photo.on.rectangle.angled")
                .font(.system(size: 44))
                .foregroundStyle(.tertiary)
            Text("相册里没有照片")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    private var endState: some View {
        VStack(spacing: 0) {
            Spacer()
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 60))
                .foregroundStyle(.green.opacity(0.9))
            Text("照片看完了")
                .font(.title2.weight(.semibold))
                .padding(.top, 18)

            HStack(spacing: 24) {
                statPill("浏览", viewedCount, .blue)
                statPill("已删", deletedCount, .red)
                statPill("待删", marked.count, .orange)
            }
            .padding(.top, 20)

            if !marked.isEmpty {
                Text("还有 \(marked.count) 张已标记，确认后一次删掉（只弹一次确认框）。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(.top, 12)

                Button {
                    Task { await flush() }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "trash.fill")
                        Text("删除 \(marked.count) 张")
                    }
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
                    .foregroundStyle(.white)
                    .background(RoundedRectangle(cornerRadius: 14).fill(Color.red))
                }
                .disabled(busy)
                .padding(.horizontal, 40)
                .padding(.top, 12)
            } else if deletedCount > 0 {
                Text("删除的照片可在相册「最近删除」里恢复，保留 30 天。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(.top, 16)
            }
            Spacer()
        }
        .safeAreaInset(edge: .bottom) {
            Button("再看一遍") { reset() }
                .font(.headline)
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .background(RoundedRectangle(cornerRadius: 14).fill(Color(.secondarySystemGroupedBackground)))
                .padding(.horizontal, 20)
                .padding(.bottom, 90)
        }
    }

    private func statPill(_ title: String, _ value: Int, _ color: Color) -> some View {
        VStack(spacing: 4) {
            Text("\(value)")
                .font(.title3.weight(.semibold))
                .foregroundStyle(color)
                .monospacedDigit()
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(minWidth: 60)
    }

    // MARK: - 手势与执行

    private enum Pending { case delete, next, back }

    private var gesture: some Gesture {
        DragGesture(minimumDistance: 6)
            .onChanged { drag = $0.translation }
            .onEnded { value in
                let t = value.translation
                let distance = max(abs(t.width), abs(t.height))
                let direction = dominant(of: t)
                guard distance >= threshold, direction != nil, !busy else {
                    snapBack()
                    return
                }
                switch direction {
                case .delete:
                    withAnimation(.easeOut(duration: 0.18)) { markCurrent() }
                case .next:
                    advance()
                case .back:
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.8)) { undoLast() }
                case nil:
                    break
                }
                drag = .zero
            }
    }

    private func snapBack() {
        withAnimation(.spring(response: 0.32, dampingFraction: 0.72)) {
            drag = .zero
        }
    }

    private func dominant(of t: CGSize) -> Pending? {
        guard max(abs(t.width), abs(t.height)) >= feedbackStart else { return nil }
        if abs(t.width) > abs(t.height) { return .delete }   // 左右都是删除
        if t.height > 0 { return .next }                     // 下滑翻页
        return history.isEmpty ? nil : .back                 // 上滑撤销上一步
    }

    private var pendingDirection: Pending? { dominant(of: drag) }

    private var rotation: Double {
        max(-18, min(18, Double(drag.width) / 24))
    }

    // MARK: - 数据

    /// 「再看一遍」：重新拉取相册从头浏览
    private func reset() {
        finished = false
        viewedCount = 0
        deletedCount = 0
        history.removeAll()   // deck 会整体重载，旧历史会插出重复卡片
        Task { await load() }
    }

    private var currentAsset: PHAsset? {
        deck.first
    }

    private func load() async {
        guard PhotoLibrary.isReadable(store.auth) else {
            loadFailed = true
            loaded = true
            return
        }
        let assets = await Task.detached { PhotoLibrary.fetchAllPhotos() }.value
        deck = assets
        loaded = true
        finished = assets.isEmpty
        // 调试/截图用：-marks 预标记 3 张，直接看到待删队列与按钮
        if ProcessInfo.processInfo.arguments.contains("-marks") {
            for _ in 0..<3 where !deck.isEmpty {
                marked.append(deck.removeFirst())
            }
            finished = deck.isEmpty
        }
    }

    private func loadCurrentImage() async {
        guard let asset = currentAsset else { currentImage = nil; return }
        currentImage = await PhotoLibrary.thumbnail(for: asset, maxPixel: 1400)
    }

    /// 下滑：翻到下一张
    private func advance() {
        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
        guard let asset = currentAsset else { return }
        viewedCount += 1
        history.append((asset, .viewed))
        withAnimation(.easeOut(duration: 0.18)) {
            if !deck.isEmpty { deck.removeFirst() }
        }
        checkFinished()
    }

    /// 左/右滑或点删除按钮：进待删队列，全程无弹窗
    private func markCurrent() {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        guard let asset = currentAsset else { return }
        viewedCount += 1
        marked.append(asset)
        history.append((asset, .marked))
        if !deck.isEmpty { deck.removeFirst() }
        checkFinished()
        drag = .zero
    }

    /// 上滑：撤销上一步——刚才翻过去或误标的那张回到最前面
    private func undoLast() {
        guard let (asset, op) = history.popLast() else { return }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        viewedCount = max(0, viewedCount - 1)
        if op == .marked,
           let idx = marked.lastIndex(where: { $0.localIdentifier == asset.localIdentifier }) {
            marked.remove(at: idx)
        }
        withAnimation(.easeOut(duration: 0.2)) {
            deck.insert(asset, at: 0)
        }
        finished = false
        drag = .zero
    }

    /// 一次性提交待删队列：N 张只弹一次系统确认框
    private func flush() async {
        guard !marked.isEmpty, !busy else { return }
        busy = true
        defer { busy = false }

        do {
            try await PhotoLibrary.delete(marked)
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            deletedCount += marked.count
            marked.removeAll()
            history.removeAll()   // 已删的照片不能再"撤销"回来
        } catch {
            // 用户在系统确认框点了「取消」：标记保留，可以再按一次
            UIImpactFeedbackGenerator(style: .rigid).impactOccurred()
        }
    }

    private func checkFinished() {
        if deck.isEmpty {
            withAnimation(.easeInOut(duration: 0.2)) { finished = true }
        }
    }
}
