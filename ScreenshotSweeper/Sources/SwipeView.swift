import SwiftUI
import UIKit

/// 逐张处理：四个方向各绑一个动作，默认向下保留、向右删除、向上跳过。
/// 拖动时实时给出三重反馈——卡片跟手位移、中央动作标签、底部方向提示高亮；
/// 松手过阈值才生效，没过阈值弹回。
struct SwipeView: View {
    let category: ShotCategory

    @EnvironmentObject var store: SweeperStore
    @EnvironmentObject var swipe: SwipeConfig
    @Environment(\.dismiss) private var dismiss

    @State private var deck: [ShotItem] = []
    @State private var total = 0
    @State private var counts: [SwipeAction: Int] = [:]
    @State private var drag: CGSize = .zero
    @State private var finished = false
    @State private var busy = false

    /// 触发判定的位移阈值
    private let threshold: CGFloat = 100
    /// 开始显示方向反馈的起判距离
    private let feedbackStart: CGFloat = 18

    var body: some View {
        VStack(spacing: 0) {
            if total == 0 {
                emptyState
            } else if finished {
                resultState
            } else {
                progressHeader
                cardStack
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .safeAreaInset(edge: .bottom, spacing: 0) { actionBar }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemGroupedBackground))
        .navigationTitle(category.title)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { load() }
    }

    // MARK: - 顶层

    private var progressHeader: some View {
        VStack(spacing: 6) {
            HStack {
                Text("已处理 \(processed) / \(total)")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                Spacer()
                if counts[.delete, default: 0] > 0 {
                    Label("\(counts[.delete, default: 0])", systemImage: "trash.fill")
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(.red)
                        .labelStyle(.titleAndIcon)
                }
            }
            ProgressView(value: total == 0 ? 0 : Double(processed) / Double(total))
                .tint(.blue)
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 4)
    }

    private var cardStack: some View {
        // 用 GeometryReader 拿到底部操作栏之外的确切可用高度，
        // 否则长截图会把卡片撑出屏幕，压到导航栏和按钮上。
        GeometryReader { geo in
            let top3 = Array(deck.prefix(3))
            // 卡片高度贴着图片比例走：横屏游戏截图不再上下各留一大块空白，
            // 长截图也不会撑出屏幕（两者都由 maxHeight 兜住）。
            let cardH = cardHeight(for: top3.first, width: geo.size.width, maxHeight: geo.size.height)
            ZStack {
                ForEach(Array(top3.enumerated().reversed()), id: \.element.id) { depth, item in
                    if depth > 0 {
                        card(item)
                            .frame(height: cardH - CGFloat(depth) * 8)
                            .scaleEffect(1 - CGFloat(depth) * 0.045)
                            .offset(y: CGFloat(depth) * 10)
                            .opacity(0.55)
                            .zIndex(Double(10 - depth))
                            .allowsHitTesting(false)
                    }
                }

                if let top = top3.first {
                    card(top)
                        .frame(height: cardH)
                        .offset(drag)
                        .rotationEffect(.degrees(cardRotation))
                        .zIndex(20)
                        .gesture(swipeGesture)
                        .overlay { actionOverlay }
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 8)
    }

    /// 卡片 = 图片区 + 上下两条信息带（实测约 96pt）。图片区按原图宽高比算，
    /// 超出可用高度就退回满高（长截图用 fit 显示，仍能看全）。
    private func cardHeight(for item: ShotItem?, width: CGFloat, maxHeight: CGFloat) -> CGFloat {
        guard let item else { return maxHeight }
        let chrome: CGFloat = 96
        let innerWidth = max(width - 28, 1)
        let ratio = item.pixelSize.height > 0
            ? item.pixelSize.width / item.pixelSize.height
            : 0.46
        let imageHeight = innerWidth / max(min(ratio, 5), 0.15)
        return min(maxHeight, max(imageHeight + chrome, maxHeight * 0.45))
    }

    private func card(_ item: ShotItem) -> some View {
        VStack(spacing: 0) {
            // 顶部：类目 + 系统建议
            HStack(spacing: 6) {
                Image(systemName: item.category.symbol)
                    .font(.caption2)
                Text(item.category.title)
                    .font(.caption.weight(.medium))
                Spacer(minLength: 6)
                Label(item.bucket.title, systemImage: item.bucket.symbol)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(item.bucket.color)
            }
            .foregroundStyle(.secondary)
            .padding(.horizontal, 14)
            .padding(.top, 13)
            .padding(.bottom, 9)

            Color(.tertiarySystemFill)
                .overlay {
                    if let image = item.image {
                        // 用 fit 而不是 fill：逐张处理时用户要看清整张图，
                        // 截图被裁掉顶部往往正好丢掉最关键的标题/金额。
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                    }
                }
                .clipped()
                .clipShape(RoundedRectangle(cornerRadius: 14))
                .padding(.horizontal, 14)

            // 底部：判定理由
            HStack(spacing: 6) {
                Image(systemName: "info.circle")
                    .font(.caption2)
                Text(item.reason)
                    .font(.caption.weight(.medium))
                Text(item.detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .foregroundStyle(.secondary)
            .padding(.horizontal, 14)
            .padding(.top, 9)
            .padding(.bottom, 13)
        }
        .background(
            RoundedRectangle(cornerRadius: 22)
                .fill(Color(.secondarySystemGroupedBackground))
                .shadow(color: .black.opacity(0.12), radius: 18, y: 8)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 22)
                .strokeBorder((pendingAction?.color ?? .clear).opacity(strokeOpacity), lineWidth: 3)
        )
    }

    /// 拖动中的中央动作标签：这是最直接的反馈
    private var actionOverlay: some View {
        VStack(spacing: 8) {
            if let action = pendingAction {
                Image(systemName: action.symbol)
                    .font(.system(size: 34, weight: .bold))
                Text(action == .delete ? "松手删除" : action == .keep ? "松手保留" : "松手跳过")
                    .font(.headline)
            } else if activeDirection != nil {
                Image(systemName: "questionmark")
                    .font(.system(size: 30, weight: .bold))
                Text("这个方向未设置动作")
                    .font(.footnote.weight(.medium))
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
        .opacity(overlayOpacity)
        .allowsHitTesting(false)
    }

    private var actionBar: some View {
        VStack(spacing: 10) {
            // 方向图例：当前方向会高亮
            HStack(spacing: 14) {
                ForEach(SwipeDirection.allCases) { dir in
                    directionHint(dir)
                }
            }
            .padding(.bottom, 2)

            HStack(spacing: 14) {
                actionButton(.skip)
                actionButton(.delete)
                actionButton(.keep)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 94)   // 给悬浮玻璃 Tab 栏留位
        .background(.ultraThinMaterial)
    }

    private func directionHint(_ dir: SwipeDirection) -> some View {
        let action = swipe.action(for: dir)
        let isActive = activeDirection == dir
        return VStack(spacing: 3) {
            Image(systemName: dir.symbol)
                .font(.system(size: 11, weight: .bold))
            Text(action?.title ?? "未设置")
                .font(.system(size: 10, weight: .medium))
        }
        .foregroundStyle(isActive ? (action?.color ?? .secondary) : Color.secondary.opacity(0.7))
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(
            Capsule().fill(isActive ? (action?.color ?? .gray).opacity(0.15) : Color.clear)
        )
        .scaleEffect(isActive ? 1.08 : 1)
        .animation(.easeOut(duration: 0.15), value: isActive)
    }

    private func actionButton(_ action: SwipeAction) -> some View {
        let dir = swipe.direction(for: action)
        return Button {
            execute(action)
        } label: {
            VStack(spacing: 3) {
                Image(systemName: action.symbol)
                    .font(.system(size: 20, weight: .semibold))
                Text(action.title)
                    .font(.caption2.weight(.medium))
                if let dir {
                    Image(systemName: dir.symbol)
                        .font(.system(size: 8, weight: .bold))
                        .opacity(0.6)
                } else {
                    Color.clear.frame(height: 8)
                }
            }
            .foregroundStyle(action.color)
            .frame(width: 84, height: 66)
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color(.secondarySystemGroupedBackground))
                    .shadow(color: .black.opacity(0.08), radius: 8, y: 3)
            )
        }
        .buttonStyle(.plain)
        .disabled(busy)
    }

    // MARK: - 结果

    private var resultState: some View {
        VStack(spacing: 0) {
            Spacer()
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 60))
                .foregroundStyle(.green.opacity(0.9))
            Text("这一类看完了")
                .font(.title2.weight(.semibold))
                .padding(.top, 18)

            HStack(spacing: 24) {
                statPill("删除", counts[.delete, default: 0], .red)
                statPill("保留", counts[.keep, default: 0], .green)
                statPill("跳过", counts[.skip, default: 0], .gray)
            }
            .padding(.top, 20)

            Text("标记删除的已经放进待删池，最后统一确认一次。")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
                .padding(.top, 16)
            Spacer()
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 10) {
                if store.pendingDeletion.isEmpty {
                    Button("返回类目") { dismiss() }
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(RoundedRectangle(cornerRadius: 14).fill(Color(.secondarySystemGroupedBackground)))
                } else {
                    NavigationLink(value: HomeView.Route.pending) {
                        HStack(spacing: 8) {
                            Image(systemName: "trash")
                            Text("去待删池确认 \(store.pendingDeletion.count) 张")
                        }
                        .font(.headline)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(RoundedRectangle(cornerRadius: 14).fill(Color.red))
                    }
                    Button("返回类目") { dismiss() }
                        .font(.subheadline)
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 94)   // 给悬浮玻璃 Tab 栏留位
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

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "rectangle.stack.badge.checkmark")
                .font(.system(size: 44))
                .foregroundStyle(.tertiary)
            Text("这个类目没有截图了")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    // MARK: - 手势与提交

    private var swipeGesture: some Gesture {
        DragGesture(minimumDistance: 6)
            .onChanged { value in
                drag = value.translation
            }
            .onEnded { value in
                guard let dir = dominantDirection(of: value.translation),
                      let action = swipe.action(for: dir),
                      max(abs(value.translation.width), abs(value.translation.height)) >= threshold else {
                    snapBack()
                    return
                }
                execute(action, direction: dir)
            }
    }

    private func snapBack() {
        withAnimation(.spring(response: 0.32, dampingFraction: 0.72)) {
            drag = .zero
        }
    }

    /// 执行一次处置：先播飞出动画，再改数据
    private func execute(_ action: SwipeAction, direction: SwipeDirection? = nil) {
        guard !busy, let item = deck.first else { return }
        busy = true

        let dir = direction ?? swipe.direction(for: action) ?? fallbackDirection(for: action)

        withAnimation(.easeOut(duration: 0.22)) {
            drag = dir.exitOffset
        }
        haptic(action)

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            store.record(action, for: item)
            counts[action, default: 0] += 1

            if action == .skip && deck.count > 1 {
                // 跳过 = 放回队尾，稍后再看
                let first = deck.removeFirst()
                deck.append(first)
            } else {
                deck.removeFirst()
            }

            drag = .zero
            busy = false

            if deck.isEmpty {
                withAnimation(.easeInOut(duration: 0.2)) { finished = true }
            }
        }
    }

    private func fallbackDirection(for action: SwipeAction) -> SwipeDirection {
        switch action {
        case .delete: return .right
        case .keep:   return .down
        case .skip:   return .up
        }
    }

    private func haptic(_ action: SwipeAction) {
        switch action {
        case .delete:
            UIImpactFeedbackGenerator(style: .rigid).impactOccurred()
        case .keep:
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        case .skip:
            UIImpactFeedbackGenerator(style: .soft).impactOccurred()
        }
    }

    // MARK: - 拖动状态推导

    private func dominantDirection(of translation: CGSize) -> SwipeDirection? {
        let x = translation.width
        let y = translation.height
        guard max(abs(x), abs(y)) >= feedbackStart else { return nil }
        if abs(x) > abs(y) {
            return x < 0 ? .left : .right
        }
        return y < 0 ? .up : .down
    }

    private var activeDirection: SwipeDirection? {
        dominantDirection(of: drag)
    }

    /// 当前方向对应的动作；未绑定则为 nil
    private var pendingAction: SwipeAction? {
        guard let dir = activeDirection else { return nil }
        return swipe.action(for: dir)
    }

    private var pendingProgress: CGFloat {
        let distance = max(abs(drag.width), abs(drag.height))
        return min(1, distance / threshold)
    }

    private var overlayOpacity: Double {
        guard activeDirection != nil else { return 0 }
        return Double(0.35 + pendingProgress * 0.65)
    }

    private var overlayColor: Color {
        pendingAction?.color ?? .secondary
    }

    private var strokeOpacity: Double {
        pendingAction == nil ? 0 : Double(pendingProgress) * 0.9
    }

    private var cardRotation: Double {
        let raw = Double(drag.width) / 22
        return max(-24, min(24, raw))
    }

    private var processed: Int {
        counts[.keep, default: 0] + counts[.delete, default: 0]
    }

    // MARK: - 装载

    private func load() {
        let list = store.items(in: category)
        deck = list
        total = list.count
        counts = [:]
        finished = list.isEmpty
        drag = .zero

        // 截图脚本用：直接跳到结果页
        if ProcessInfo.processInfo.arguments.contains("-result"), !list.isEmpty {
            counts = [.delete: min(2, list.count), .keep: max(0, list.count - 2)]
            store.addToPending(Set(list.prefix(2).map(\.id)))
            finished = true
        }

        // 截图脚本用：摆出"正拖到一半"的画面，验证方向反馈的排版
        if ProcessInfo.processInfo.arguments.contains("-drag") {
            drag = CGSize(width: 110, height: 6)
        }
    }
}
