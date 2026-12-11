import SwiftUI
import UIKit

struct ReviewView: View {
    let bucket: Bucket

    @EnvironmentObject var store: SweeperStore
    @Environment(\.dismiss) private var dismiss

    @State private var queue: [ShotItem] = []
    @State private var index = 0
    @State private var toDelete: Set<String> = []
    @State private var drag: CGSize = .zero
    @State private var finished = false
    @State private var working = false
    @State private var deletedCount = 0
    @State private var errorText: String?

    var body: some View {
        VStack(spacing: 0) {
            if queue.isEmpty {
                emptyState
            } else if finished {
                resultState
            } else {
                cardStack
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .safeAreaInset(edge: .bottom, spacing: 0) { actionBar }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemGroupedBackground))
        .navigationTitle(bucket.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if !queue.isEmpty && !finished {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("结束复核") { finished = true }
                        .font(.subheadline)
                }
            }
        }
        .onAppear { loadQueue() }
        .alert("删除失败", isPresented: Binding(
            get: { errorText != nil },
            set: { if !$0 { errorText = nil } }
        )) {
            Button("好", role: .cancel) {}
        } message: {
            Text(errorText ?? "")
        }
    }

    // MARK: - 子视图

    private var header: some View {
        HStack {
            Text("已处理 \(index) / \(queue.count)")
                .font(.footnote)
                .foregroundStyle(.secondary)
            Spacer()
            Text("待删 \(toDelete.count)")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 20)
        .padding(.top, 6)
        .padding(.bottom, 4)
    }
    private var cardStack: some View {
        let remaining = Array(queue.dropFirst(index).prefix(3))
        return ZStack {
            ForEach(Array(remaining.enumerated().reversed()), id: \.element.id) { depth, item in
                if depth > 0 {
                    card(item)
                        .scaleEffect(1 - CGFloat(depth) * 0.04)
                        .offset(y: CGFloat(depth) * 12)
                        .opacity(0.65)
                        .zIndex(Double(10 - depth))
                }
            }
            if let top = remaining.first {
                card(top)
                    .offset(x: drag.width, y: drag.height * 0.35)
                    .rotationEffect(.degrees(Double(drag.width) / 18))
                    .zIndex(10)
                    .gesture(swipeGesture)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .frame(maxHeight: .infinity)
    }

    private func card(_ item: ShotItem) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                Image(systemName: item.bucket.symbol)
                    .font(.caption2)
                Text(item.reason)
                    .font(.caption.weight(.medium))
                Text(item.detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .foregroundStyle(item.bucket.color)
            .padding(.horizontal, 14)
            .padding(.top, 14)
            .padding(.bottom, 10)

            Group {
                if let image = item.image {
                    Image(uiImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                } else {
                    Rectangle().fill(Color(.tertiarySystemFill))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .padding(.horizontal, 14)
            .padding(.bottom, 14)
        }
        .background(
            RoundedRectangle(cornerRadius: 22)
                .fill(Color(.secondarySystemGroupedBackground))
                .shadow(color: .black.opacity(0.12), radius: 18, y: 8)
        )
    }

    private var actionBar: some View {
        VStack(spacing: 12) {
            Text("已处理 \(index) / \(queue.count) · 待删 \(toDelete.count)")
                .font(.footnote)
                .foregroundStyle(.secondary)
            HStack(spacing: 44) {
                circleButton(symbol: "xmark", tint: .red) { commit(.delete) }
                circleButton(symbol: "checkmark", tint: .green) { commit(.keep) }
            }
        }
        .padding(.bottom, 14)
        .padding(.top, 4)
    }

    private func circleButton(symbol: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 60, height: 60)
                .background(Circle().fill(Color(.secondarySystemGroupedBackground)))
                .shadow(color: .black.opacity(0.12), radius: 10, y: 4)
        }
    }

    private var resultState: some View {
        VStack(spacing: 0) {
            Spacer()
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 64))
                .foregroundStyle(.green.opacity(0.9))
            Text("复核完成")
                .font(.title2.weight(.semibold))
                .padding(.top, 20)
            Text("共看过 \(queue.count) 张，其中 \(toDelete.count) 张标记为删除")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding(.top, 8)
            Spacer()
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 10) {
                Button {
                    performDelete()
                } label: {
                    HStack {
                        if working { ProgressView().tint(.white) }
                        Text(toDelete.isEmpty ? "没有要删的" : "删除 \(toDelete.count) 张")
                    }
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .foregroundStyle(.white)
                    .background(RoundedRectangle(cornerRadius: 14).fill(toDelete.isEmpty ? Color.gray : Color.red))
                }
                .disabled(toDelete.isEmpty || working)

                Button("返回") { dismiss() }
                    .font(.subheadline)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 10)
        }
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "checkmark.seal")
                .font(.system(size: 44))
                .foregroundStyle(.tertiary)
            Text("这一类已经空了")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    // MARK: - 手势

    private var swipeGesture: some Gesture {
        DragGesture(minimumDistance: 6)
            .onChanged { value in drag = value.translation }
            .onEnded { value in
                if value.translation.width < -100 {
                    commit(.delete)
                } else if value.translation.width > 100 {
                    commit(.keep)
                } else {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                        drag = .zero
                    }
                }
            }
    }

    // MARK: - 逻辑

    private func loadQueue() {
        queue = store.items.filter { $0.bucket == bucket }
        index = 0
        toDelete = []
        finished = queue.isEmpty
        drag = .zero

        if ProcessInfo.processInfo.arguments.contains("-result"), !queue.isEmpty {
            toDelete = Set(queue.prefix(3).map(\.id))
            finished = true
        }
    }

    private func commit(_ decision: Bucket) {
        guard index < queue.count else { return }
        let item = queue[index]
        let isDelete = decision == .delete
        if isDelete { toDelete.insert(item.id) }

        withAnimation(.easeOut(duration: 0.22)) {
            drag = CGSize(width: isDelete ? -620 : 620, height: -80)
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            index += 1
            drag = .zero
            if index >= queue.count {
                withAnimation(.easeInOut(duration: 0.2)) { finished = true }
            }
        }
    }

    private func performDelete() {
        let ids = toDelete
        working = true
        Task {
            let result = await store.delete(ids: ids)
            working = false
            if let message = result.1 {
                errorText = message
                return
            }
            deletedCount = result.0
            withAnimation { finished = true }
            dismiss()
        }
    }
}
