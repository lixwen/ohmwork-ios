import SwiftUI

/// Interactive multiple-choice quiz card matching `src/lab/Quiz.tsx`.
struct NativeQuizView: View {
    let question: String
    let options: [String]
    let answer: Int
    let explain: String?

    @State private var picked: Int? = nil

    private var isCorrect: Bool {
        picked == answer
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "questionmark.circle")
                    .font(.subheadline)
                    .foregroundStyle(LabTheme.faintForeground)
                    .padding(.top, 3)
                RichTextView(text: question, font: .subheadline.weight(.medium))
            }
            .padding(.horizontal, 14)
            .padding(.top, 14)
            .padding(.bottom, 10)

            VStack(spacing: 8) {
                ForEach(Array(options.enumerated()), id: \.offset) { idx, option in
                    let chosen = picked == idx
                    let showRight = picked != nil && idx == answer && isCorrect
                    let showWrong = chosen && !isCorrect

                    Button {
                        picked = idx
                    } label: {
                        HStack(spacing: 10) {
                            ZStack {
                                Circle()
                                    .fill(showRight ? LabTheme.success : (showWrong ? LabTheme.destructive : Color.clear))
                                    .frame(width: 22, height: 22)
                                    .overlay(
                                        Circle().stroke(
                                            showRight ? LabTheme.success : (showWrong ? LabTheme.destructive : LabTheme.inputBorder),
                                            lineWidth: 1
                                        )
                                    )
                                if showRight {
                                    Image(systemName: "checkmark")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(LabTheme.primaryForeground)
                                } else if showWrong {
                                    Image(systemName: "xmark")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(LabTheme.primaryForeground)
                                } else {
                                    Text(String(UnicodeScalar(65 + idx)!))
                                        .font(.caption.weight(.medium))
                                        .foregroundStyle(LabTheme.mutedForeground)
                                }
                            }
                            RichTextView(text: option, font: .subheadline)
                                .multilineTextAlignment(.leading)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            showRight ? LabTheme.success.opacity(0.1) :
                            (showWrong ? LabTheme.destructive.opacity(0.1) : LabTheme.card)
                        )
                        .clipShape(RoundedRectangle(cornerRadius: LabTheme.innerRadius))
                        .overlay(
                            RoundedRectangle(cornerRadius: LabTheme.innerRadius)
                                .stroke(
                                    showRight ? LabTheme.success : (showWrong ? LabTheme.destructive : LabTheme.border),
                                    lineWidth: 1
                                )
                        )
                    }
                    .buttonStyle(.plain)
                    .sensoryFeedback(
                        idx == answer ? .success : .error,
                        trigger: picked == idx ? (picked ?? -1) : -99
                    )
                }
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 14)

            if picked != nil {
                Divider().overlay(LabTheme.border)
                HStack(alignment: .top, spacing: 4) {
                    Text(isCorrect ? "答对了。" : "不对，再想想。")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(isCorrect ? LabTheme.success : LabTheme.destructive)
                    if isCorrect, let explain, !explain.isEmpty {
                        RichTextView(text: explain, font: .footnote, color: LabTheme.mutedForeground)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
            }
        }
        .background(LabTheme.card)
        .clipShape(RoundedRectangle(cornerRadius: LabTheme.cornerRadius))
        .overlay(
            RoundedRectangle(cornerRadius: LabTheme.cornerRadius)
                .stroke(LabTheme.border, lineWidth: 1)
        )
    }
}
