import Foundation
import SwiftUI

enum LessonLevel: String, Codable, Hashable {
    case beginner = "入门"
    case basic = "基础"
    case advanced = "进阶"

    var tintColor: Color {
        switch self {
        case .beginner: return LabTheme.success
        case .basic: return LabTheme.info
        case .advanced: return LabTheme.warning
        }
    }
}

struct LessonMeta: Codable, Identifiable, Hashable {
    let slug: String
    let title: String
    let summary: String
    let level: LessonLevel
    let minutes: Int
    let keywords: [String]?

    var id: String { slug }
}

struct Chapter: Codable, Identifiable, Hashable {
    let id: String
    let title: String
    let summary: String
    let sfSymbol: String
    let lucideIcon: String
    let lessons: [LessonMeta]
}

struct Stage: Codable, Identifiable, Hashable {
    let id: String
    let title: String
    let summary: String
    let chapters: [Chapter]
}

struct CurriculumPayload: Codable {
    let stages: [Stage]
}

struct LessonRef: Identifiable, Hashable {
    let stage: Stage
    let chapter: Chapter
    let lesson: LessonMeta
    let key: String
    let index: Int

    var id: String { key }
}

// MARK: - Lesson AST Blocks

struct LessonContentPayload: Codable {
    let key: String
    let blocks: [LessonBlock]
}

enum LessonBlock: Codable, Identifiable, Hashable {
    case heading(id: String, level: Int, text: String)
    case paragraph(text: String)
    case mathBlock(latex: String)
    case bulletList(items: [String])
    case orderedList(items: [String])
    case blockquote(text: String)
    case table(headers: [String], rows: [[String]])
    case callout(kind: CalloutKind, title: String?, blocks: [LessonBlock])
    case quiz(question: String, options: [String], answer: Int, explain: String?)
    case widget(widgetName: String, props: [String: JSONValue])
    case figure(caption: String?, widgetName: String, props: [String: JSONValue])
    case divider

    enum CalloutKind: String, Codable, Hashable {
        case note, tip, warn
    }

    var id: String {
        switch self {
        case .heading(let hid, let lvl, let txt): return "h-\(lvl)-\(hid)-\(txt.hashValue)"
        case .paragraph(let txt): return "p-\(txt.hashValue)"
        case .mathBlock(let l): return "m-\(l.hashValue)"
        case .bulletList(let items): return "ul-\(items.hashValue)"
        case .orderedList(let items): return "ol-\(items.hashValue)"
        case .blockquote(let txt): return "bq-\(txt.hashValue)"
        case .table(let h, let r): return "tbl-\(h.hashValue)-\(r.hashValue)"
        case .callout(let k, let t, let b): return "co-\(k.rawValue)-\(t ?? "")-\(b.hashValue)"
        case .quiz(let q, let o, let a, _): return "qz-\(q.hashValue)-\(o.count)-\(a)"
        case .widget(let w, let p): return "w-\(w)-\(p.hashValue)"
        case .figure(let c, let w, _): return "fig-\(w)-\(c ?? "")"
        case .divider: return "div"
        }
    }

    private enum CodingKeys: String, CodingKey {
        case type, id, level, text, latex, items, headers, rows, kind, title, blocks
        case question, options, answer, explain, widgetName, props, caption
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let type = try c.decode(String.self, forKey: .type)
        switch type {
        case "heading":
            let hid = try c.decodeIfPresent(String.self, forKey: .id) ?? ""
            let lvl = try c.decode(Int.self, forKey: .level)
            let txt = try c.decode(String.self, forKey: .text)
            self = .heading(id: hid, level: lvl, text: txt)
        case "paragraph":
            self = .paragraph(text: try c.decode(String.self, forKey: .text))
        case "mathBlock":
            self = .mathBlock(latex: try c.decode(String.self, forKey: .latex))
        case "bulletList":
            self = .bulletList(items: try c.decode([String].self, forKey: .items))
        case "orderedList":
            self = .orderedList(items: try c.decode([String].self, forKey: .items))
        case "blockquote":
            self = .blockquote(text: try c.decode(String.self, forKey: .text))
        case "table":
            self = .table(
                headers: try c.decode([String].self, forKey: .headers),
                rows: try c.decode([[String]].self, forKey: .rows)
            )
        case "callout":
            self = .callout(
                kind: try c.decode(CalloutKind.self, forKey: .kind),
                title: try c.decodeIfPresent(String.self, forKey: .title),
                blocks: try c.decode([LessonBlock].self, forKey: .blocks)
            )
        case "quiz":
            self = .quiz(
                question: try c.decode(String.self, forKey: .question),
                options: try c.decode([String].self, forKey: .options),
                answer: try c.decode(Int.self, forKey: .answer),
                explain: try c.decodeIfPresent(String.self, forKey: .explain)
            )
        case "widget":
            self = .widget(
                widgetName: try c.decode(String.self, forKey: .widgetName),
                props: try c.decodeIfPresent([String: JSONValue].self, forKey: .props) ?? [:]
            )
        case "figure":
            self = .figure(
                caption: try c.decodeIfPresent(String.self, forKey: .caption),
                widgetName: try c.decode(String.self, forKey: .widgetName),
                props: try c.decodeIfPresent([String: JSONValue].self, forKey: .props) ?? [:]
            )
        case "divider":
            self = .divider
        default:
            throw DecodingError.dataCorruptedError(forKey: .type, in: c, debugDescription: "Unknown block type: \(type)")
        }
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .heading(let hid, let lvl, let txt):
            try c.encode("heading", forKey: .type)
            try c.encode(hid, forKey: .id)
            try c.encode(lvl, forKey: .level)
            try c.encode(txt, forKey: .text)
        case .paragraph(let txt):
            try c.encode("paragraph", forKey: .type)
            try c.encode(txt, forKey: .text)
        case .mathBlock(let l):
            try c.encode("mathBlock", forKey: .type)
            try c.encode(l, forKey: .latex)
        case .bulletList(let items):
            try c.encode("bulletList", forKey: .type)
            try c.encode(items, forKey: .items)
        case .orderedList(let items):
            try c.encode("orderedList", forKey: .type)
            try c.encode(items, forKey: .items)
        case .blockquote(let txt):
            try c.encode("blockquote", forKey: .type)
            try c.encode(txt, forKey: .text)
        case .table(let h, let r):
            try c.encode("table", forKey: .type)
            try c.encode(h, forKey: .headers)
            try c.encode(r, forKey: .rows)
        case .callout(let k, let t, let b):
            try c.encode("callout", forKey: .type)
            try c.encode(k, forKey: .kind)
            try c.encodeIfPresent(t, forKey: .title)
            try c.encode(b, forKey: .blocks)
        case .quiz(let q, let o, let a, let e):
            try c.encode("quiz", forKey: .type)
            try c.encode(q, forKey: .question)
            try c.encode(o, forKey: .options)
            try c.encode(a, forKey: .answer)
            try c.encodeIfPresent(e, forKey: .explain)
        case .widget(let w, let p):
            try c.encode("widget", forKey: .type)
            try c.encode(w, forKey: .widgetName)
            try c.encode(p, forKey: .props)
        case .figure(let cap, let w, let p):
            try c.encode("figure", forKey: .type)
            try c.encodeIfPresent(cap, forKey: .caption)
            try c.encode(w, forKey: .widgetName)
            try c.encode(p, forKey: .props)
        case .divider:
            try c.encode("divider", forKey: .type)
        }
    }
}

enum JSONValue: Codable, Hashable {
    case string(String)
    case number(Double)
    case bool(Bool)
    case null

    init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if let b = try? c.decode(Bool.self) { self = .bool(b); return }
        if let d = try? c.decode(Double.self) { self = .number(d); return }
        if let s = try? c.decode(String.self) { self = .string(s); return }
        if c.decodeNil() { self = .null; return }
        self = .null
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
        case .string(let s): try c.encode(s)
        case .number(let n): try c.encode(n)
        case .bool(let b): try c.encode(b)
        case .null: try c.encodeNil()
        }
    }
}
