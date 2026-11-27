import SwiftUI

struct SearchTabView: View {
    @Environment(AppRouter.self) private var router
    @State private var query: String = ""

    private let repo = ContentRepository.shared

    private var matchingLessons: [LessonRef] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if q.isEmpty { return Array(repo.lessons.prefix(12)) }
        return repo.lessons.filter { ref in
            ref.lesson.title.lowercased().contains(q)
            || ref.lesson.summary.lowercased().contains(q)
            || ref.chapter.title.lowercased().contains(q)
            || (ref.lesson.keywords?.contains(where: { $0.lowercased().contains(q) }) ?? false)
        }
    }

    private var matchingTools: [ToolMeta] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if q.isEmpty { return Array(repo.tools.prefix(4)) }
        return repo.tools.filter { t in
            t.title.lowercased().contains(q)
            || t.keywords.contains(where: { $0.lowercased().contains(q) })
        }
    }

    private var matchingGlossary: [GlossaryEntry] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if q.isEmpty { return [] }
        return repo.glossary.filter { g in
            g.term.lowercased().contains(q)
            || (g.en?.lowercased().contains(q) ?? false)
            || g.text.lowercased().contains(q)
        }
    }

    var body: some View {
        List {
            if !matchingLessons.isEmpty {
                Section(query.isEmpty ? "推荐课程" : "课程（\(matchingLessons.count)）") {
                    ForEach(matchingLessons) { ref in
                        Button {
                            router.navigate(to: "/learn/\(ref.key)")
                        } label: {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(ref.lesson.title)
                                    .font(.body.weight(.medium))
                                    .foregroundStyle(LabTheme.foreground)
                                Text("\(ref.chapter.title) · \(ref.lesson.summary)")
                                    .font(.caption)
                                    .foregroundStyle(LabTheme.mutedForeground)
                                    .lineLimit(2)
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }
            }

            if !matchingTools.isEmpty {
                Section("计算工具") {
                    ForEach(matchingTools) { tool in
                        Button {
                            router.navigate(to: "/tools/\(tool.id)")
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: tool.sfSymbol)
                                    .foregroundStyle(LabTheme.mutedForeground)
                                Text(tool.title)
                                    .foregroundStyle(LabTheme.foreground)
                            }
                        }
                    }
                }
            }

            if !matchingGlossary.isEmpty {
                Section("术语表") {
                    ForEach(matchingGlossary) { entry in
                        Button {
                            router.glossaryQuery = entry.term
                            router.navigate(to: "/glossary")
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                HStack {
                                    Text(entry.term)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(LabTheme.foreground)
                                    if let en = entry.en {
                                        Text(en)
                                            .font(.caption)
                                            .foregroundStyle(LabTheme.faintForeground)
                                    }
                                }
                                Text(entry.text)
                                    .font(.caption)
                                    .foregroundStyle(LabTheme.mutedForeground)
                                    .lineLimit(2)
                            }
                        }
                    }
                }
            }

            if matchingLessons.isEmpty && matchingTools.isEmpty && matchingGlossary.isEmpty {
                ContentUnavailableView.search(text: query)
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("搜索")
        .searchable(text: $query, prompt: "搜索课程、元件、公式、工具或术语")
    }
}
