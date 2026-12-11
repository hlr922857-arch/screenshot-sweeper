import Foundation
import Photos
import UIKit
import SwiftUI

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

    func count(_ bucket: Bucket) -> Int {
        items.filter { $0.bucket == bucket }.count
    }

    func bytes(_ bucket: Bucket) -> Int64 {
        items.filter { $0.bucket == bucket }.reduce(Int64(0)) { $0 + $1.estimatedBytes }
    }

    func scan() async {
        auth = PhotoLibrary.currentStatus()
        if auth == .notDetermined {
            auth = await PhotoLibrary.requestAccess()
        }
        guard auth == .authorized || auth == .limited else {
            phase = .failed("没有相册访问权限，无法扫描截图。")
            if items.isEmpty {
                items = DemoData.items
                isDemo = true
            }
            return
        }

        let defaults = UserDefaults.standard
        let ocr = defaults.object(forKey: "rule.ocr") as? Bool ?? true
        let dedup = defaults.object(forKey: "rule.dedup") as? Bool ?? true
        let expiry = defaults.object(forKey: "rule.expiry") as? Bool ?? true

        phase = .scanning(0)
        let summary = await Scanner.scan(
            useOCR: ocr,
            useDedup: dedup,
            useExpiry: expiry
        ) { p in
            Task { @MainActor in
                self.phase = .scanning(p)
            }
        }

        if summary.items.isEmpty {
            items = DemoData.items
            isDemo = true
        } else {
            items = summary.items
            isDemo = false
        }
        lastScan = Date()
        phase = .ready
    }

    @discardableResult
    func delete(ids: Set<String>) async -> (Int, String?) {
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
        return (targets.count, nil)
    }

    func loadDemo() {
        items = DemoData.items
        isDemo = true
        phase = .ready
        lastScan = Date()
    }
}
