import SwiftUI

/// Renders Ohmwork prose paragraphs containing inline `**bold**`, `*italic*`, `` `code` ``,
/// `[link](target)`, and `$latex$` math spans natively in SwiftUI.
struct RichTextView: View {
    let text: String
    var font: Font = .body
    var color: Color = LabTheme.foreground
    var onNavigateRoute: ((String) -> Void)? = nil

    var body: some View {
        let attributed = buildAttributedString(from: text)
        Text(attributed)
            .font(font)
            .foregroundStyle(color)
            .lineSpacing(6)
            .environment(\.openURL, OpenURLAction { url in
                if url.scheme == "ohmwork" {
                    let route = url.absoluteString.replacingOccurrences(of: "ohmwork://", with: "/")
                    onNavigateRoute?(route)
                    return .handled
                }
                return .systemAction
            })
    }

    private func buildAttributedString(from raw: String) -> AttributedString {
        // First replace inline $...$ math expressions with Unicode/clean math representation
        let normalized = replaceInlineMath(raw)
        // Convert internal links [label](/path) -> [label](ohmwork://path) so OpenURLAction intercepts cleanly
        let linked = normalized.replacingOccurrences(
            of: #"\[([^\]]+)\]\((/[^)]+)\)"#,
            with: "[$1](ohmwork:/$2)",
            options: .regularExpression
        )
        if let md = try? AttributedString(
            markdown: linked,
            options: AttributedString.MarkdownParsingOptions(
                interpretedSyntax: .inlineOnlyPreservingWhitespace
            )
        ) {
            return md
        }
        return AttributedString(normalized)
    }

    private func replaceInlineMath(_ input: String) -> String {
        var result = ""
        let chars = Array(input)
        var i = 0
        while i < chars.count {
            if chars[i] == "$" && (i + 1 < chars.count && chars[i + 1] != "$") {
                // Find closing $
                var j = i + 1
                var found = false
                while j < chars.count {
                    if chars[j] == "$" {
                        found = true
                        break
                    }
                    j += 1
                }
                if found {
                    let inner = String(chars[(i + 1)..<j])
                    result += NativeMathView.inlineMathString(inner)
                    i = j + 1
                    continue
                }
            }
            result.append(chars[i])
            i += 1
        }
        return result
    }
}
