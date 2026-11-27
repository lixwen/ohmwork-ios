import SwiftUI

struct MainTabView: View {
    @Environment(AppRouter.self) private var router
    @Environment(ProgressStore.self) private var progress
    @Environment(AppSettings.self) private var settings

    var body: some View {
        @Bindable var router = router
        TabView(selection: $router.selectedTab) {
            NavigationStack(path: $router.learnPath) {
                LearnHomeView()
                    .navigationDestination(for: LearnRoute.self) { route in
                        switch route {
                        case .chapter(let chapterId):
                            ChapterDetailView(chapterId: chapterId)
                        case .lesson(let key):
                            LessonDetailView(lessonKey: key)
                        }
                    }
            }
            .tabItem {
                Label("学习", systemImage: "book.pages")
            }
            .tag(AppTab.learn)

            NavigationStack(path: $router.toolPath) {
                ToolsListView()
                    .navigationDestination(for: ToolMeta.self) { tool in
                        ToolDetailView(tool: tool)
                    }
            }
            .tabItem {
                Label("工具箱", systemImage: "wrench.and.screwdriver")
            }
            .tag(AppTab.tools)

            NavigationStack {
                ReferenceTabView()
            }
            .tabItem {
                Label("速查", systemImage: "square.grid.2x2")
            }
            .tag(AppTab.reference)

            NavigationStack {
                SearchTabView()
            }
            .tabItem {
                Label("搜索", systemImage: "magnifyingglass")
            }
            .tag(AppTab.search)
        }
        .tint(LabTheme.primary)
        .preferredColorScheme(settings.appearance.colorScheme)
    }
}
