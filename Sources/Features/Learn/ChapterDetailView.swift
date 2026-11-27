import SwiftUI

struct ChapterDetailView: View {
    let chapterId: String

    @Environment(ProgressStore.self) private var progress
    private let repo = ContentRepository.shared

    var body: some View {
        if let info = repo.findChapter(chapterId) {
            let chapter = info.chapter
            let done = progress.chapterCount(chapter)
            let total = chapter.lessons.count

            List {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(info.stage.title)
                            .font(.caption)
                            .foregroundStyle(LabTheme.faintForeground)
                        Text(chapter.summary)
                            .font(.subheadline)
                            .foregroundStyle(LabTheme.mutedForeground)
                        HStack {
                            ProgressView(value: Double(done), total: Double(max(1, total)))
                                .tint(LabTheme.success)
                            Text("\(done) / \(total) 课")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(LabTheme.mutedForeground)
                        }
                        .padding(.top, 4)
                    }
                    .padding(.vertical, 4)
                    .listRowBackground(LabTheme.sunken)
                }

                Section("课程列表") {
                    ForEach(Array(chapter.lessons.enumerated()), id: \.element.slug) { idx, lesson in
                        let key = "\(chapter.id)/\(lesson.slug)"
                        let isDone = progress.isDone(key)

                        NavigationLink(value: LearnRoute.lesson(key)) {
                            HStack(alignment: .top, spacing: 12) {
                                ZStack {
                                    Circle()
                                        .fill(isDone ? LabTheme.success.opacity(0.14) : LabTheme.muted)
                                        .frame(width: 28, height: 28)
                                    if isDone {
                                        Image(systemName: "checkmark")
                                            .font(.caption.weight(.bold))
                                            .foregroundStyle(LabTheme.success)
                                    } else {
                                        Text("\(idx + 1)")
                                            .font(.caption.monospacedDigit().weight(.medium))
                                            .foregroundStyle(LabTheme.mutedForeground)
                                    }
                                }
                                .padding(.top, 2)

                                VStack(alignment: .leading, spacing: 4) {
                                    Text(lesson.title)
                                        .font(.body.weight(.medium))
                                        .foregroundStyle(LabTheme.foreground)
                                    Text(lesson.summary)
                                        .font(.footnote)
                                        .foregroundStyle(LabTheme.mutedForeground)
                                    HStack(spacing: 8) {
                                        Text(lesson.level.rawValue)
                                            .font(.caption2.weight(.medium))
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(lesson.level.tintColor.opacity(0.12))
                                            .foregroundStyle(lesson.level.tintColor)
                                            .clipShape(Capsule())
                                        Text("\(lesson.minutes) 分钟")
                                            .font(.caption2.monospacedDigit())
                                            .foregroundStyle(LabTheme.faintForeground)
                                    }
                                    .padding(.top, 2)
                                }
                            }
                            .padding(.vertical, 4)
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle(chapter.title)
            .navigationBarTitleDisplayMode(.large)
        } else {
            ContentUnavailableView("未找到章节", systemImage: "exclamationmark.triangle")
        }
    }
}
