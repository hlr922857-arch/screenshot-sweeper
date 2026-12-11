import SwiftUI

@main
struct ScreenshotSweeperApp: App {
    @StateObject private var store = SweeperStore()
    @StateObject private var swipe = SwipeConfig()

    var body: some Scene {
        WindowGroup {
            HomeView()
                .environmentObject(store)
                .environmentObject(swipe)
                .tint(.blue)
        }
    }
}
