import SwiftUI

struct RootView: View {
    var body: some View {
        if #available(iOS 18.0, *) {
            InklingTabBar()
        } else {
            CaptureView()
        }
    }
}

@available(iOS 18.0, *)
private struct InklingTabBar: View {
    var body: some View {
        TabView {
            Tab("今天", systemImage: "doc.text") {
                CaptureView(scope: .today, showsSettingsLink: false)
            }
            Tab("全部", systemImage: "square.stack.3d.up") {
                CaptureView(scope: .all, showsComposer: false, showsSettingsLink: false)
            }
            Tab("设置", systemImage: "gearshape") {
                NavigationStack {
                    SettingsView()
                }
            }
            Tab(role: .search) {
                IdeaSearchView()
            }
        }
        .tint(Ink.accent)
        .modifier(LiquidGlassTabBar())
    }
}

private struct LiquidGlassTabBar: ViewModifier {
    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.tabBarMinimizeBehavior(.onScrollDown)
        } else {
            content
        }
    }
}
