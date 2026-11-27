import SwiftUI

struct LearnHomeView: View {
    @Environment(ProgressStore.self) private var progress
    @Environment(AppRouter.self) private var router
    @State private var showSettings = false

    private let repo = ContentRepository.shared

    private var totalMinutes: Int {
        repo.lessons.reduce(0) { $0 + $1.lesson.minutes }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                heroSection

                WidgetRegistry.view(for: "OhmsLawLab", props: ["compact": .bool(true)])

                ForEach(repo.stages) { stage in
                    VStack(alignment: .leading, spacing: 12) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(stage.title)
                                .font(.title3.weight(.semibold))
                                .foregroundStyle(LabTheme.foreground)
                            Text(stage.summary)
                                .font(.subheadline)
                                .foregroundStyle(LabTheme.mutedForeground)
                        }

                        LazyVGrid(
                            columns: [GridItem(.adaptive(minimum: 280, maximum: 420), spacing: 12)],
                            spacing: 12
                        ) {
                            ForEach(stage.chapters) { chapter in
                                NavigationLink(value: LearnRoute.chapter(chapter.id)) {
                                    chapterCard(chapter)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, LabTheme.pagePadding)
            .padding(.vertical, 16)
        }
        .background(LabTheme.background)
        .navigationTitle("Ohmwork")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showSettings = true
                } label: {
                    Image(systemName: "gearshape")
                }
                .accessibilityLabel("设置")
            }
        }
        .sheet(isPresented: $showSettings) {
            SettingsSheetView()
        }
    }

    private var heroSection: some View {
        let next = progress.nextLesson(from: repo.lessons)
        let doneCount = progress.completedKeys.count
        let total = max(1, repo.lessons.count)

        return VStack(alignment: .leading, spacing: 14) {
            Text("动手拨一拨，电路就看懂了")
                .font(.title.weight(.bold))
                .foregroundStyle(LabTheme.foreground)

            Text("每个概念都配一个能拖、能调、会动的小实验。从电压电流讲到传感器、射频和 PCB 设计，\(repo.lessons.count) 节课，一步一步来。")
                .font(.subheadline)
                .foregroundStyle(LabTheme.mutedForeground)

            HStack(spacing: 12) {
                if let next {
                    NavigationLink(value: LearnRoute.lesson(next.key)) {
                        HStack(spacing: 6) {
                            Text(doneCount > 0 ? "继续：\(next.lesson.title)" : "开始第一课")
                                .font(.subheadline.weight(.semibold))
                            Image(systemName: "arrow.right")
                                .font(.footnote.weight(.semibold))
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 11)
                        .background(LabTheme.primary)
                        .foregroundStyle(LabTheme.primaryForeground)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                    .buttonStyle(.plain)
                }

                Spacer()

                if doneCount > 0 {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("\(doneCount) / \(total) 课")
                            .font(.subheadline.monospacedDigit().weight(.semibold))
                            .foregroundStyle(LabTheme.foreground)
                        ProgressView(value: Double(doneCount), total: Double(total))
                            .tint(LabTheme.success)
                            .frame(width: 96)
                    }
                } else {
                    HStack(spacing: 16) {
                        statItem("\(repo.stages.count)", "阶段")
                        statItem("\(repo.lessons.count)", "课程")
                        statItem("~\(Int((Double(totalMinutes) / 60.0).rounded()))h", "时长")
                    }
                }
            }
        }
        .padding(16)
        .background(LabTheme.sunken)
        .clipShape(RoundedRectangle(cornerRadius: LabTheme.cornerRadius))
        .overlay(
            RoundedRectangle(cornerRadius: LabTheme.cornerRadius)
                .stroke(LabTheme.border, lineWidth: 1)
        )
    }

    private func statItem(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(value)
                .font(.headline.monospacedDigit())
                .foregroundStyle(LabTheme.foreground)
            Text(label)
                .font(.caption)
                .foregroundStyle(LabTheme.faintForeground)
        }
    }

    private func chapterCard(_ chapter: Chapter) -> some View {
        let done = progress.chapterCount(chapter)
        let total = chapter.lessons.count

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: chapter.sfSymbol)
                    .font(.body)
                    .foregroundStyle(LabTheme.mutedForeground)
                    .frame(width: 24)
                Text(chapter.title)
                    .font(.headline)
                    .foregroundStyle(LabTheme.foreground)
                Spacer()
                Text("\(done)/\(total)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(done == total && total > 0 ? LabTheme.success : LabTheme.faintForeground)
            }

            Text(chapter.summary)
                .font(.footnote)
                .foregroundStyle(LabTheme.mutedForeground)
                .lineLimit(2)

            VStack(alignment: .leading, spacing: 4) {
                ForEach(chapter.lessons) { lesson in
                    let isDone = progress.isDone("\(chapter.id)/\(lesson.slug)")
                    HStack(spacing: 7) {
                        Circle()
                            .fill(isDone ? LabTheme.success : LabTheme.inputBorder)
                            .frame(width: 6, height: 6)
                        Text(lesson.title)
                            .font(.caption)
                            .foregroundStyle(isDone ? LabTheme.foreground : LabTheme.mutedForeground)
                            .lineLimit(1)
                    }
                }
            }
            .padding(.top, 2)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(LabTheme.card)
        .clipShape(RoundedRectangle(cornerRadius: LabTheme.cornerRadius))
        .overlay(
            RoundedRectangle(cornerRadius: LabTheme.cornerRadius)
                .stroke(LabTheme.border, lineWidth: 1)
        )
    }
}
