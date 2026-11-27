import SwiftUI

/// Type a chip-resistor marking (103, 4R7, 1002 …) and see the value it stands for.
/// Mirrors `ohmwork/src/widgets/components/SmdCodeLab.tsx`.
struct SmdCodeLab: View {
    // Physical chip resistor colours: black body, white silkscreen print, tinned end caps.
    private static let chipBody = Color(hex: 0x232323)
    private static let chipMark = Color(hex: 0xf2f2f2)
    private static let chipCap  = Color(hex: 0xc4c7ca)

    private static let presets = ["103", "472", "100", "4R7", "1002", "000"]

    private struct ParsedSmd {
        let ok: Bool
        let value: Double
        let style: String
        let tolerance: String
        let explain: String
        let caution: Bool
    }

    @State private var text: String = "103"

    private static func superscriptDigits(_ n: Int) -> String {
        let map: [Character: Character] = [
            "0": "⁰", "1": "¹", "2": "²", "3": "³", "4": "⁴",
            "5": "⁵", "6": "⁶", "7": "⁷", "8": "⁸", "9": "⁹", "-": "⁻"
        ]
        return String(String(n).map { map[$0] ?? $0 })
    }

    private func parseSmd(_ raw: String) -> ParsedSmd {
        let s = raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let jumper = ParsedSmd(
            ok: true,
            value: 0,
            style: "0 Ω 跳线",
            tolerance: "—",
            explain: "有效数字是 0：这是 0 Ω 电阻，当一根跳线用，用来跨过走线或预留选项。",
            caution: false
        )

        if s.range(of: #"^0{1,4}$"#, options: .regularExpression) != nil {
            return jumper
        }

        if (s.count == 3 || s.count == 4),
           let regex = try? NSRegularExpression(pattern: #"^(\d*)R(\d*)$"#),
           let match = regex.firstMatch(in: s, range: NSRange(location: 0, length: (s as NSString).length)) {
            let ns = s as NSString
            let leftRaw = ns.substring(with: match.range(at: 1))
            let rightRaw = ns.substring(with: match.range(at: 2))
            let left = leftRaw.isEmpty ? "0" : leftRaw
            let right = rightRaw.isEmpty ? "0" : rightRaw
            let value = Double("\(left).\(right)") ?? 0
            if value == 0 {
                return jumper
            }
            return ParsedSmd(
                ok: true,
                value: value,
                style: "R 当小数点",
                tolerance: s.count == 3 ? "通常 ±5%" : "通常 ±1%",
                explain: "R 站在小数点的位置：\(s) 读作 \(left).\(right) Ω。带小数的小阻值没法用「加几个零」表示，就这样写。",
                caution: false
            )
        }

        if s.range(of: #"^\d{3,4}$"#, options: .regularExpression) != nil {
            let nSig = s.count - 1
            let sigStr = String(s.prefix(nSig))
            let sig = Int(sigStr) ?? 0
            let zeros = Int(String(s.last ?? "0")) ?? 0
            if sig == 0 {
                return jumper
            }
            let value = Double(sig) * pow(10.0, Double(zeros))
            let head = "前\(nSig == 2 ? "两" : "三")位 \(sigStr) 是有效数字，最后一位 \(zeros) "
            let explain: String
            if zeros == 0 {
                explain = "\(head)表示后面一个零也不加：\(s) 是 \(SIFormat.formatSI(value, unit: "Ω"))，不是 \(s) Ω。这是最容易读错的一种。"
            } else {
                explain = "\(head)表示后面再加 \(zeros) 个零：\(sig) × 10\(Self.superscriptDigits(zeros)) Ω = \(SIFormat.formatSI(value, unit: "Ω"))。"
            }
            return ParsedSmd(
                ok: true,
                value: value,
                style: nSig == 2 ? "三位数字" : "四位数字",
                tolerance: nSig == 2 ? "通常 ±5%" : "通常 ±1%",
                explain: explain,
                caution: zeros == 0
            )
        }

        return ParsedSmd(
            ok: false,
            value: 0,
            style: "—",
            tolerance: "—",
            explain: "认不出这个丝印。这里支持三位或四位数字，以及用 R 当小数点的写法，比如 103、1002、4R7。",
            caution: false
        )
    }

    var body: some View {
        let parsed = parseSmd(text)
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let shown = trimmed.isEmpty ? "?" : String(trimmed.prefix(4))

        LabCard(
            title: "贴片丝印读数器",
            hint: "输入电阻上印的三位或四位代码，或者点下面的例子。",
            onReset: { text = "103" }
        ) {
            LabStage {
                SchematicCanvas(width: 300, height: 112) {
                    SchematicElement.box(x: 78, y: 24, w: 144, h: 60, cornerRadius: 3, fill: Self.chipCap, stroke: nil)
                    SchematicElement.box(x: 102, y: 24, w: 96, h: 60, cornerRadius: 0, fill: Self.chipBody, stroke: nil)
                    SchematicElement.label(x: 150, y: 58, text: shown, anchor: .middle, size: 28, color: Self.chipMark, bold: true)
                    SchematicElement.label(x: 150, y: 104, text: "0603 封装的实物只有 1.6 mm × 0.8 mm", muted: true)
                }
                .accessibilityLabel("一只贴片电阻，上面印着 \(shown)")
            }

            LabControls {
                VStack(alignment: .leading, spacing: 6) {
                    Text("丝印")
                        .font(.caption)
                        .foregroundStyle(LabTheme.mutedForeground)
                    TextField("103", text: $text)
                        .font(.body.monospaced())
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .frame(width: 120)
                        .background(LabTheme.background)
                        .clipShape(RoundedRectangle(cornerRadius: LabTheme.innerRadius))
                        .overlay(
                            RoundedRectangle(cornerRadius: LabTheme.innerRadius)
                                .stroke(LabTheme.inputBorder, lineWidth: 1)
                        )
                        .accessibilityLabel("贴片电阻上的丝印")
                        .onChange(of: text) { _, newValue in
                            if newValue.count > 4 {
                                text = String(newValue.prefix(4))
                            }
                        }
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("试试这些")
                        .font(.caption)
                        .foregroundStyle(LabTheme.mutedForeground)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(Self.presets, id: \.self) { code in
                                let active = trimmed == code
                                Button {
                                    text = code
                                } label: {
                                    Text(code)
                                        .font(.subheadline.monospacedDigit().weight(.medium))
                                        .foregroundStyle(active ? LabTheme.primaryForeground : LabTheme.foreground)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 6)
                                        .background(active ? LabTheme.primary : LabTheme.background)
                                        .clipShape(RoundedRectangle(cornerRadius: LabTheme.innerRadius))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: LabTheme.innerRadius)
                                                .stroke(active ? LabTheme.primary : LabTheme.inputBorder, lineWidth: 1)
                                        )
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("填入 \(code)")
                            }
                        }
                    }
                }
            }

            LabReadouts {
                LabReadout(label: "阻值", value: parsed.ok ? SIFormat.formatSI(parsed.value, unit: "Ω") : "—")
                LabReadout(label: "写法", value: parsed.ok ? parsed.style : "—")
                LabReadout(label: "精度", value: parsed.ok ? parsed.tolerance : "—")
            }

            LabNote(tone: (!parsed.ok || parsed.caution) ? .warn : .neutral, text: parsed.explain)
        }
    }
}
