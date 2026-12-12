import SwiftUI
import UIKit

/// 待删池：所有标记要删的截图汇总在这里，删除前最后看一遍。
/// 提交时调用一次 `PHAssetChangeRequest.deleteAssets`，系统只弹一次确认框。
struct DeletePoolView: View {
    @EnvironmentObject var store: SweeperStore
    @Environment(\.dismiss) private var dismiss

    @State private var working = false
    @State private var errorText: String?
    @State private var doneCount = 0
    @State private var showDone = false

    private let columns = [GridItem(.adaptive(minimum: 104), spacing: 8)]

    var body: some View {
        Group {
            if store.pendingItems.isEmpty {
                emptyState
            } else {
                content
            }
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("待删池")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if !store.pendingItems.isEmpty {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("清空") { store.clearPending() }
                        .font(.subheadline)
                }
            }
        }
        .alert("删除失败", isPresented: Binding(
            get: { errorText != nil },
            set: { if !$0 { errorText = nil } }
        )) {
            Button("好", role: .cancel) {}
        } message: {
            Text(errorText ?? "")
        }
        .alert("已删除 \(doneCount) 张", isPresented: $showDone) {
            Button("好") { dismiss() }
        } message: {
            Text(store.isDemo ? "演示数据：本次没有真的动相册。真机上这里会调用系统删除。" : "可在相册「最近删除」里恢复，保留 30 天。")
        }
    }

    private var content: some View {
        ScrollView {
            VStack(spacing: 12) {
                summary
                LazyVGrid(columns: columns, spacing: 8) {
                    ForEach(store.pendingItems) { item in
                        cell(item)
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 12)
        }
        .safeAreaInset(edge: .bottom) { bottomBar }
    }

    private var summary: some View {
        HStack(spacing: 10) {
            Image(systemName: "trash.circle.fill")
                .font(.system(size: 26))
                .foregroundStyle(.red)
            VStack(alignment: .leading, spacing: 3) {
                Text("\(store.pendingItems.count) 张 · 约 \(formatBytes(store.pendingBytes))")
                    .font(.subheadline.weight(.semibold))
                Text("点缩略图可以把它从待删池里移出来")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(.top, 6)
    }

    private func cell(_ item: ShotItem) -> some View {
        Button {
            store.removeFromPending([item.id])
            UIImpactFeedbackGenerator(style: .soft).impactOccurred()
        } label: {
            ZStack(alignment: .topTrailing) {
                Group {
                    if let image = item.image {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                    } else {
                        Rectangle().fill(Color(.tertiarySystemFill))
                    }
                }
                .frame(height: 148)
                .frame(maxWidth: .infinity)
                .clipped()
                .clipShape(RoundedRectangle(cornerRadius: 10))

                Image(systemName: "minus.circle.fill")
                    .font(.system(size: 19))
                    .foregroundStyle(.white, .red)
                    .padding(6)
            }
        }
        .buttonStyle(.plain)
    }

    private var bottomBar: some View {
        VStack(spacing: 8) {
            Button {
                performDelete()
            } label: {
                HStack(spacing: 8) {
                    if working { ProgressView().tint(.white) }
                    Text(working ? "正在删除…" : "确认删除 \(store.pendingItems.count) 张")
                }
                .font(.headline)
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .foregroundStyle(.white)
                .background(RoundedRectangle(cornerRadius: 14).fill(working ? Color.red.opacity(0.6) : Color.red))
            }
            .disabled(working)

            Text("删除后可在相册「最近删除」恢复，保留 30 天。")
                .font(.caption2)
                .foregroundStyle(.tertiary)
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 90)   // 给悬浮玻璃 Tab 栏留位
        .background(.ultraThinMaterial)
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "trash.slash")
                .font(.system(size: 44))
                .foregroundStyle(.tertiary)
            Text("待删池是空的")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Text("在类目里多选，或者滑卡时向左滑，都会加进来")
                .font(.caption)
                .foregroundStyle(.tertiary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func performDelete() {
        working = true
        Task {
            let result = await store.commitPending()
            working = false
            if let message = result.error {
                errorText = message
                return
            }
            doneCount = result.count
            showDone = true
        }
    }
}
