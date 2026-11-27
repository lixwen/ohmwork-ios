import SwiftUI

/// Two 4-bit numbers added the way it is done on paper, carries on top, next to
/// the gate-level full adder of whichever column is selected.
/// Mirrors `ohmwork/src/widgets/digital/BinaryAdderLab.tsx`.
struct BinaryAdderLab: View {
    private static let columns = [4, 3, 2, 1, 0]

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @State private var a: Int = 0b0110
    @State private var b: Int = 0b0111
    @State private var col: Int = 2

    private static func bitOf(_ n: Int, _ i: Int) -> Int { (n >> i) & 1 }

    private static func bin(_ n: Int, width: Int) -> String {
        let s = String(n, radix: 2)
        if s.count >= width { return s }
        return String(repeating: "0", count: width - s.count) + s
    }

    private static func hex(_ n: Int) -> String {
        "0x\(String(n, radix: 16, uppercase: true))"
    }

    private func computeAddition() -> (carry: [Int], sumBits: [Int]) {
        var carry = [0]
        var sumBits: [Int] = []
        for i in 0..<4 {
            let ai = Self.bitOf(a, i)
            let bi = Self.bitOf(b, i)
            sumBits.append(ai ^ bi ^ carry[i])
            carry.append((ai & bi) | (carry[i] & (ai ^ bi)))
        }
        sumBits.append(carry[4])
        return (carry, sumBits)
    }

    private static func netWire(on: Bool, points: [(CGFloat, CGFloat)]) -> SchematicElement {
        .wire(
            points: points.map { CGPoint(x: $0.0, y: $0.1) },
            color: on ? LabTheme.Trace.voltage : nil,
            width: on ? 2.25 : 1.75
        )
    }

    private static func fullAdderElements(a: Bool, b: Bool, cin: Bool) -> [SchematicElement] {
        let p = a != b
        let g = a && b
        let h = p && cin
        let s = p != cin
        let cout = g || h
        let dot: (Bool) -> Color? = { $0 ? LabTheme.Trace.voltage : nil }

        return [
            // A -> AND.a (58, 32), branch at x = 46 down to XOR.a (58, 92)
            netWire(on: a, points: [(14, 32), (58, 32)]),
            netWire(on: a, points: [(46, 32), (46, 92), (58, 92)]),
            .junction(x: 46, y: 32, color: dot(a)),
            // B -> AND.b (58, 48), branch at x = 34 down to XOR.b (58, 108)
            netWire(on: b, points: [(14, 48), (58, 48)]),
            netWire(on: b, points: [(34, 48), (34, 108), (58, 108)]),
            .junction(x: 34, y: 48, color: dot(b)),
            // A·B -> OR.a (228, 92)
            netWire(on: g, points: [(118, 40), (224, 40), (224, 92), (228, 92)]),
            // A⊕B -> AND.a (160, 100), branch at x = 132 down to XOR.a (160, 152)
            netWire(on: p, points: [(118, 100), (160, 100)]),
            netWire(on: p, points: [(132, 100), (132, 152), (160, 152)]),
            .junction(x: 132, y: 100, color: dot(p)),
            // Cin -> XOR.b (160, 168), branch at x = 146 up to AND.b (160, 116)
            netWire(on: cin, points: [(14, 168), (160, 168)]),
            netWire(on: cin, points: [(146, 168), (146, 116), (160, 116)]),
            .junction(x: 146, y: 168, color: dot(cin)),
            // (A⊕B)·Cin -> OR.b (228, 108); sum and carry out to the right edge
            netWire(on: h, points: [(220, 108), (228, 108)]),
            netWire(on: s, points: [(220, 160), (288, 160)]),
            .gate(x: 88, y: 40, type: .and, a: a, b: b, out: g),
            .gate(x: 88, y: 100, type: .xor, a: a, b: b, out: p),
            .gate(x: 190, y: 108, type: .and, a: p, b: cin, out: h),
            .gate(x: 190, y: 160, type: .xor, a: p, b: cin, out: s),
            .gate(x: 258, y: 100, type: .or, a: g, b: h, out: cout),
            .port(x: 14, y: 32, label: "A", side: .top, color: dot(a)),
            .port(x: 14, y: 48, label: "B", side: .bottom, color: dot(b)),
            .port(x: 14, y: 168, label: "Cin", side: .top, color: dot(cin)),
            .port(x: 288, y: 100, color: dot(cout)),
            .port(x: 288, y: 160, color: dot(s)),
            .label(x: 294, y: 130, text: "进位 Cout", anchor: .end, color: dot(cout)),
            .label(x: 294, y: 150, text: "和 S", anchor: .end, color: dot(s)),
        ]
    }

    private func bitButton(name: String, value: Int, i: Int, toggle: @escaping () -> Void) -> some View {
        let on = Self.bitOf(value, i) == 1
        return Button(action: toggle) {
            Text(on ? "1" : "0")
                .font(.subheadline.monospacedDigit().weight(.semibold))
                .foregroundStyle(on ? LabTheme.primaryForeground : LabTheme.mutedForeground)
                .frame(width: 32, height: 32)
                .background(on ? LabTheme.primary : LabTheme.background)
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(on ? LabTheme.primary : LabTheme.inputBorder, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(name) 的位 \(i)（位权 \(1 << i)），现在是 \(on ? 1 : 0)，点击翻转")
    }

    private func additionGrid(carry: [Int], sumBits: [Int], overflow: Bool) -> some View {
        let colW: CGFloat = 36
        let rowH: CGFloat = 40

        func cellHighlight(_ i: Int, edge: Bool = false, top: Bool = false) -> some Shape {
            if edge {
                return AnyShape(
                    UnevenRoundedRectangle(
                        topLeadingRadius: top ? 6 : 0,
                        bottomLeadingRadius: top ? 0 : 6,
                        bottomTrailingRadius: top ? 0 : 6,
                        topTrailingRadius: top ? 6 : 0
                    )
                )
            }
            return AnyShape(Rectangle())
        }

        return VStack(spacing: 0) {
            // Row 1: 位权
            HStack(spacing: 4) {
                Text("位权")
                    .font(.caption)
                    .foregroundStyle(LabTheme.mutedForeground)
                    .frame(width: 34, height: rowH, alignment: .trailing)
                    .padding(.trailing, 4)

                ForEach(Self.columns, id: \.self) { i in
                    if i == 4 {
                        Text("16")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(LabTheme.faintForeground)
                            .frame(width: colW, height: rowH)
                    } else {
                        Button {
                            col = i
                        } label: {
                            Text("\(1 << i)")
                                .font(.caption.monospacedDigit().weight(i == col ? .semibold : .regular))
                                .foregroundStyle(i == col ? LabTheme.foreground : LabTheme.mutedForeground)
                                .underline(i == col)
                                .frame(width: 32, height: 28)
                        }
                        .buttonStyle(.plain)
                        .frame(width: colW, height: rowH)
                        .background(i == col ? LabTheme.muted : Color.clear)
                        .clipShape(cellHighlight(i, edge: true, top: true))
                        .accessibilityLabel("查看位权 \(1 << i) 这一位的全加器")
                    }
                }
            }

            // Row 2: 进位
            HStack(spacing: 4) {
                Text("进位")
                    .font(.caption)
                    .foregroundStyle(LabTheme.mutedForeground)
                    .frame(width: 34, height: rowH, alignment: .trailing)
                    .padding(.trailing, 4)

                ForEach(Self.columns, id: \.self) { i in
                    Text("\(carry[i])")
                        .font(.subheadline.monospacedDigit().weight(carry[i] == 1 ? .semibold : .regular))
                        .foregroundStyle(carry[i] == 1 ? LabTheme.Trace.voltage : LabTheme.faintForeground)
                        .frame(width: colW, height: rowH)
                        .background(i == col ? LabTheme.muted : Color.clear)
                }
            }

            // Row 3: A
            HStack(spacing: 4) {
                Text("A")
                    .font(.caption)
                    .foregroundStyle(LabTheme.mutedForeground)
                    .frame(width: 34, height: rowH, alignment: .trailing)
                    .padding(.trailing, 4)

                ForEach(Self.columns, id: \.self) { i in
                    Group {
                        if i < 4 {
                            bitButton(name: "A", value: a, i: i) {
                                a ^= (1 << i)
                            }
                        } else {
                            Color.clear.frame(width: colW, height: rowH)
                        }
                    }
                    .frame(width: colW, height: rowH)
                    .background(i == col ? LabTheme.muted : Color.clear)
                }
            }

            // Row 4: B
            HStack(spacing: 4) {
                Text("B")
                    .font(.caption)
                    .foregroundStyle(LabTheme.mutedForeground)
                    .frame(width: 34, height: rowH, alignment: .trailing)
                    .padding(.trailing, 4)

                ForEach(Self.columns, id: \.self) { i in
                    Group {
                        if i < 4 {
                            bitButton(name: "B", value: b, i: i) {
                                b ^= (1 << i)
                            }
                        } else {
                            Text("+")
                                .font(.title3)
                                .foregroundStyle(LabTheme.mutedForeground)
                        }
                    }
                    .frame(width: colW, height: rowH)
                    .background(i == col ? LabTheme.muted : Color.clear)
                }
            }

            Rectangle()
                .fill(LabTheme.foreground)
                .frame(width: 34 + 4 + CGFloat(Self.columns.count) * colW + CGFloat(Self.columns.count) * 4, height: 1)

            // Row 5: 和
            HStack(spacing: 4) {
                Text("和")
                    .font(.caption)
                    .foregroundStyle(LabTheme.mutedForeground)
                    .frame(width: 34, height: rowH, alignment: .trailing)
                    .padding(.trailing, 4)

                ForEach(Self.columns, id: \.self) { i in
                    Text("\(sumBits[i])")
                        .font(.title3.monospacedDigit().weight(.semibold))
                        .foregroundStyle(i == 4 && !overflow ? LabTheme.faintForeground : LabTheme.foreground)
                        .frame(width: colW, height: rowH)
                        .background(i == col ? LabTheme.muted : Color.clear)
                        .clipShape(cellHighlight(i, edge: true, top: false))
                }
            }
        }
    }

    var body: some View {
        let (carry, sumBits) = computeAddition()
        let sum = a + b
        let overflow = sum > 15
        let ai = Self.bitOf(a, col)
        let bi = Self.bitOf(b, col)
        let ci = carry[col]
        let column = ai + bi + ci

        let adderFigure = VStack(spacing: 6) {
            SchematicCanvas(
                width: 300,
                height: 186,
                elements: Self.fullAdderElements(a: ai == 1, b: bi == 1, cin: ci == 1)
            )
            .accessibilityLabel("一位全加器：两个异或门算出和，两个与门加一个或门算出进位")

            Text("位权 \(1 << col) 这一位：\(ai) + \(bi) + 进位 \(ci) = \(column)，二进制写作 \(Self.bin(column, width: 2))，本位得 \(sumBits[col])，向高位进 \(carry[col + 1])")
                .font(.caption.monospacedDigit())
                .foregroundStyle(LabTheme.mutedForeground)
                .multilineTextAlignment(.center)
        }

        let noteText: String
        if overflow {
            noteText = "\(a) + \(b) = \(sum)，超过了 4 位能表示的最大值 15。最高位的进位如果没有地方放，只剩下低 4 位 \(Self.bin(sum & 15, width: 4))（\(sum & 15)），这就是溢出。"
        } else {
            noteText = "\(a) + \(b) = \(sum)。每一位都是一个全加器：把本位的两个数和低位送来的进位加起来，得到本位的和，再把进位交给高一位。"
        }

        return LabCard(
            title: "4 位二进制加法器",
            hint: "点 A、B 的任意一位把它翻转，看进位怎么一级一级往高位传。点最上面一行的位权，换一位看它的全加器。",
            onReset: {
                a = 0b0110
                b = 0b0111
                col = 2
            }
        ) {
            LabStage {
                if horizontalSizeClass == .regular {
                    HStack(alignment: .center, spacing: 24) {
                        additionGrid(carry: carry, sumBits: sumBits, overflow: overflow)
                        adderFigure
                    }
                } else {
                    VStack(spacing: 18) {
                        additionGrid(carry: carry, sumBits: sumBits, overflow: overflow)
                        adderFigure
                    }
                }
            }

            LabReadouts {
                LabReadout(label: "A", value: "\(a)", sub: "\(Self.bin(a, width: 4))₂ · \(Self.hex(a))")
                LabReadout(label: "B", value: "\(b)", sub: "\(Self.bin(b, width: 4))₂ · \(Self.hex(b))")
                LabReadout(
                    label: "A + B",
                    value: "\(sum)",
                    color: LabTheme.Trace.voltage,
                    sub: "\(Self.bin(sum, width: 5))₂ · \(Self.hex(sum))"
                )
            }

            LabNote(tone: overflow ? .warn : .neutral, text: noteText)
        }
    }
}
