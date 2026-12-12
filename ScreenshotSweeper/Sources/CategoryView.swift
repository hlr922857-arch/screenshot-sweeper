import SwiftUI
import UIKit

/// 某个类目下的截图网格。两种处理方式并存：
///  - 网格里多选 → 批量加入待删池（适合"这一类我全不要"）
///  - 进「逐张处理」→ 四向滑卡（适合"我得看一眼"）
struct CategoryView: View {
    let category: ShotCategory

    @EnvironmentObject var store: SweeperStore
    @State private var selected: Set<String> = []

    private var items: [ShotItem] { store.items(in: category) }

    private let columns = [GridItem(.adaptive(minimum: 104), spacing: 8)]

    var body: some View {
        Group {
            if items.isEmpty {
                emptyState
            } else {
                grid
            }
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(category.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                // 用 value 跳转，避免同一个 NavigationStack 里重复声明 SwipeView 的 destination
                NavigationLink(value: HomeView.Route.swipe(category)) {
                    Label("逐张处理", systemImage: "rectangle.stack")
                        .font(.subheadline)
                }
                .disabled(items.isEmpty)
            }
        }
        .safeAreaInset(edge: .bottom) {
            if !items.isEmpty { actionBar }
        }
        .onAppear {
            // 截图脚本用：摆出"已经选中建议删除项"的状态
            if ProcessInfo.processInfo.arguments.contains("-select") {
                selected = Set(items.filter { $0.bucket == .delete }.map(\.id))
            }
        }
    }

    // MARK: - 网格

    private var grid: some View {
        ScrollView {
            VStack(spacing: 12) {
                header
                LazyVGrid(columns: columns, spacing: 8) {
                    ForEach(items) { item in
                        cell(item)
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 12)
        }
    }

    private var header: some View {
        HStack(spacing: 10) {
            Image(systemName: category.symbol)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(category.color)
                .frame(width: 30, height: 30)
                .background(RoundedRectangle(cornerRadius: 8).fill(category.color.opacity(0.12)))
            VStack(alignment: .leading, spacing: 2) {
                Text(category.blurb)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            Text("\(items.count) 张")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.top, 6)
    }

    private func cell(_ item: ShotItem) -> some View {
        let isSelected = selected.contains(item.id)
        let isPending = store.isPending(item.id)

        return Button {
            toggle(item)
        } label: {
            ZStack(alignment: .topLeading) {
                // 图片放 overlay、不参与布局：横屏游戏截图（2772×1280）会把
                // 自适应列撑宽，整行跟着变形。Color.clear 只提供尺寸，overlay 再裁。
                Group {
                    if let image = item.image {
                        Color.clear
                            .overlay {
                                Image(uiImage: image)
                                    .resizable()
                                    .scaledToFill()
                            }
                            .clipped()
                    } else {
                        Rectangle().fill(Color(.tertiarySystemFill))
                    }
                }
                .frame(height: 148)
                .frame(maxWidth: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: 10))

                // 待删标记
                if isPending {
                    Image(systemName: "trash.fill")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(5)
                        .background(Circle().fill(Color.red))
                        .padding(6)
                }

                // 选中圈
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(isSelected ? .white : .white.opacity(0.85))
                    .background(
                        Circle()
                            .fill(isSelected ? Color.blue : Color.black.opacity(0.25))
                            .frame(width: 22, height: 22)
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    .padding(6)

                // 建议标签
                VStack {
                    Spacer()
                    HStack(spacing: 4) {
                        if item.bucket == .delete {
                            tag("建议删", color: .red)
                        } else if item.bucket == .keep {
                            tag("建议留", color: .green)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(6)
                }
            }
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(isSelected ? Color.blue : Color.clear, lineWidth: 2.5)
            )
        }
        .buttonStyle(.plain)
    }

    private func tag(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.system(size: 9, weight: .semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .background(Capsule().fill(color.opacity(0.9)))
    }

    // MARK: - 底部操作

    private var actionBar: some View {
        VStack(spacing: 10) {
            if selected.isEmpty {
                HStack(spacing: 10) {
                    Button {
                        let suggested = Set(items.filter { $0.bucket == .delete }.map(\.id))
                        selected = suggested
                    } label: {
                        Text("选中建议删除的 \(suggestionCount) 张")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.primary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                            .background(RoundedRectangle(cornerRadius: 12).fill(Color(.secondarySystemGroupedBackground)))
                    }
                    .disabled(suggestionCount == 0)
                    .opacity(suggestionCount == 0 ? 0.45 : 1)

                    Button {
                        selected = Set(items.map(\.id))
                    } label: {
                        Text("全选")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.primary)
                            .frame(width: 76, height: 44)
                            .background(RoundedRectangle(cornerRadius: 12).fill(Color(.secondarySystemGroupedBackground)))
                    }
                }
            } else {
                HStack(spacing: 10) {
                    Button {
                        store.removeFromPending(selected)
                        selected = []
                    } label: {
                        Text("取消标记")
                            .font(.subheadline.weight(.medium))
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                            .background(RoundedRectangle(cornerRadius: 12).fill(Color(.secondarySystemGroupedBackground)))
                    }

                    Button {
                        store.addToPending(selected)
                        selected = []
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "trash")
                            Text("加入待删 \(selected.count) 张")
                        }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .background(RoundedRectangle(cornerRadius: 12).fill(Color.red))
                    }
                }
            }

            if !store.pendingDeletion.isEmpty {
                NavigationLink(value: HomeView.Route.pending) {
                    Text("待删池已有 \(store.pendingDeletion.count) 张 · 去确认")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.red)
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.top, 8)
        .padding(.bottom, 90)   // 给悬浮玻璃 Tab 栏留位
        .background(.ultraThinMaterial)
    }

    private var suggestionCount: Int {
        items.filter { $0.bucket == .delete }.count
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: category.symbol)
                .font(.system(size: 42))
                .foregroundStyle(.tertiary)
            Text("这个类目已经空了")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func toggle(_ item: ShotItem) {
        if selected.contains(item.id) {
            selected.remove(item.id)
        } else {
            selected.insert(item.id)
        }
    }
}
