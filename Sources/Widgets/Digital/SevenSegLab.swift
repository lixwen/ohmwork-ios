import SwiftUI

/// Four input bits -> the seven segment lines -> a digit that shows 0–F.
/// Mirrors `ohmwork/src/widgets/digital/SevenSegLab.tsx`.
struct SevenSegLab: View {
    private static let segments = ["a", "b", "c", "d", "e", "f", "g"]
    /// Which segments light for 0–F. Bit 0 is segment a ... bit 6 is segment g (the usual "gfedcba" code).
    private static let codes = [0x3f, 0x06, 0x5b, 0x4f, 0x66, 0x6d, 0x7d, 0x07, 0x7f, 0x6f, 0x77, 0x7c, 0x39, 0x5e, 0x79, 0x71]
    private static let glyphs = Array("0123456789AbCdEF")

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @State private var value: Int = 10
    @State private var anode: Bool = false

    private static func bin(_ n: Int, width: Int) -> String {
        let s = String(n, radix: 2)
        return s.count >= width ? s : String(repeating: "0", count: width - s.count) + s
    }

    private static func hex2(_ n: Int) -> String {
        let s = String(n, radix: 16, uppercase: true)
        return "0x" + (s.count >= 2 ? s : "0" + s)
    }

    private static func polygonPath(_ pts: [(CGFloat, CGFloat)]) -> Path {
        var p = Path()
        guard let first = pts.first else { return p }
        p.move(to: CGPoint(x: first.0, y: first.1))
        for pt in pts.dropFirst() {
            p.addLine(to: CGPoint(x: pt.0, y: pt.1))
        }
        p.closeSubpath()
        return p
    }

    private static func horizontalSegment(cx: CGFloat, cy: CGFloat) -> Path {
        polygonPath([
            (cx - 28, cy),
            (cx - 21, cy - 7),
            (cx + 21, cy - 7),
            (cx + 28, cy),
            (cx + 21, cy + 7),
            (cx - 21, cy + 7),
        ])
    }

    private static func verticalSegment(cx: CGFloat, cy: CGFloat) -> Path {
        polygonPath([
            (cx, cy - 30),
            (cx + 7, cy - 23),
            (cx + 7, cy + 23),
            (cx, cy + 30),
            (cx - 7, cy + 23),
            (cx - 7, cy - 23),
        ])
    }

    private static let shapes: [(path: Path, label: CGPoint)] = [
        (horizontalSegment(cx: 70, cy: 34), CGPoint(x: 70, y: 19)),    // a
        (verticalSegment(cx: 100, cy: 66), CGPoint(x: 118, y: 70.5)),  // b
        (verticalSegment(cx: 100, cy: 130), CGPoint(x: 118, y: 134.5)),// c
        (horizontalSegment(cx: 70, cy: 162), CGPoint(x: 70, y: 185)),  // d
        (verticalSegment(cx: 40, cy: 130), CGPoint(x: 22, y: 134.5)),  // e
        (verticalSegment(cx: 40, cy: 66), CGPoint(x: 22, y: 70.5)),    // f
        (horizontalSegment(cx: 70, cy: 98), CGPoint(x: 70, y: 85)),    // g
    ]

    private func schematicElements(lit: [Bool]) -> [SchematicElement] {
        let litColor = LabTheme.Glow.red.color
        var els: [SchematicElement] = []
        for (i, name) in Self.segments.enumerated() {
            let isLit = lit[i]
            let shape = Self.shapes[i]
            els.append(
                .customPath(
                    path: shape.path,
                    fill: isLit ? litColor : LabTheme.inputBorder.opacity(0.55),
                    stroke: nil
                )
            )
            els.append(
                .label(
                    x: shape.label.x,
                    y: shape.label.y,
                    text: name,
                    bold: isLit,
                    muted: !isLit
                )
            )
        }
        return els
    }

    private func decoderIOColumn(lit: [Bool]) -> some View {
        let litColor = LabTheme.Glow.red.color
        return VStack(spacing: 8) {
            Text("4 位二进制输入")
                .font(.caption)
                .foregroundStyle(LabTheme.mutedForeground)

            HStack(spacing: 6) {
                ForEach([3, 2, 1, 0], id: \.self) { i in
                    let on = ((value >> i) & 1) == 1
                    VStack(spacing: 3) {
                        Button {
                            value ^= (1 << i)
                        } label: {
                            Text(on ? "1" : "0")
                                .font(.subheadline.monospacedDigit().weight(.semibold))
                                .foregroundStyle(on ? LabTheme.primaryForeground : LabTheme.mutedForeground)
                                .frame(width: 36, height: 36)
                                .background(on ? LabTheme.primary : LabTheme.background)
                                .clipShape(RoundedRectangle(cornerRadius: 6))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 6)
                                        .stroke(on ? LabTheme.primary : LabTheme.inputBorder, lineWidth: 1)
                                )
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("输入位 D\(i)（位权 \(1 << i)），现在是 \(on ? 1 : 0)，点击翻转")

                        Text("D\(i)")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(LabTheme.faintForeground)
                    }
                }
            }

            Image(systemName: "arrow.down")
                .font(.subheadline)
                .foregroundStyle(LabTheme.faintForeground)

            Text("译码器的 7 根输出线\(anode ? "（低电平点亮）" : "（高电平点亮）")")
                .font(.caption)
                .foregroundStyle(LabTheme.mutedForeground)

            HStack(spacing: 4) {
                ForEach(Array(Self.segments.enumerated()), id: \.offset) { i, name in
                    let isLit = lit[i]
                    let level = (isLit != anode) ? 1 : 0
                    VStack(spacing: 3) {
                        Text("\(level)")
                            .font(.caption.monospacedDigit().weight(.semibold))
                            .foregroundStyle(isLit ? litColor : LabTheme.faintForeground)
                            .frame(width: 28, height: 28)
                            .background(LabTheme.background)
                            .clipShape(RoundedRectangle(cornerRadius: 4))
                            .overlay(
                                RoundedRectangle(cornerRadius: 4)
                                    .stroke(isLit ? litColor : LabTheme.inputBorder, lineWidth: 1)
                            )
                        Text(name)
                            .font(.caption)
                            .foregroundStyle(LabTheme.faintForeground)
                    }
                }
            }
        }
    }

    var body: some View {
        let code = Self.codes[value]
        let lit = (0..<Self.segments.count).map { ((code >> $0) & 1) == 1 }
        let wireCode = anode ? (~code & 0x7f) : code
        let litNames = zip(Self.segments, lit).compactMap { $0.1 ? $0.0 : nil }.joined(separator: " ")
        let litCount = lit.filter { $0 }.count
        let glyph = String(Self.glyphs[value])
        let litColor = LabTheme.Glow.red.color

        let display = SchematicCanvas(width: 140, height: 196, elements: schematicElements(lit: lit))
            .frame(maxWidth: 168)
            .accessibilityLabel("七段数码管，显示 \(glyph)，点亮的段：\(litNames)")

        let lowercaseNote = (value == 11 || value == 13) ? "七段拼不出大写的 B 和 D（会和 8、0 长得一样），所以用小写的 b、d。" : ""
        let anodeNote = anode ? "共阳接法下输出全部取反：要亮的段输出 0。" : ""
        let noteText = "输入 \(Self.bin(value, width: 4))（十进制 \(value)）：点亮 \(litNames) 这 \(litCount) 段，显示「\(glyph)」。\(lowercaseNote)\(anodeNote)"

        return LabCard(
            title: "七段译码器",
            hint: "点 4 个输入位，或者拖滑块从 0 走到 15：译码器决定 a–g 七段里哪几段亮。",
            onReset: {
                value = 10
                anode = false
            }
        ) {
            LabStage {
                if horizontalSizeClass == .regular {
                    HStack(alignment: .center, spacing: 36) {
                        Spacer(minLength: 0)
                        decoderIOColumn(lit: lit)
                        display
                        Spacer(minLength: 0)
                    }
                } else {
                    VStack(spacing: 16) {
                        decoderIOColumn(lit: lit)
                        display
                    }
                }
            }

            LabControls {
                LabSlider(
                    label: "输入的数",
                    value: Binding(
                        get: { Double(value) },
                        set: { value = Int($0.rounded()) }
                    ),
                    min: 0,
                    max: 15,
                    step: 1,
                    format: { v in
                        let n = Int(v.rounded())
                        return "\(n)（\(Self.bin(n, width: 4))）"
                    }
                )
                VStack(alignment: .leading, spacing: 2) {
                    LabToggle(label: "换成共阳数码管", isOn: $anode)
                    Text("公共端接电源，输出低电平的段才亮")
                        .font(.caption)
                        .foregroundStyle(LabTheme.mutedForeground)
                }
            }

            LabReadouts {
                LabReadout(label: "二进制", value: Self.bin(value, width: 4))
                LabReadout(label: "十六进制", value: "0x\(glyph.uppercased())")
                LabReadout(label: "数码管显示", value: glyph, color: litColor)
                LabReadout(
                    label: "段码（gfedcba）",
                    value: Self.hex2(wireCode),
                    sub: Self.bin(wireCode, width: 7)
                )
            }

            LabNote(text: noteText)
        }
    }
}
