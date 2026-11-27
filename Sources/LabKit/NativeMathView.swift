import SwiftUI

/// Pure SwiftUI LaTeX math block renderer (handles \frac, \sqrt, superscripts, subscripts, Greek letters, operators).
struct NativeMathView: View {
    let latex: String
    var fontSize: CGFloat = 17
    var color: Color = LabTheme.foreground

    var body: some View {
        let cleaned = Self.preprocess(latex)
        let nodes = MathParser(cleaned).parse()
        ScrollView(.horizontal, showsIndicators: false) {
            MathNodeRow(nodes: nodes, fontSize: fontSize, color: color)
                .padding(.vertical, 4)
        }
        .accessibilityLabel(Self.readableText(latex))
    }

    static func preprocess(_ raw: String) -> String {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        s = s.replacingOccurrences(of: #"\left"#, with: "")
        s = s.replacingOccurrences(of: #"\right"#, with: "")
        s = s.replacingOccurrences(of: #"\big"#, with: "")
        s = s.replacingOccurrences(of: #"\,"#, with: " ")
        s = s.replacingOccurrences(of: #"\;"#, with: " ")
        s = s.replacingOccurrences(of: #"\!"#, with: "")
        return s
    }

    /// Lightweight inline math converter for `$...$` inside prose paragraphs.
    static func inlineMathString(_ latex: String) -> String {
        var s = latex.trimmingCharacters(in: .whitespacesAndNewlines)
        let replacements: [(String, String)] = [
            (#"\mathrm{([^}]*)}"#, "$1"),
            (#"\text{([^}]*)}"#, "$1"),
            (#"\mathbf{([^}]*)}"#, "$1"),
            (#"\\frac\{([^}]*)\}\{([^}]*)\}"#, "($1)/($2)"),
            (#"\\sqrt\{([^}]*)\}"#, "√($1)"),
        ]
        for (pat, rep) in replacements {
            s = s.replacingOccurrences(of: pat, with: rep, options: .regularExpression)
        }
        for (cmd, uni) in symbolTable {
            s = s.replacingOccurrences(of: cmd, with: uni)
        }
        s = s.replacingOccurrences(of: #"\,"#, with: " ")
        s = s.replacingOccurrences(of: "{", with: "")
        s = s.replacingOccurrences(of: "}", with: "")
        return s.trimmingCharacters(in: .whitespaces)
    }

    static func readableText(_ latex: String) -> String {
        inlineMathString(latex)
    }

    static let symbolTable: [(String, String)] = [
        (#"\times"#, "×"),
        (#"\cdot"#, "·"),
        (#"\div"#, "÷"),
        (#"\approx"#, "≈"),
        (#"\neq"#, "≠"),
        (#"\le"#, "≤"),
        (#"\ge"#, "≥"),
        (#"\pm"#, "±"),
        (#"\infty"#, "∞"),
        (#"\to"#, "→"),
        (#"\rightarrow"#, "→"),
        (#"\leftrightarrow"#, "↔"),
        (#"\Omega"#, "Ω"),
        (#"\Delta"#, "Δ"),
        (#"\Sigma"#, "Σ"),
        (#"\alpha"#, "α"),
        (#"\beta"#, "β"),
        (#"\gamma"#, "γ"),
        (#"\delta"#, "δ"),
        (#"\epsilon"#, "ε"),
        (#"\theta"#, "θ"),
        (#"\lambda"#, "λ"),
        (#"\mu"#, "μ"),
        (#"\pi"#, "π"),
        (#"\rho"#, "ρ"),
        (#"\sigma"#, "σ"),
        (#"\tau"#, "τ"),
        (#"\phi"#, "φ"),
        (#"\omega"#, "ω"),
        (#"\degree"#, "°"),
        (#"\|"#, "∥"),
        (#"\parallel"#, "∥"),
        (#"\log"#, "log"),
        (#"\ln"#, "ln"),
        (#"\sin"#, "sin"),
        (#"\cos"#, "cos"),
        (#"\tan"#, "tan"),
        (#"\max"#, "max"),
        (#"\min"#, "min"),
    ]
}

// MARK: - Math AST & Recursive Parser

indirect enum MathNode {
    case text(String, italic: Bool)
    case frac(num: [MathNode], den: [MathNode])
    case sqrt([MathNode])
    case script(base: MathNode, sup: [MathNode]?, sub: [MathNode]?)
    case group([MathNode])
}

private final class MathParser {
    private let chars: [Character]
    private var idx: Int = 0

    init(_ input: String) {
        self.chars = Array(input)
    }

    func parse(stopAtClosingBrace: Bool = false) -> [MathNode] {
        var nodes: [MathNode] = []
        while idx < chars.count {
            let ch = chars[idx]
            if stopAtClosingBrace && ch == "}" {
                idx += 1
                break
            }
            if ch == "{" {
                idx += 1
                let inner = parse(stopAtClosingBrace: true)
                let base = MathNode.group(inner)
                nodes.append(attachScripts(to: base))
                continue
            }
            if ch == "\\" {
                let node = parseCommand()
                nodes.append(attachScripts(to: node))
                continue
            }
            if ch == " " || ch == "\n" || ch == "\t" {
                idx += 1
                if let last = nodes.last {
                    // Preserve single space between tokens
                    if case .text(let s, _) = last, !s.hasSuffix(" ") {
                        nodes.append(.text(" ", italic: false))
                    }
                }
                continue
            }
            if ch == "^" || ch == "_" {
                let emptyBase = MathNode.text("", italic: false)
                nodes.append(attachScripts(to: emptyBase))
                continue
            }
            idx += 1
            let mapped: String
            switch ch {
            case "-": mapped = "−"
            default: mapped = String(ch)
            }
            let isVar = ch.isLetter
            let base = MathNode.text(mapped, italic: isVar)
            nodes.append(attachScripts(to: base))
        }
        return nodes
    }

    private func attachScripts(to base: MathNode) -> MathNode {
        var sup: [MathNode]? = nil
        var sub: [MathNode]? = nil
        while idx < chars.count {
            let ch = chars[idx]
            if ch == "^" {
                idx += 1
                sup = parseScriptArg()
            } else if ch == "_" {
                idx += 1
                sub = parseScriptArg()
            } else {
                break
            }
        }
        if sup != nil || sub != nil {
            return .script(base: base, sup: sup, sub: sub)
        }
        return base
    }

    private func parseScriptArg() -> [MathNode] {
        skipSpaces()
        guard idx < chars.count else { return [] }
        if chars[idx] == "{" {
            idx += 1
            return parse(stopAtClosingBrace: true)
        }
        if chars[idx] == "\\" {
            return [parseCommand()]
        }
        let ch = chars[idx]
        idx += 1
        return [.text(String(ch), italic: ch.isLetter)]
    }

    private func parseCommand() -> MathNode {
        idx += 1 // skip '\'
        guard idx < chars.count else { return .text("", italic: false) }
        if !chars[idx].isLetter {
            let sym = String(chars[idx])
            idx += 1
            if sym == "|" { return .text("∥", italic: false) }
            return .text(sym, italic: false)
        }
        var cmd = ""
        while idx < chars.count && chars[idx].isLetter {
            cmd.append(chars[idx])
            idx += 1
        }
        switch cmd {
        case "frac":
            skipSpaces()
            let num = parseGroupOrToken()
            skipSpaces()
            let den = parseGroupOrToken()
            return .frac(num: num, den: den)
        case "sqrt":
            skipSpaces()
            let inner = parseGroupOrToken()
            return .sqrt(inner)
        case "mathrm", "text", "mathbf", "operatorname":
            skipSpaces()
            let inner = parseGroupOrToken()
            return .group(forceUpright(inner))
        default:
            let fullCmd = "\\\(cmd)"
            for (k, v) in NativeMathView.symbolTable where k == fullCmd {
                return .text(v, italic: false)
            }
            return .text(cmd, italic: false)
        }
    }

    private func forceUpright(_ nodes: [MathNode]) -> [MathNode] {
        nodes.map { n in
            switch n {
            case .text(let s, _): return .text(s, italic: false)
            case .group(let g): return .group(forceUpright(g))
            default: return n
            }
        }
    }

    private func parseGroupOrToken() -> [MathNode] {
        skipSpaces()
        guard idx < chars.count else { return [] }
        if chars[idx] == "{" {
            idx += 1
            return parse(stopAtClosingBrace: true)
        }
        let ch = chars[idx]
        idx += 1
        return [.text(String(ch), italic: ch.isLetter)]
    }

    private func skipSpaces() {
        while idx < chars.count && chars[idx] == " " {
            idx += 1
        }
    }
}

private struct MathNodeRow: View {
    let nodes: [MathNode]
    let fontSize: CGFloat
    let color: Color

    var body: some View {
        HStack(alignment: .center, spacing: 1) {
            ForEach(Array(nodes.enumerated()), id: \.offset) { _, node in
                MathNodeView(node: node, fontSize: fontSize, color: color)
            }
        }
    }
}

private struct MathNodeView: View {
    let node: MathNode
    let fontSize: CGFloat
    let color: Color

    var body: some View {
        switch node {
        case .text(let s, let italic):
            Text(s)
                .font(.system(size: fontSize, weight: .regular, design: .serif))
                .italic(italic)
                .foregroundStyle(color)

        case .group(let inner):
            MathNodeRow(nodes: inner, fontSize: fontSize, color: color)

        case .frac(let num, let den):
            VStack(spacing: 2) {
                MathNodeRow(nodes: num, fontSize: max(11, fontSize * 0.84), color: color)
                    .padding(.horizontal, 4)
                Rectangle()
                    .fill(color.opacity(0.85))
                    .frame(height: 1.2)
                MathNodeRow(nodes: den, fontSize: max(11, fontSize * 0.84), color: color)
                    .padding(.horizontal, 4)
            }
            .fixedSize(horizontal: true, vertical: false)
            .padding(.horizontal, 2)

        case .sqrt(let inner):
            HStack(alignment: .center, spacing: 1) {
                Text("√")
                    .font(.system(size: fontSize * 1.1, design: .serif))
                    .foregroundStyle(color)
                VStack(spacing: 1) {
                    Rectangle()
                        .fill(color.opacity(0.85))
                        .frame(height: 1.1)
                    MathNodeRow(nodes: inner, fontSize: fontSize * 0.94, color: color)
                        .padding(.horizontal, 2)
                }
                .fixedSize(horizontal: true, vertical: false)
            }

        case .script(let base, let sup, let sub):
            HStack(alignment: .center, spacing: 0.5) {
                MathNodeView(node: base, fontSize: fontSize, color: color)
                VStack(alignment: .leading, spacing: 0) {
                    if let sup {
                        MathNodeRow(nodes: sup, fontSize: max(10, fontSize * 0.68), color: color)
                            .offset(y: -fontSize * 0.22)
                    }
                    if let sub {
                        MathNodeRow(nodes: sub, fontSize: max(10, fontSize * 0.68), color: color)
                            .offset(y: fontSize * 0.22)
                    }
                }
            }
        }
    }
}
