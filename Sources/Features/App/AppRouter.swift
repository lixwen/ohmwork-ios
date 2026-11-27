import Observation
import SwiftUI

enum AppTab: Hashable {
    case learn
    case tools
    case reference
    case search
}

enum ReferenceSection: String, CaseIterable, Identifiable {
    case symbols = "符号速查"
    case glossary = "术语表"
    var id: String { rawValue }
}

enum LearnRoute: Hashable {
    case chapter(String)
    case lesson(String)
}

@Observable
final class AppRouter {
    var selectedTab: AppTab = .learn
    var learnPath: [LearnRoute] = []
    var toolPath: [ToolMeta] = []
    var referenceSection: ReferenceSection = .symbols
    var glossaryQuery: String = ""

    /// Handles internal Ohmwork routes like `/learn/basics/ohms-law`, `/learn/components`, `/tools/rc`, `/symbols`, `/glossary?q=PWM`.
    func navigate(to route: String) {
        let trimmed = route.trimmingCharacters(in: .whitespacesAndNewlines)
        let comps = URLComponents(string: trimmed)
        let path = comps?.path ?? trimmed
        let parts = path.split(separator: "/").map(String.init)
        guard let first = parts.first else {
            selectedTab = .learn
            learnPath = []
            return
        }

        switch first {
        case "learn":
            selectedTab = .learn
            if parts.count >= 3 {
                let ch = parts[1]
                let slug = parts[2]
                let key = "\(ch)/\(slug)"
                if ContentRepository.shared.findLesson(key) != nil {
                    learnPath = [.chapter(ch), .lesson(key)]
                }
            } else if parts.count == 2 {
                let ch = parts[1]
                if ContentRepository.shared.findChapter(ch) != nil {
                    learnPath = [.chapter(ch)]
                }
            } else {
                learnPath = []
            }
        case "tools":
            selectedTab = .tools
            if parts.count >= 2, let tool = ContentRepository.shared.tools.first(where: { $0.id == parts[1] }) {
                toolPath = [tool]
            } else {
                toolPath = []
            }
        case "symbols":
            selectedTab = .reference
            referenceSection = .symbols
        case "glossary":
            selectedTab = .reference
            referenceSection = .glossary
            if let q = comps?.queryItems?.first(where: { $0.name == "q" })?.value {
                glossaryQuery = q
            }
        default:
            break
        }
    }
}
