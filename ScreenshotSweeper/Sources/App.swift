import SwiftUI

@main
struct ScreenshotSweeperApp: App {
    @StateObject private var store = SweeperStore()
    @StateObject private var swipe = SwipeConfig()

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .environmentObject(store)
                .environmentObject(swipe)
                .tint(.blue)
        }
    }
}

enum MainTab: Hashable {
    case shots, photos, settings
}

struct RootTabView: View {
    @State private var tab: MainTab = .shots

    var body: some View {
        TabView(selection: $tab) {
            HomeView(tab: $tab)
                .toolbar(.hidden, for: .tabBar)
                .tag(MainTab.shots)

            NavigationStack {
                PhotoManageView()
            }
            .toolbar(.hidden, for: .tabBar)
            .tag(MainTab.photos)

            NavigationStack {
                SettingsView()
            }
            .toolbar(.hidden, for: .tabBar)
            .tag(MainTab.settings)
        }
        .overlay(alignment: .bottom) {
            GlassTabBar(selection: $tab)
        }
    }
}

/// 悬浮液态玻璃 Tab 栏：胶囊容器 + 材质毛玻璃 + 高光描边 + 选中指示胶囊。
struct GlassTabBar: View {
    @Binding var selection: MainTab
    @Namespace private var pillNS

    var body: some View {
        HStack(spacing: 0) {
            item(.shots, symbol: "photo.stack", title: "截图")
            item(.photos, symbol: "photo.on.rectangle.angled", title: "相册")
            item(.settings, symbol: "gearshape", title: "设置")
        }
        .padding(6)
        .background { glass }
        .padding(.horizontal, 28)
        .padding(.bottom, 10)
        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: selection)
    }

    private func item(_ tab: MainTab, symbol: String, title: String) -> some View {
        Button {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                selection = tab
            }
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        } label: {
            VStack(spacing: 3) {
                Image(systemName: symbol)
                    .font(.system(size: 17, weight: .semibold))
                Text(title)
                    .font(.system(size: 10, weight: .medium))
            }
            .foregroundStyle(selection == tab ? Color.blue : Color.secondary)
            .frame(maxWidth: .infinity)
            .frame(height: 50)
            .background {
                if selection == tab {
                    Capsule()
                        .fill(Color.white.opacity(0.28))
                        .matchedGeometryEffect(id: "pill", in: pillNS)
                        .shadow(color: .black.opacity(0.06), radius: 3, y: 1)
                }
            }
        }
        .buttonStyle(.plain)
    }

    /// 液态玻璃质感：毛玻璃底 + 顶部高光渐变 + 细描边 + 投影
    private var glass: some View {
        Capsule()
            .fill(.ultraThinMaterial)
            .overlay(
                // 顶部高光：玻璃上缘的反光
                LinearGradient(
                    colors: [.white.opacity(0.45), .white.opacity(0.06), .clear],
                    startPoint: .top, endPoint: .center
                )
                .clipShape(Capsule())
                .allowsHitTesting(false)
            )
            .overlay(
                Capsule()
                    .strokeBorder(
                        LinearGradient(
                            colors: [.white.opacity(0.65), .white.opacity(0.15),
                                     .white.opacity(0.45)],
                            startPoint: .topLeading, endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.8
                    )
            )
            .shadow(color: .black.opacity(0.16), radius: 14, y: 6)
            .shadow(color: .black.opacity(0.06), radius: 3, y: 1)
    }
}
