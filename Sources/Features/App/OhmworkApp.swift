import SwiftUI

@main
struct OhmworkApp: App {
    @UIApplicationDelegateAdaptor(AppOrientationDelegate.self) private var appDelegate
    @State private var progress = ProgressStore()
    @State private var settings = AppSettings()
    @State private var router = AppRouter()

    init() {
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-darkMode") {
            settings.appearance = .dark
        } else if args.contains("-lightMode") {
            settings.appearance = .light
        }
        if let idx = args.firstIndex(of: "-demoScreen"), idx + 1 < args.count {
            let screen = args[idx + 1]
            switch screen {
            case "home":
                router.selectedTab = .learn
                router.learnPath = []
            case "tools":
                router.selectedTab = .tools
            case "symbols":
                router.selectedTab = .reference
                router.referenceSection = .symbols
            case "glossary":
                router.selectedTab = .reference
                router.referenceSection = .glossary
            case "search":
                router.selectedTab = .search
            default:
                if screen.hasPrefix("lesson:") {
                    let key = String(screen.dropFirst("lesson:".count))
                    if ContentRepository.shared.findLesson(key) != nil {
                        router.selectedTab = .learn
                        router.learnPath = [.lesson(key)]
                    }
                } else if screen.hasPrefix("tool:") {
                    let id = String(screen.dropFirst("tool:".count))
                    router.navigate(to: "/tools/\(id)")
                }
            }
        }
    }

    var body: some Scene {
        WindowGroup {
            MainTabView()
                .environment(progress)
                .environment(settings)
                .environment(router)
        }
    }
}
