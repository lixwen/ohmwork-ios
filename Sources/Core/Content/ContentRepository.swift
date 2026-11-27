import Foundation

final class ContentRepository {
    static let shared = ContentRepository()

    let stages: [Stage]
    let chapters: [Chapter]
    let lessons: [LessonRef]
    let glossary: [GlossaryEntry]
    let toolGroups: [ToolGroup]
    let tools: [ToolMeta]

    private let lessonByKey: [String: LessonRef]
    private var lessonCache: [String: LessonContentPayload] = [:]
    private let decoder = JSONDecoder()

    init(bundle: Bundle = .main) {
        if let currURL = bundle.url(forResource: "curriculum", withExtension: "json", subdirectory: "Data"),
           let data = try? Data(contentsOf: currURL),
           let payload = try? decoder.decode(CurriculumPayload.self, from: data) {
            self.stages = payload.stages
        } else {
            self.stages = []
        }

        self.chapters = stages.flatMap(\.chapters)
        var builtLessons: [LessonRef] = []
        var idx = 0
        for stage in stages {
            for ch in stage.chapters {
                for lesson in ch.lessons {
                    let ref = LessonRef(
                        stage: stage,
                        chapter: ch,
                        lesson: lesson,
                        key: "\(ch.id)/\(lesson.slug)",
                        index: idx
                    )
                    builtLessons.append(ref)
                    idx += 1
                }
            }
        }
        self.lessons = builtLessons
        self.lessonByKey = Dictionary(uniqueKeysWithValues: builtLessons.map { ($0.key, $0) })

        if let glossURL = bundle.url(forResource: "glossary", withExtension: "json", subdirectory: "Data"),
           let data = try? Data(contentsOf: glossURL),
           let payload = try? decoder.decode(GlossaryPayload.self, from: data) {
            self.glossary = payload.entries
        } else {
            self.glossary = []
        }

        if let toolsURL = bundle.url(forResource: "tools", withExtension: "json", subdirectory: "Data"),
           let data = try? Data(contentsOf: toolsURL),
           let payload = try? decoder.decode(ToolsPayload.self, from: data) {
            self.toolGroups = payload.groups
            self.tools = payload.groups.flatMap(\.tools)
        } else {
            self.toolGroups = []
            self.tools = []
        }
    }

    func findLesson(_ key: String) -> LessonRef? {
        lessonByKey[key]
    }

    func findLesson(chapterId: String, slug: String) -> LessonRef? {
        lessonByKey["\(chapterId)/\(slug)"]
    }

    func findChapter(_ chapterId: String) -> (stage: Stage, chapter: Chapter)? {
        for stage in stages {
            if let ch = stage.chapters.first(where: { $0.id == chapterId }) {
                return (stage, ch)
            }
        }
        return nil
    }

    func adjacentLessons(for key: String) -> (prev: LessonRef?, next: LessonRef?) {
        guard let ref = lessonByKey[key] else { return (nil, nil) }
        let prev = ref.index > 0 ? lessons[ref.index - 1] : nil
        let next = ref.index + 1 < lessons.count ? lessons[ref.index + 1] : nil
        return (prev, next)
    }

    func loadLessonContent(key: String, bundle: Bundle = .main) -> LessonContentPayload? {
        if let cached = lessonCache[key] { return cached }
        let parts = key.split(separator: "/")
        guard parts.count == 2 else { return nil }
        let subdir = "Data/lessons/\(parts[0])"
        let name = String(parts[1])
        guard let url = bundle.url(forResource: name, withExtension: "json", subdirectory: subdir),
              let data = try? Data(contentsOf: url),
              let payload = try? decoder.decode(LessonContentPayload.self, from: data) else {
            return nil
        }
        lessonCache[key] = payload
        return payload
    }

    func loadFilm(key: String, bundle: Bundle = .main) -> FilmAsset? {
        let parts = key.split(separator: "/")
        guard parts.count == 2 else { return nil }
        let subdir = "Films/\(parts[0])/\(parts[1])"
        guard let timingURL = bundle.url(forResource: "timing", withExtension: "json", subdirectory: subdir),
              let audioURL = bundle.url(forResource: "audio", withExtension: "mp3", subdirectory: subdir),
              let data = try? Data(contentsOf: timingURL),
              let timing = try? decoder.decode(FilmTiming.self, from: data) else {
            return nil
        }
        return FilmAsset(lessonKey: key, timing: timing, audioURL: audioURL)
    }

    func allReferencedWidgetNames(bundle: Bundle = .main) -> Set<String> {
        var names = Set<String>()
        for lesson in lessons {
            if let content = loadLessonContent(key: lesson.key, bundle: bundle) {
                for block in content.blocks {
                    switch block {
                    case .widget(let name, _), .figure(_, let name, _):
                        names.insert(name)
                    default:
                        break
                    }
                }
            }
        }
        return names
    }
}
