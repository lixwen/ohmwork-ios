import Foundation
import Observation
import SwiftUI

enum AppAppearance: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return "跟随系统"
        case .light: return "浅色"
        case .dark: return "深色"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

@Observable
final class ProgressStore {
    private static let completedKey = "ohmwork.completedLessons.v1"
    private static let lastLessonKey = "ohmwork.lastLesson.v1"

    private(set) var completedKeys: Set<String>
    private(set) var lastLessonKey: String?

    init() {
        let saved = UserDefaults.standard.stringArray(forKey: Self.completedKey) ?? []
        self.completedKeys = Set(saved)
        self.lastLessonKey = UserDefaults.standard.string(forKey: Self.lastLessonKey)
    }

    func isDone(_ key: String) -> Bool {
        completedKeys.contains(key)
    }

    func toggleDone(_ key: String) {
        if completedKeys.contains(key) {
            completedKeys.remove(key)
        } else {
            completedKeys.insert(key)
        }
        persist()
    }

    func markDone(_ key: String, done: Bool = true) {
        if done {
            completedKeys.insert(key)
        } else {
            completedKeys.remove(key)
        }
        persist()
    }

    func recordVisit(_ key: String) {
        lastLessonKey = key
        UserDefaults.standard.set(key, forKey: Self.lastLessonKey)
    }

    func chapterCount(_ chapter: Chapter) -> Int {
        chapter.lessons.reduce(0) { $0 + (completedKeys.contains("\(chapter.id)/\($1.slug)") ? 1 : 0) }
    }

    func nextLesson(from allLessons: [LessonRef]) -> LessonRef? {
        if let last = lastLessonKey,
           let current = allLessons.first(where: { $0.key == last }),
           !completedKeys.contains(current.key) {
            return current
        }
        return allLessons.first(where: { !completedKeys.contains($0.key) }) ?? allLessons.first
    }

    func resetAll() {
        completedKeys.removeAll()
        lastLessonKey = nil
        UserDefaults.standard.removeObject(forKey: Self.completedKey)
        UserDefaults.standard.removeObject(forKey: Self.lastLessonKey)
    }

    private func persist() {
        UserDefaults.standard.set(Array(completedKeys).sorted(), forKey: Self.completedKey)
    }
}

@Observable
final class AppSettings {
    private static let appearanceKey = "ohmwork.appearance.v1"
    private static let hapticsKey = "ohmwork.haptics.v1"
    private static let captionsKey = "ohmwork.captions.v1"
    private static let rateKey = "ohmwork.playbackRate.v1"

    var appearance: AppAppearance {
        didSet { UserDefaults.standard.set(appearance.rawValue, forKey: Self.appearanceKey) }
    }
    var hapticsEnabled: Bool {
        didSet { UserDefaults.standard.set(hapticsEnabled, forKey: Self.hapticsKey) }
    }
    var captionsEnabled: Bool {
        didSet { UserDefaults.standard.set(captionsEnabled, forKey: Self.captionsKey) }
    }
    var playbackRate: Float {
        didSet { UserDefaults.standard.set(playbackRate, forKey: Self.rateKey) }
    }

    init() {
        let rawApp = UserDefaults.standard.string(forKey: Self.appearanceKey) ?? AppAppearance.system.rawValue
        self.appearance = AppAppearance(rawValue: rawApp) ?? .system
        self.hapticsEnabled = UserDefaults.standard.object(forKey: Self.hapticsKey) as? Bool ?? true
        self.captionsEnabled = UserDefaults.standard.object(forKey: Self.captionsKey) as? Bool ?? true
        let savedRate = UserDefaults.standard.float(forKey: Self.rateKey)
        self.playbackRate = savedRate > 0 ? savedRate : 1.0
    }
}
