import Foundation
import SwiftUI

/// 四个滑动方向 → 动作的映射，存在 UserDefaults 里。
///
/// 默认：向下 = 保留，向右 = 删除，向上 = 跳过，向左未绑定。
/// 每个方向都可以在设置里改成任意动作，同一动作只能绑一个方向——
/// 绑到新方向时，原方向自动解绑，并告诉调用方"我把那个方向清掉了"。
@MainActor
final class SwipeConfig: ObservableObject {

    /// v2：默认映射从「左删除」改成「右删除」，换 key 让老用户自动拿到新默认
    static let storageKey = "swipe.mapping.v2"

    /// 默认映射。向左留空，是因为三个动作刚好占满三个方向，
    /// 第四个方向默认不做事，拖过去会弹回，避免误触。
    static let defaultMapping: [SwipeDirection: SwipeAction] = [
        .down: .keep,
        .right: .delete,
        .up: .skip
    ]

    @Published private(set) var mapping: [SwipeDirection: SwipeAction]

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.mapping = Self.load(from: defaults)
    }

    // MARK: - 查询

    func action(for direction: SwipeDirection) -> SwipeAction? {
        mapping[direction]
    }

    func direction(for action: SwipeAction) -> SwipeDirection? {
        SwipeDirection.allCases.first { mapping[$0] == action }
    }

    func isBound(_ direction: SwipeDirection) -> Bool {
        mapping[direction] != nil
    }

    /// 卡片上、按钮上显示的短标签，未绑定时是"未设置"
    func label(for direction: SwipeDirection) -> String {
        mapping[direction]?.title ?? "未设置"
    }

    // MARK: - 写入

    /// 设置某方向的映射。传 nil 表示解绑。
    /// 返回值：因为冲突而被解绑的另一个方向（没有冲突则 nil），供 UI 提示。
    @discardableResult
    func set(_ action: SwipeAction?, for direction: SwipeDirection) -> SwipeDirection? {
        var displaced: SwipeDirection?

        if let action {
            // 同一动作不能绑两个方向，先把旧的那个解掉
            if let previous = mapping.first(where: { $0.key != direction && $0.value == action })?.key {
                mapping.removeValue(forKey: previous)
                displaced = previous
            }
            mapping[direction] = action
        } else {
            mapping.removeValue(forKey: direction)
        }

        save()
        return displaced
    }

    func reset() {
        mapping = Self.defaultMapping
        save()
    }

    // MARK: - 持久化

    private func save() {
        var raw: [String: String] = [:]
        for (dir, action) in mapping {
            raw[dir.rawValue] = action.rawValue
        }
        defaults.set(raw, forKey: Self.storageKey)
    }

    private static func load(from defaults: UserDefaults) -> [SwipeDirection: SwipeAction] {
        guard let raw = defaults.dictionary(forKey: storageKey) as? [String: String] else {
            return defaultMapping
        }
        var out: [SwipeDirection: SwipeAction] = [:]
        for (key, value) in raw {
            guard let dir = SwipeDirection(rawValue: key),
                  let action = SwipeAction(rawValue: value) else { continue }
            out[dir] = action
        }
        // 全都删干净的情况（用户把所有方向都解绑）也要能还原成空字典，不能偷偷套默认值
        return out
    }
}
