import SwiftUI

struct LessonDetailView: View {
    let lessonKey: String

    @Environment(ProgressStore.self) private var progress
    @Environment(AppSettings.self) private var settings
    @Environment(AppRouter.self) private var router

    @State private var showToc = false
    @State private var doneToggleCount = 0

    private let repo = ContentRepository.shared

    var body: some View {
        if let ref = repo.findLesson(lessonKey),
           let payload = repo.loadLessonContent(key: lessonKey) {
            let film = repo.loadFilm(key: lessonKey)
            let adj = repo.adjacentLessons(for: lessonKey)
            let headings = payload.blocks.compactMap { block -> (id: String, text: String)? in
                if case .heading(let hid, let lvl, let txt) = block, lvl == 2 {
                    return (hid, txt)
                }
                return nil
            }
            let isDone = progress.isDone(lessonKey)

            ScrollViewReader { scrollProxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 18) {
                        headerBlock(ref: ref, isDone: isDone)

                        if let film {
                            NativeFilmPlayerView(title: ref.lesson.title, film: film, settings: settings)
                        }

                        ForEach(Array(payload.blocks.enumerated()), id: \.offset) { _, block in
                            LessonBlockView(block: block) { route in
                                router.navigate(to: route)
                            }
                        }

                        Divider().overlay(LabTheme.border).padding(.top, 8)

                        completionBar(ref: ref, isDone: isDone)

                        footerNav(prev: adj.prev, next: adj.next)
                    }
                    .padding(.horizontal, LabTheme.pagePadding)
                    .padding(.vertical, 16)
                    .frame(maxWidth: 740, alignment: .leading)
                    .frame(maxWidth: .infinity)
                }
                .background(LabTheme.background)
                .navigationTitle(ref.lesson.title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    if !headings.isEmpty {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button {
                                showToc = true
                            } label: {
                                Image(systemName: "list.bullet")
                            }
                            .accessibilityLabel("本页内容")
                        }
                    }
                }
                .sheet(isPresented: $showToc) {
                    NavigationStack {
                        List(headings, id: \.id) { item in
                            Button(item.text) {
                                showToc = false
                                withAnimation {
                                    scrollProxy.scrollTo(item.id, anchor: .top)
                                }
                            }
                            .foregroundStyle(LabTheme.foreground)
                        }
                        .navigationTitle("本页内容")
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ToolbarItem(placement: .topBarTrailing) {
                                Button("关闭") { showToc = false }
                            }
                        }
                    }
                    .presentationDetents([.medium])
                }
            }
            .onAppear {
                progress.recordVisit(lessonKey)
            }
        } else {
            ContentUnavailableView("课程未找到", systemImage: "doc.text.magnifyingglass")
        }
    }

    private func headerBlock(ref: LessonRef, isDone: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text(ref.chapter.title)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(LabTheme.mutedForeground)
                Text("·")
                    .foregroundStyle(LabTheme.faintForeground)
                Text(ref.lesson.level.rawValue)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(ref.lesson.level.tintColor)
                Text("·")
                    .foregroundStyle(LabTheme.faintForeground)
                Text("\(ref.lesson.minutes) 分钟")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(LabTheme.faintForeground)
                if isDone {
                    Spacer()
                    Label("已学完", systemImage: "checkmark.circle.fill")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(LabTheme.success)
                }
            }

            Text(ref.lesson.title)
                .font(.title.weight(.bold))
                .foregroundStyle(LabTheme.foreground)

            Text(ref.lesson.summary)
                .font(.subheadline)
                .foregroundStyle(LabTheme.mutedForeground)
        }
    }

    private func completionBar(ref: LessonRef, isDone: Bool) -> some View {
        Button {
            doneToggleCount += 1
            progress.toggleDone(ref.key)
        } label: {
            HStack(spacing: 8) {
                Image(systemName: isDone ? "checkmark.circle.fill" : "circle")
                    .font(.body)
                Text(isDone ? "已学完这一课" : "标记为已学完")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                if isDone {
                    Text("点击取消")
                        .font(.caption)
                        .foregroundStyle(LabTheme.mutedForeground)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(isDone ? LabTheme.success.opacity(0.12) : LabTheme.sunken)
            .foregroundStyle(isDone ? LabTheme.success : LabTheme.foreground)
            .clipShape(RoundedRectangle(cornerRadius: LabTheme.cornerRadius))
            .overlay(
                RoundedRectangle(cornerRadius: LabTheme.cornerRadius)
                    .stroke(isDone ? LabTheme.success.opacity(0.4) : LabTheme.border, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.success, trigger: doneToggleCount)
    }

    private func footerNav(prev: LessonRef?, next: LessonRef?) -> some View {
        HStack(spacing: 12) {
            if let prev {
                NavigationLink(value: LearnRoute.lesson(prev.key)) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("上一课")
                            .font(.caption)
                            .foregroundStyle(LabTheme.faintForeground)
                        Text(prev.lesson.title)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(LabTheme.foreground)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                    .background(LabTheme.card)
                    .clipShape(RoundedRectangle(cornerRadius: LabTheme.cornerRadius))
                    .overlay(RoundedRectangle(cornerRadius: LabTheme.cornerRadius).stroke(LabTheme.border, lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
            if let next {
                NavigationLink(value: LearnRoute.lesson(next.key)) {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("下一课")
                            .font(.caption)
                            .foregroundStyle(LabTheme.faintForeground)
                        Text(next.lesson.title)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(LabTheme.foreground)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding(12)
                    .background(LabTheme.card)
                    .clipShape(RoundedRectangle(cornerRadius: LabTheme.cornerRadius))
                    .overlay(RoundedRectangle(cornerRadius: LabTheme.cornerRadius).stroke(LabTheme.border, lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.bottom, 12)
    }
}

struct LessonBlockView: View {
    let block: LessonBlock
    var onNavigate: (String) -> Void

    var body: some View {
        switch block {
        case .heading(let hid, let level, let text):
            Text(text)
                .font(level <= 2 ? .title3.weight(.semibold) : .headline)
                .foregroundStyle(LabTheme.foreground)
                .padding(.top, level <= 2 ? 12 : 6)
                .id(hid)

        case .paragraph(let text):
            RichTextView(text: text, font: .body, onNavigateRoute: onNavigate)

        case .mathBlock(let latex):
            NativeMathView(latex: latex)
                .padding(.vertical, 4)
                .frame(maxWidth: .infinity, alignment: .center)

        case .bulletList(let items):
            VStack(alignment: .leading, spacing: 6) {
                ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                    HStack(alignment: .top, spacing: 8) {
                        Text("•")
                            .foregroundStyle(LabTheme.faintForeground)
                        RichTextView(text: item, font: .body, onNavigateRoute: onNavigate)
                    }
                }
            }

        case .orderedList(let items):
            VStack(alignment: .leading, spacing: 6) {
                ForEach(Array(items.enumerated()), id: \.offset) { idx, item in
                    HStack(alignment: .top, spacing: 8) {
                        Text("\(idx + 1).")
                            .font(.body.monospacedDigit())
                            .foregroundStyle(LabTheme.faintForeground)
                        RichTextView(text: item, font: .body, onNavigateRoute: onNavigate)
                    }
                }
            }

        case .blockquote(let text):
            HStack(spacing: 12) {
                Rectangle()
                    .fill(LabTheme.inputBorder)
                    .frame(width: 3)
                RichTextView(text: text, font: .body, color: LabTheme.mutedForeground, onNavigateRoute: onNavigate)
            }
            .padding(.vertical, 2)

        case .table(let headers, let rows):
            LessonTableView(headers: headers, rows: rows, onNavigate: onNavigate)

        case .callout(let kind, let title, let blocks):
            LessonCalloutView(kind: kind, title: title, blocks: blocks, onNavigate: onNavigate)

        case .quiz(let question, let options, let answer, let explain):
            NativeQuizView(question: question, options: options, answer: answer, explain: explain)

        case .widget(let widgetName, let props):
            WidgetRegistry.view(for: widgetName, props: props)

        case .figure(let caption, let widgetName, let props):
            VStack(alignment: .center, spacing: 8) {
                WidgetRegistry.view(for: widgetName, props: props)
                if let caption, !caption.isEmpty {
                    Text(caption)
                        .font(.caption)
                        .foregroundStyle(LabTheme.mutedForeground)
                        .multilineTextAlignment(.center)
                }
            }

        case .divider:
            Divider().overlay(LabTheme.border).padding(.vertical, 6)
        }
    }
}

private struct LessonTableView: View {
    let headers: [String]
    let rows: [[String]]
    var onNavigate: (String) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 0) {
                    ForEach(Array(headers.enumerated()), id: \.offset) { _, h in
                        RichTextView(text: h, font: .footnote.weight(.semibold), onNavigateRoute: onNavigate)
                            .frame(minWidth: 100, alignment: .leading)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                    }
                }
                .background(LabTheme.sunken)

                Divider().overlay(LabTheme.border)

                ForEach(Array(rows.enumerated()), id: \.offset) { rIdx, row in
                    HStack(alignment: .top, spacing: 0) {
                        ForEach(Array(row.enumerated()), id: \.offset) { _, cell in
                            RichTextView(text: cell, font: .footnote, onNavigateRoute: onNavigate)
                                .frame(minWidth: 100, alignment: .leading)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 8)
                        }
                    }
                    if rIdx < rows.count - 1 {
                        Divider().overlay(LabTheme.border)
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: LabTheme.innerRadius))
            .overlay(RoundedRectangle(cornerRadius: LabTheme.innerRadius).stroke(LabTheme.border, lineWidth: 1))
        }
    }
}

private struct LessonCalloutView: View {
    let kind: LessonBlock.CalloutKind
    let title: String?
    let blocks: [LessonBlock]
    var onNavigate: (String) -> Void

    private var accent: Color {
        switch kind {
        case .note: return LabTheme.info
        case .tip: return LabTheme.mutedForeground
        case .warn: return LabTheme.warning
        }
    }

    private var iconName: String {
        switch kind {
        case .note: return "info.circle"
        case .tip: return "lightbulb"
        case .warn: return "exclamationmark.triangle"
        }
    }

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: iconName)
                .font(.subheadline)
                .foregroundStyle(accent)
                .padding(.top, 3)
            VStack(alignment: .leading, spacing: 6) {
                if let title, !title.isEmpty {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(LabTheme.foreground)
                }
                ForEach(Array(blocks.enumerated()), id: \.offset) { _, b in
                    CalloutInnerBlockView(block: b, onNavigate: onNavigate)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(accent.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: LabTheme.cornerRadius))
        .overlay(
            RoundedRectangle(cornerRadius: LabTheme.cornerRadius)
                .stroke(accent.opacity(0.25), lineWidth: 1)
        )
    }
}

private struct CalloutInnerBlockView: View {
    let block: LessonBlock
    var onNavigate: (String) -> Void

    var body: some View {
        switch block {
        case .paragraph(let text):
            RichTextView(text: text, font: .subheadline, onNavigateRoute: onNavigate)
        case .mathBlock(let latex):
            NativeMathView(latex: latex, fontSize: 16)
        case .bulletList(let items):
            VStack(alignment: .leading, spacing: 4) {
                ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                    HStack(alignment: .top, spacing: 6) {
                        Text("•").foregroundStyle(LabTheme.faintForeground)
                        RichTextView(text: item, font: .subheadline, onNavigateRoute: onNavigate)
                    }
                }
            }
        case .orderedList(let items):
            VStack(alignment: .leading, spacing: 4) {
                ForEach(Array(items.enumerated()), id: \.offset) { idx, item in
                    HStack(alignment: .top, spacing: 6) {
                        Text("\(idx + 1).").font(.subheadline.monospacedDigit()).foregroundStyle(LabTheme.faintForeground)
                        RichTextView(text: item, font: .subheadline, onNavigateRoute: onNavigate)
                    }
                }
            }
        case .heading(_, _, let text):
            Text(text).font(.subheadline.weight(.semibold)).foregroundStyle(LabTheme.foreground)
        case .blockquote(let text):
            RichTextView(text: text, font: .subheadline, color: LabTheme.mutedForeground, onNavigateRoute: onNavigate)
        default:
            EmptyView()
        }
    }
}
