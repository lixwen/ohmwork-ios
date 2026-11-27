import SwiftUI

/// The logic-level chart as a live picture: what an output of the family
/// guarantees (left bar) against what its input accepts (right bar), with a
/// pointer for the voltage actually arriving at the input.
/// Mirrors `ohmwork/src/widgets/digital/LogicLevelLab.tsx`.
struct LogicLevelLab: View {
    private enum Family: String, CaseIterable, Hashable {
        case cmos33
        case cmos5
        case ttl5

        var spec: (name: String, vcc: Double, vil: Double, vih: Double, vol: Double, voh: Double, limit: Double) {
            switch self {
            case .cmos33: return ("3.3 V CMOS", 3.3, 0.8, 2.0, 0.4, 2.4, 3.6)
            case .cmos5: return ("5 V CMOS", 5.0, 1.5, 3.5, 0.5, 4.44, 5.5)
            case .ttl5: return ("5 V TTL", 5.0, 0.8, 2.0, 0.4, 2.4, 5.5)
            }
        }
    }

    private enum Verdict {
        case over, high, low, unsure
    }

    private static let vMax: Double = 5.0
    private static let outX: CGFloat = 82
    private static let inX: CGFloat = 176
    private static let barW: CGFloat = 36

    @State private var v: Double = 3.3
    @State private var family: Family = .cmos5

    private static func yOf(_ v: Double) -> CGFloat {
        CGFloat(214.0 - 38.0 * v)
    }

    /// "2.0 V", "4.44 V": one decimal unless the spec needs two.
    private static func volts(_ v: Double) -> String {
        let decimals = abs(v * 10.0 - (v * 10.0).rounded()) < 1e-9 ? 1 : 2
        return "\(SIFormat.fixed(v, decimals: decimals)) V"
    }

    private static func bandElements(
        x: CGFloat,
        from: Double,
        to: Double,
        color: Color,
        text: String? = nil
    ) -> [SchematicElement] {
        let top = yOf(to)
        let h = yOf(from) - top
        var items: [SchematicElement] = [
            .box(x: x, y: top, w: barW, h: h, cornerRadius: 0, fill: color.opacity(0.24), stroke: nil)
        ]
        if let text, h >= 16 {
            items.append(.label(x: x + barW / 2.0, y: top + h / 2.0 + 4.5, text: text, bold: true))
        }
        return items
    }

    private func schematicElements(
        f: (name: String, vcc: Double, vil: Double, vih: Double, vol: Double, voh: Double, limit: Double),
        inTop: Double,
        pointer: Color
    ) -> [SchematicElement] {
        var els: [SchematicElement] = [
            .label(x: Self.outX + Self.barW / 2.0, y: 14, text: "输出保证", muted: true),
            .label(x: Self.inX + Self.barW / 2.0, y: 14, text: "输入认作", muted: true),
        ]

        // Output bar: 0...VCC, with the two guaranteed bands
        els += Self.bandElements(x: Self.outX, from: 0, to: f.vol, color: LabTheme.catGray)
        els += Self.bandElements(x: Self.outX, from: f.voh, to: f.vcc, color: LabTheme.Trace.voltage)
        els.append(
            .box(
                x: Self.outX,
                y: Self.yOf(f.vcc),
                w: Self.barW,
                h: Self.yOf(0) - Self.yOf(f.vcc),
                cornerRadius: 0,
                fill: nil,
                stroke: LabTheme.inputBorder,
                lineWidth: 1.25
            )
        )

        let outMarks: [(Double, String)] = [
            (f.vcc, "VCC \(SIFormat.fixed(f.vcc, decimals: f.vcc == 5 ? 0 : 1)) V"),
            (f.voh, "VOH \(Self.volts(f.voh))"),
            (f.vol, "VOL \(Self.volts(f.vol))"),
        ]
        for (at, text) in outMarks {
            let y = Self.yOf(at)
            els.append(.wire(points: [CGPoint(x: Self.outX - 5, y: y), CGPoint(x: Self.outX, y: y)], color: LabTheme.mutedForeground, width: 1.25))
            els.append(.label(x: Self.outX - 8, y: y + 4.5, text: text, anchor: .end, muted: true))
        }

        // Input bar: 0...5 V, cut into "0", undefined, "1" and (for 3.3 V parts) the over-voltage zone
        els += Self.bandElements(x: Self.inX, from: 0, to: f.vil, color: LabTheme.catGray, text: "0")
        els += Self.bandElements(x: Self.inX, from: f.vil, to: f.vih, color: LabTheme.warning, text: "不定")
        els += Self.bandElements(x: Self.inX, from: f.vih, to: inTop, color: LabTheme.Trace.voltage, text: "1")
        if inTop < Self.vMax {
            els += Self.bandElements(x: Self.inX, from: inTop, to: Self.vMax, color: LabTheme.destructive, text: "超限")
        }
        els.append(
            .box(
                x: Self.inX,
                y: Self.yOf(Self.vMax),
                w: Self.barW,
                h: Self.yOf(0) - Self.yOf(Self.vMax),
                cornerRadius: 0,
                fill: nil,
                stroke: LabTheme.inputBorder,
                lineWidth: 1.25
            )
        )

        var inMarks: [(Double, String)] = []
        if inTop < Self.vMax {
            inMarks.append((inTop, "上限 \(Self.volts(inTop))"))
        }
        inMarks.append((f.vih, "VIH \(Self.volts(f.vih))"))
        inMarks.append((f.vil, "VIL \(Self.volts(f.vil))"))

        for (at, text) in inMarks {
            let y = Self.yOf(at)
            els.append(.wire(points: [CGPoint(x: Self.inX + Self.barW, y: y), CGPoint(x: Self.inX + Self.barW + 5, y: y)], color: LabTheme.mutedForeground, width: 1.25))
            els.append(.label(x: Self.inX + Self.barW + 8, y: y + 4.5, text: text, anchor: .start, muted: true))
        }

        // Voltage arriving at the input: an arrow from the gap into the input bar
        let py = Self.yOf(v)
        els.append(.wire(points: [CGPoint(x: 124, y: py), CGPoint(x: Self.inX - 7, y: py)], color: pointer, width: 2.25))
        var head = Path()
        head.move(to: CGPoint(x: Self.inX - 9, y: py - 5))
        head.addLine(to: CGPoint(x: Self.inX, y: py))
        head.addLine(to: CGPoint(x: Self.inX - 9, y: py + 5))
        head.closeSubpath()
        els.append(.customPath(path: head, fill: pointer, stroke: pointer, lineWidth: 1))
        els.append(
            .label(
                x: 146,
                y: py < 60 ? py + 17 : py - 7,
                text: "\(SIFormat.fixed(v, decimals: 2)) V",
                color: pointer,
                bold: true
            )
        )

        return els
    }

    var body: some View {
        let f = family.spec
        let verdict: Verdict = v > f.limit ? .over : (v >= f.vih ? .high : (v <= f.vil ? .low : .unsure))
        let pointer: Color
        let verdictText: String
        switch verdict {
        case .over:
            pointer = LabTheme.destructive
            verdictText = "超过上限"
        case .high:
            pointer = LabTheme.Trace.voltage
            verdictText = "逻辑 1"
        case .low:
            pointer = LabTheme.foreground
            verdictText = "逻辑 0"
        case .unsure:
            pointer = LabTheme.warning
            verdictText = "不确定"
        }

        let inTop = min(f.limit, Self.vMax)
        let mixed = family == .cmos5 && verdict == .unsure && v >= 2.4

        let noteTone: LabNoteTone = verdict == .over ? .bad : (verdict == .unsure ? .warn : .neutral)
        let noteText: String
        switch verdict {
        case .over:
            noteText = "\(SIFormat.fixed(v, decimals: 2)) V 超过了 \(Self.volts(f.limit)) 的上限（电源电压加 0.3 V）。不耐 5 V 的引脚会被灌进电流，可能损坏。5 V 的信号要先分压或做电平转换。"
        case .high:
            noteText = "\(SIFormat.fixed(v, decimals: 2)) V 不低于 VIH（\(Self.volts(f.vih))），\(f.name) 的输入保证把它认作 1。"
        case .low:
            noteText = "\(SIFormat.fixed(v, decimals: 2)) V 不高于 VIL（\(Self.volts(f.vil))），\(f.name) 的输入保证把它认作 0。"
        case .unsure:
            if mixed {
                noteText = "\(SIFormat.fixed(v, decimals: 2)) V 落在不确定区。3.3 V 芯片输出的高电平（2.4–3.3 V）正好在这里：5 V CMOS 的输入要 \(Self.volts(f.vih)) 以上才保证认作 1。"
            } else {
                noteText = "\(SIFormat.fixed(v, decimals: 2)) V 落在 VIL 和 VIH 之间：芯片不保证认成 0 还是 1，输出可能乱跳，输入级还会额外耗电。"
            }
        }

        return LabCard(
            title: "逻辑电平刻度",
            hint: "拖动输入电压，看它被认作 0、1，还是落进不确定区。再换一个逻辑系列，门槛会跟着变。",
            onReset: {
                v = 3.3
                family = .cmos5
            }
        ) {
            LabStage {
                SchematicCanvas(
                    width: 300,
                    height: 228,
                    elements: schematicElements(f: f, inTop: inTop, pointer: pointer)
                )
                .accessibilityLabel("\(f.name) 的逻辑电平：输出保证的范围和输入认可的范围，以及当前输入电压 \(SIFormat.fixed(v, decimals: 2)) V")
            }

            LabControls {
                LabSlider(
                    label: "输入电压",
                    value: $v,
                    min: 0,
                    max: Self.vMax,
                    step: 0.05,
                    format: { "\(SIFormat.fixed($0, decimals: 2)) V" },
                    color: LabTheme.Trace.voltage
                )
                LabSegmented(
                    "接收这个电压的芯片",
                    selection: $family,
                    options: [
                        (.cmos33, "3.3 V CMOS"),
                        (.cmos5, "5 V CMOS"),
                        (.ttl5, "5 V TTL"),
                    ]
                )
            }

            LabReadouts {
                LabReadout(
                    label: "输入电压",
                    value: "\(SIFormat.fixed(v, decimals: 2)) V",
                    color: LabTheme.Trace.voltage
                )
                LabReadout(label: "被认作", value: verdictText)
                LabReadout(
                    label: "低电平噪声容限",
                    value: "\(SIFormat.fixed(f.vil - f.vol, decimals: 2)) V",
                    sub: "VIL − VOL"
                )
                LabReadout(
                    label: "高电平噪声容限",
                    value: "\(SIFormat.fixed(f.voh - f.vih, decimals: 2)) V",
                    sub: "VOH − VIH"
                )
            }

            LabNote(tone: noteTone, text: noteText)
        }
    }
}
