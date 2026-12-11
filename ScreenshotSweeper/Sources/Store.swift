import Foundation
import Photos
import UIKit
import SwiftUI

/// 全局状态。除了扫描结果，现在还管两件事：
/// 每个类目下有哪些截图、以及"待删池"（用户标记要删、还没提交的）。
@MainActor
final class SweeperStore: ObservableObject {

    enum Phase: Equatable {
        case idle
        case scanning(Double)
        case ready
        case failed(String)
    }

    @Published var phase: Phase = .idle
    @Published var items: [ShotItem] = []
    @Published var auth: PHAuthorizationStatus
    @Published var lastScan: Date?
    @Published var isDemo = false

    /// 待删池：用户已经标记要删的 id
    @Published var pendingDeletion: Set<String> = []

    /// 滑动/点击做出的决定，用于结果页统计
    @Published var decisions: [String: SwipeAction] = [:]

    init() {
        auth = PhotoLibrary.currentStatus()
    }

    var isScanning: Bool {
        if case .scanning = phase { return true }
        return false
    }

    var totalBytes: Int64 {
        items.reduce(Int64(0)) { $0 + $1.estimatedBytes }
    }

    // MARK: - 查询

    func count(_ bucket: Bucket) -> Int {
        items.filter { $0.bucket == bucket }.count
    }

    func bytes(_ bucket: Bucket) -> Int64 {
        items.filter { $0.bucket == bucket }.reduce(Int64(0)) { $0 + $1.estimatedBytes }
    }

    func count(_ category: ShotCategory) -> Int {
        items.filter { $0.category == category }.count
    }

    func items(in category: ShotCategory) -> [ShotItem] {
        items.filter { $0.category == category }
    }

    /// 有内容的类目，按张数从多到少排
    func populatedCategories() -> [(category: ShotCategory, items: [ShotItem])] {
        ShotCategory.allCases
            .compactMap { category in
                let list = items(in: category)
                return list.isEmpty ? nil : (category, list)
            }
            .sorted { $0.items.count > $1.items.count }
    }

    var pendingItems: [ShotItem] {
        items.filter { pendingDeletion.contains($0.id) }
    }

    var pendingBytes: Int64 {
        pendingItems.reduce(Int64(0)) { $0 + $1.estimatedBytes }
    }

    func isPending(_ id: String) -> Bool {
        pendingDeletion.contains(id)
    }

    func pendingCount(in category: ShotCategory) -> Int {
        items.filter { $0.category == category && pendingDeletion.contains($0.id) }.count
    }

    // MARK: - 扫描

    func scan() async {
        auth = PhotoLibrary.currentStatus()
        if auth == .notDetermined {
            auth = await PhotoLibrary.requestAccess()
        }
        guard auth == .authorized || auth == .limited else {
            phase = .failed("没有相册访问权限，无法扫描截图。")
            if items.isEmpty {
                loadDemo()
            }
            return
        }

        let defaults = UserDefaults.standard
        let ocr = defaults.object(forKey: "rule.ocr") as? Bool ?? true
        let dedup = defaults.object(forKey: "rule.dedup") as? Bool ?? true
        let expiry = defaults.object(forKey: "rule.expiry") as? Bool ?? true
        let imported = defaults.object(forKey: "rule.imported") as? Bool ?? true

        phase = .scanning(0)
        let summary = await Scanner.scan(
            useOCR: ocr,
            useDedup: dedup,
            useExpiry: expiry,
            includeImported: imported
        ) { p in
            Task { @MainActor in
                self.phase = .scanning(p)
            }
        }

        if summary.items.isEmpty {
            loadDemo()
        } else {
            items = summary.items
            isDemo = false
            pendingDeletion = []
            decisions = [:]
            lastScan = Date()
            phase = .ready
        }
    }

    func loadDemo() {
        items = DemoData.items
        isDemo = true
        phase = .ready
        lastScan = Date()
        pendingDeletion = []
        decisions = [:]
    }

    // MARK: - 标记

    /// 记录一次处置。删 → 进待删池；保留 → 移出待删池；跳过 → 不改待删池。
    func record(_ action: SwipeAction, for item: ShotItem) {
        decisions[item.id] = action
        switch action {
        case .delete:
            pendingDeletion.insert(item.id)
        case .keep:
            pendingDeletion.remove(item.id)
        case .skip:
            break
        }
    }

    func addToPending(_ ids: Set<String>) {
        pendingDeletion.formUnion(ids)
        for id in ids { decisions[id] = .delete }
    }

    func removeFromPending(_ ids: Set<String>) {
        pendingDeletion.subtract(ids)
        for id in ids { decisions[id] = .keep }
    }

    func clearPending() {
        pendingDeletion.removeAll()
        decisions = [:]
    }

    // MARK: - 删除

    @discardableResult
    func commitPending() async -> (count: Int, error: String?) {
        let ids = pendingDeletion
        guard !ids.isEmpty else { return (0, nil) }

        let targets = items.filter { ids.contains($0.id) }
        let assets = targets.compactMap { $0.asset }

        if !isDemo && !assets.isEmpty {
            do {
                try await PhotoLibrary.delete(assets)
            } catch {
                return (0, error.localizedDescription)
            }
        }

        items.removeAll { ids.contains($0.id) }
        clearPending()
        return (targets.count, nil)
    }

    @discardableResult
    func delete(ids: Set<String>) async -> (Int, String?) {
        pendingDeletion.formUnion(ids)
        return await commitPending()
    }
}
