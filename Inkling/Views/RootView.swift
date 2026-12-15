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

private enum InklingTab: Hashable {
    case today
    case all
    case settings
    case search
}

@available(iOS 18.0, *)
private struct InklingTabBar: View {
    @State private var searchText = ""
    @State private var tab = InklingTab.today

    var body: some View {
        TabView(selection: $tab) {
            Tab("今天", systemImage: "doc.text", value: InklingTab.today) {
                CaptureView(scope: .today, showsSettingsLink: false)
            }
            Tab("全部", systemImage: "square.stack.3d.up", value: InklingTab.all) {
                CaptureView(scope: .all, showsComposer: false, showsSettingsLink: false)
            }
            Tab("设置", systemImage: "gearshape", value: InklingTab.settings) {
                NavigationStack {
                    SettingsView()
                }
            }
            Tab(value: InklingTab.search, role: .search) {
                IdeaSearchView(query: searchText)
                    .searchable(text: $searchText, prompt: "搜索闪念")
            }
        }
        .onChange(of: tab) { _, _ in
            Haptics.selectionChanged()
        }
        .onAppear {
            Haptics.prepare()
        }
        .modifier(SystemSearchTab())
        .modifier(LiquidGlassTabBar())
    }
}

/// 让搜索成为任务栏旁边独立的圆按钮，而不是第四个分页。
private struct SystemSearchTab: ViewModifier {
    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.tabViewSearchActivation(.searchTabSelection)
        } else {
            content
        }
    }
}

/// 选中项的流动和玻璃形变由系统任务栏完成。向下滚动时它会收起。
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
