import Foundation

// MARK: - Glossary

struct GlossaryEntry: Codable, Identifiable, Hashable {
    let term: String
    let en: String?
    let text: String
    let lesson: String?

    var id: String { term }
}

struct GlossaryPayload: Codable {
    let entries: [GlossaryEntry]
}

// MARK: - Tools

struct ToolMeta: Codable, Identifiable, Hashable {
    let id: String
    let title: String
    let sfSymbol: String
    let lucideIcon: String
    let keywords: [String]
    let lesson: String?
}

struct ToolGroup: Codable, Identifiable, Hashable {
    let label: String
    let tools: [ToolMeta]

    var id: String { label }
}

struct ToolsPayload: Codable {
    let groups: [ToolGroup]
}

// MARK: - Lesson Films

struct FilmLine: Codable, Identifiable, Hashable {
    let id: String
    let text: String
    let start: Double
    let end: Double
}

struct FilmCaption: Codable, Identifiable, Hashable {
    let start: Double
    let end: Double
    let text: String

    var id: String { "\(start)-\(end)" }
}

struct FilmTiming: Codable, Hashable {
    let duration: Double
    let lines: [FilmLine]
    let beats: [String: Double]
    let captions: [FilmCaption]
}

struct FilmAsset: Identifiable, Hashable {
    let lessonKey: String
    let timing: FilmTiming
    let audioURL: URL

    var id: String { lessonKey }
}
