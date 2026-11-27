import SwiftUI

/// One gate on the bench: flip A and B, watch the leads light up and the LED
/// follow the output, with the truth table tracking the current row.
/// Mirrors `ohmwork/src/widgets/digital/LogicGateLab.tsx`.
struct LogicGateLab: View {
    private enum Kind: String, CaseIterable, Hashable {
        case and, or, not, nand, nor, xor, xnor

        var gateType: LogicGateType {
            switch self {
            case .and: return .and
            case .or: return .or
            case .not: return .not
            case .nand: return .nand
            case .nor: return .nor
            case .xor: return .xor
            case .xnor: return .xnor
            }
        }

        var meta: (name: String, english: String, exprBody: String, inverted: Bool, chip: String, rule: String) {
            switch self {
            case .and:  return ("与门", "AND", "A · B", false, "74HC08", "两个输入都是 1，输出才是 1")
            case .or:   return ("或门", "OR", "A + B", false, "74HC32", "只要有一个输入是 1，输出就是 1")
            case .not:  return ("非门", "NOT", "A", true, "74HC04", "输出总是和输入相反")
            case .nand: return ("与非门", "NAND", "A · B", true, "74HC00", "与门的结果再取反：只有两个输入都是 1 时输出 0")
            case .nor:  return ("或非门", "NOR", "A + B", true, "74HC02", "或门的结果再取反：只有两个输入都是 0 时输出 1")
            case .xor:  return ("异或门", "XOR", "A ⊕ B", false, "74HC86", "两个输入不一样时输出 1")
            case .xnor: return ("同或门", "XNOR", "A ⊕ B", true, "74HC7266", "两个输入一样时输出 1")
            }
        }

        func eval(_ a: Bool, _ b: Bool) -> Bool {
            switch self {
            case .and: return a && b
            case .or: return a || b
            case .not: return !a
            case .nand: return !(a && b)
            case .nor: return !(a || b)
            case .xor: return a != b
            case .xnor: return a == b
            }
        }
    }

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @State private var kind: Kind = .and
    @State private var a: Bool = true
    @State private var b: Bool = false

    private static func bit(_ on: Bool) -> Int { on ? 1 : 0 }

    private func schematicElements(single: Bool, y: Bool, iLed: Double) -> [SchematicElement] {
        let g = kind.meta
        var els: [SchematicElement] = []

        if single {
            els.append(
                .wire(
                    points: [CGPoint(x: 60, y: 36), CGPoint(x: 80, y: 36), CGPoint(x: 80, y: 60), CGPoint(x: 100, y: 60)],
                    color: a ? LabTheme.Trace.voltage : nil,
                    width: a ? 2.25 : 1.75
                )
            )
        } else {
            els.append(
                .wire(
                    points: [CGPoint(x: 60, y: 36), CGPoint(x: 80, y: 36), CGPoint(x: 80, y: 52), CGPoint(x: 100, y: 52)],
                    color: a ? LabTheme.Trace.voltage : nil,
                    width: a ? 2.25 : 1.75
                )
            )
            els.append(
                .wire(
                    points: [CGPoint(x: 60, y: 84), CGPoint(x: 80, y: 84), CGPoint(x: 80, y: 68), CGPoint(x: 100, y: 68)],
                    color: b ? LabTheme.Trace.voltage : nil,
                    width: b ? 2.25 : 1.75
                )
            )
        }

        els.append(
            .wire(
                points: [CGPoint(x: 160, y: 60), CGPoint(x: 180, y: 60)],
                current: iLed,
                scale: 0.004,
                color: y ? LabTheme.Trace.voltage : nil,
                width: y ? 2.25 : 1.75
            )
        )
        els.append(
            .wire(
                points: [CGPoint(x: 240, y: 60), CGPoint(x: 262, y: 60)],
                current: iLed,
                scale: 0.004
            )
        )
        els.append(.gate(x: 130, y: 60, type: kind.gateType, a: a, b: b, out: y, label: g.name))
        els.append(.resistor(x: 210, y: 60, value: "1 kΩ"))
        els.append(.led(x: 262, y: 90, rot: .r90, glowColor: .red, brightness: y ? 1 : 0, label: "LED", labelSide: .left))
        els.append(.ground(x: 262, y: 120))
        els.append(.label(x: 170, y: 50, text: "Y = \(Self.bit(y))", color: y ? LabTheme.Trace.voltage : nil, muted: !y))

        // Input pad A at (36, 36)
        els.append(
            .box(
                x: 36 - 24,
                y: 36 - 13,
                w: 48,
                h: 26,
                cornerRadius: 6,
                fill: a ? LabTheme.Trace.voltage.opacity(0.18) : LabTheme.background,
                stroke: a ? LabTheme.Trace.voltage : LabTheme.inputBorder,
                lineWidth: 1.5
            )
        )
        els.append(.label(x: 36, y: 36 + 4.5, text: "A = \(Self.bit(a))", bold: true))

        if !single {
            els.append(
                .box(
                    x: 36 - 24,
                    y: 84 - 13,
                    w: 48,
                    h: 26,
                    cornerRadius: 6,
                    fill: b ? LabTheme.Trace.voltage.opacity(0.18) : LabTheme.background,
                    stroke: b ? LabTheme.Trace.voltage : LabTheme.inputBorder,
                    lineWidth: 1.5
                )
            )
            els.append(.label(x: 36, y: 84 + 4.5, text: "B = \(Self.bit(b))", bold: true))
        }

        return els
    }

    private func truthTable(single: Bool) -> some View {
        let g = kind.meta
        let rows: [(Bool, Bool)] = single
            ? [(false, false), (true, false)]
            : [(false, false), (false, true), (true, false), (true, true)]

        return VStack(spacing: 6) {
            Text("\(g.name)的真值表")
                .font(.caption)
                .foregroundStyle(LabTheme.mutedForeground)

            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    Text("A").frame(width: 40)
                    if !single {
                        Text("B").frame(width: 40)
                    }
                    Text("Y").frame(width: 40)
                    Text("").frame(width: 48)
                }
                .font(.caption.weight(.medium))
                .foregroundStyle(LabTheme.mutedForeground)
                .padding(.vertical, 6)

                Divider().overlay(LabTheme.border)

                ForEach(Array(rows.enumerated()), id: \.offset) { idx, row in
                    let ra = row.0
                    let rb = row.1
                    let current = ra == a && (single || rb == b)
                    let ry = kind.eval(ra, rb)

                    HStack(spacing: 0) {
                        Text("\(Self.bit(ra))").frame(width: 40)
                        if !single {
                            Text("\(Self.bit(rb))").frame(width: 40)
                        }
                        Text("\(Self.bit(ry))").frame(width: 40)
                        Text(current ? "当前" : "")
                            .font(.caption)
                            .foregroundStyle(LabTheme.mutedForeground)
                            .frame(width: 48)
                    }
                    .font(.subheadline.monospacedDigit().weight(current ? .semibold : .regular))
                    .foregroundStyle(current ? LabTheme.foreground : LabTheme.mutedForeground)
                    .padding(.vertical, 6)
                    .background(current ? LabTheme.muted : Color.clear)
                    .onTapGesture {
                        a = ra
                        if !single {
                            b = rb
                        }
                    }

                    if idx < rows.count - 1 {
                        Divider().overlay(LabTheme.border)
                    }
                }
            }
            .fixedSize(horizontal: true, vertical: false)
        }
    }

    var body: some View {
        let g = kind.meta
        let single = kind == .not
        let y = kind.eval(a, b)
        let iLed = y ? (5.0 - 2.0) / 1000.0 : 0.0

        let schematic = SchematicCanvas(
            width: 300,
            height: 150,
            elements: schematicElements(single: single, y: y, iLed: iLed)
        )
        .overlay {
            GeometryReader { geo in
                let scale = min(geo.size.width / 300.0, geo.size.height / 150.0)
                let dx = (geo.size.width - 300.0 * scale) / 2.0
                let dy = (geo.size.height - 150.0 * scale) / 2.0
                ZStack {
                    Color.clear
                        .contentShape(Rectangle())
                        .frame(width: max(44, 54.0 * scale), height: max(36, 32.0 * scale))
                        .position(x: dx + 36.0 * scale, y: dy + 36.0 * scale)
                        .onTapGesture { a.toggle() }
                        .accessibilityLabel("翻转输入 A，现在是 \(Self.bit(a))")

                    if !single {
                        Color.clear
                            .contentShape(Rectangle())
                            .frame(width: max(44, 54.0 * scale), height: max(36, 32.0 * scale))
                            .position(x: dx + 36.0 * scale, y: dy + 84.0 * scale)
                            .onTapGesture { b.toggle() }
                            .accessibilityLabel("翻转输入 B，现在是 \(Self.bit(b))")
                    }
                }
            }
        }
        .accessibilityLabel("\(g.name)：输入 A\(single ? "" : "、B")，输出经过限流电阻点亮一颗 LED")

        let noteText = "\(g.name)：\(g.rule)。现在 A = \(Self.bit(a))\(single ? "" : "、B = \(Self.bit(b))")，所以 Y = \(Self.bit(y))，LED \(y ? "点亮" : "熄灭")。"

        return LabCard(
            title: "逻辑门实验台",
            hint: "换一种门，拨动输入 A 和 B（图上的输入也能点）。橙色的线是高电平，LED 亮表示输出 1。",
            onReset: {
                kind = .and
                a = true
                b = false
            }
        ) {
            LabStage {
                if horizontalSizeClass == .regular {
                    HStack(alignment: .center, spacing: 24) {
                        schematic.frame(width: 300)
                        Spacer(minLength: 0)
                        truthTable(single: single)
                        Spacer(minLength: 0)
                    }
                } else {
                    VStack(spacing: 16) {
                        schematic
                        truthTable(single: single)
                    }
                }
            }

            LabControls {
                VStack(alignment: .leading, spacing: 6) {
                    Text("逻辑门")
                        .font(.caption)
                        .foregroundStyle(LabTheme.mutedForeground)
                    Menu {
                        ForEach(Kind.allCases, id: \.self) { opt in
                            Button {
                                kind = opt
                            } label: {
                                Text("\(opt.meta.name) \(opt.meta.english)")
                            }
                        }
                    } label: {
                        HStack {
                            Text("\(g.name) \(g.english)")
                                .font(.subheadline)
                                .foregroundStyle(LabTheme.foreground)
                            Spacer()
                            Image(systemName: "chevron.up.chevron.down")
                                .font(.caption2)
                                .foregroundStyle(LabTheme.faintForeground)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .background(LabTheme.background)
                        .clipShape(RoundedRectangle(cornerRadius: LabTheme.innerRadius))
                        .overlay(
                            RoundedRectangle(cornerRadius: LabTheme.innerRadius)
                                .stroke(LabTheme.inputBorder, lineWidth: 1)
                        )
                    }
                    .accessibilityLabel("逻辑门")
                }

                VStack(alignment: .leading, spacing: 2) {
                    LabToggle(label: "输入 A", isOn: $a)
                    Text(a ? "高电平（1）" : "低电平（0）")
                        .font(.caption)
                        .foregroundStyle(LabTheme.mutedForeground)
                }

                if !single {
                    VStack(alignment: .leading, spacing: 2) {
                        LabToggle(label: "输入 B", isOn: $b)
                        Text(b ? "高电平（1）" : "低电平（0）")
                            .font(.caption)
                            .foregroundStyle(LabTheme.mutedForeground)
                    }
                }
            }

            LabReadouts {
                VStack(alignment: .leading, spacing: 2) {
                    Text("表达式")
                        .font(.caption)
                        .foregroundStyle(LabTheme.faintForeground)
                    HStack(alignment: .bottom, spacing: 4) {
                        Text("Y =")
                            .font(.headline.monospacedDigit())
                            .foregroundStyle(LabTheme.foreground)
                        VStack(spacing: 1) {
                            if g.inverted {
                                Rectangle()
                                    .fill(LabTheme.foreground)
                                    .frame(height: 1.4)
                            }
                            Text(g.exprBody)
                                .font(.headline.monospacedDigit())
                                .foregroundStyle(LabTheme.foreground)
                        }
                        .fixedSize(horizontal: true, vertical: false)
                    }
                }

                LabReadout(
                    label: "输出 Y",
                    value: "\(Self.bit(y))（\(y ? "高" : "低")电平）",
                    color: y ? LabTheme.Trace.voltage : nil
                )
                LabReadout(label: "74HC 系列型号", value: g.chip)
            }

            LabNote(text: noteText)
        }
    }
}
