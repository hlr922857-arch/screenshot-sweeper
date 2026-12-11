import SwiftUI

@main
struct ScreenshotSweeperApp: App {
    @StateObject private var store = SweeperStore()

    var body: some Scene {
        WindowGroup {
            HomeView()
                .environmentObject(store)
                .tint(.blue)
        }
    }
}
