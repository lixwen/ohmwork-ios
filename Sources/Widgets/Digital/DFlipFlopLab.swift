import SwiftUI

/// An edge-triggered D flip-flop driven by hand: change D whenever you like,
/// Q only follows when a clock pulse arrives. Every action adds to the timing
/// diagram, so the "Q copies D on the rising edge" rule can be read off it.
/// Mirrors `ohmwork/src/widgets/digital/DFlipFlopLab.tsx`.
struct DFlipFlopLab: View {
    private struct Slot {
        let clk: Int
        let d: Int
        let q: Int
        var edge: Bool = false
    }

    private enum LastAction {
        case d, captured, same
    }

    private static let window = 20

    // A short story to start from: D goes high, a clock edge copies it into Q, then D drops and Q keeps the 1.
    private static let initialHist: [Slot] = [
        Slot(clk: 0, d: 0, q: 0),
        Slot(clk: 0, d: 1, q: 0),
        Slot(clk: 1, d: 1, q: 1, edge: true),
        Slot(clk: 0, d: 1, q: 1),
        Slot(clk: 0, d: 0, q: 1),
    ]

    @State private var d: Int = 0
    @State private var q: Int = 1
    @State private var hist: [Slot] = initialHist
    @State private var last: LastAction = .d

    private func push(_ slots: Slot...) {
        hist = Array((hist + slots).suffix(Self.window))
    }

    private func setD(_ value: Int) {
        guard value != d else { return }
        d = value
        last = .d
        push(Slot(clk: 0, d: value, q: q))
    }

    private func pulse() {
        // the rising edge copies D into Q; nothing happens on the way back down
        last = (d == q) ? .same : .captured
        q = d
        push(Slot(clk: 1, d: d, q: d, edge: true), Slot(clk: 0, d: d, q: d))
    }

    private func reset() {
        d = 0
        q = 1
        hist = Self.initialHist
        last = .d
    }

    private func row(_ pick: (Slot) -> Int, rest: Int) -> [TimingLevel] {
        (0..<Self.window).map { i in
            let v = i < hist.count ? pick(hist[i]) : rest
            return v == 1 ? .high : .low
        }
    }

    private var schematicElements: [SchematicElement] {
        var clockTri = Path()
        clockTri.move(to: CGPoint(x: 100, y: 70))
        clockTri.addLine(to: CGPoint(x: 110, y: 76))
        clockTri.addLine(to: CGPoint(x: 100, y: 82))

        return [
            .label(x: 140, y: 16, text: "D 触发器（74HC74 的一半）", muted: true),
            .wire(
                points: [CGPoint(x: 40, y: 46), CGPoint(x: 100, y: 46)],
                color: d == 1 ? LabTheme.Trace.voltage : nil,
                width: d == 1 ? 2.25 : 1.75
            ),
            .wire(points: [CGPoint(x: 40, y: 76), CGPoint(x: 100, y: 76)]),
            .wire(
                points: [CGPoint(x: 180, y: 46), CGPoint(x: 240, y: 46)],
                color: q == 1 ? LabTheme.Trace.voltage : nil,
                width: q == 1 ? 2.25 : 1.75
            ),
            .box(x: 100, y: 26, w: 80, h: 70, cornerRadius: 3, fill: LabTheme.background, stroke: LabTheme.foreground, lineWidth: 1.75),
            .customPath(path: clockTri, fill: nil, stroke: LabTheme.foreground, lineWidth: 1.75),
            .label(x: 108, y: 50.5, text: "D", anchor: .start),
            .label(x: 115, y: 80.5, text: "CLK", anchor: .start),
            .label(x: 172, y: 50.5, text: "Q", anchor: .end),
            .port(x: 40, y: 46, label: "D = \(d)", side: .top, color: d == 1 ? LabTheme.Trace.voltage : nil),
            .port(x: 40, y: 76, label: "CLK", side: .bottom),
            .port(x: 240, y: 46, label: "Q = \(q)", side: .top, color: q == 1 ? LabTheme.Trace.voltage : nil),
        ]
    }

    var body: some View {
        let edges: [TimingMark] = hist.enumerated().compactMap { idx, slot in
            slot.edge ? TimingMark(at: Double(idx)) : nil
        }

        let noteTone: LabNoteTone = last == .captured ? .good : .neutral
        let noteText: String
        switch last {
        case .captured:
            noteText = "时钟上升沿到了：触发器把这一刻的 D（\(d)）抄进 Q，然后一直记住它。"
        case .same:
            noteText = "时钟上升沿到了，但 D 还是 \(d)，Q 抄到的是同一个值，看不出变化。先改 D 再给时钟。"
        case .d:
            if d == q {
                noteText = "D 回到了 \(d)，和 Q 一样。中间那段变化没有碰上时钟沿，Q 完全不知道它发生过。"
            } else {
                noteText = "D 变成了 \(d)，但时钟沿还没来，Q 仍然记着 \(q)。给一个时钟脉冲试试。"
            }
        }

        return LabCard(
            title: "D 触发器",
            hint: "随便拨动 D，再给一个时钟脉冲：Q 只在时钟上升沿（竖虚线）那一刻照抄 D，其余时间不理会 D。",
            onReset: reset
        ) {
            LabStage {
                VStack(spacing: 14) {
                    SchematicCanvas(width: 280, height: 106, elements: schematicElements)
                        .accessibilityLabel("D 触发器：D = \(d)，Q = \(q)")

                    LabTimingView(
                        signals: [
                            TimingSignal(label: "CLK", values: row(\.clk, rest: 0), color: LabTheme.Trace.ref),
                            TimingSignal(label: "D", values: row(\.d, rest: d), color: LabTheme.Trace.second),
                            TimingSignal(label: "Q", values: row(\.q, rest: q)),
                        ],
                        marks: edges,
                        cursor: Double(hist.count),
                        minSlot: 10
                    )
                    .accessibilityLabel("时序图：时钟 CLK、输入 D、输出 Q 的历史")
                }
            }

            LabControls {
                VStack(alignment: .leading, spacing: 2) {
                    LabToggle(
                        label: "输入 D",
                        isOn: Binding(
                            get: { d == 1 },
                            set: { setD($0 ? 1 : 0) }
                        )
                    )
                    Text(d == 1 ? "高电平（1）" : "低电平（0）")
                        .font(.caption)
                        .foregroundStyle(LabTheme.mutedForeground)
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("时钟 CLK")
                        .font(.caption)
                        .foregroundStyle(LabTheme.mutedForeground)
                    Button {
                        pulse()
                    } label: {
                        Text("给一个时钟脉冲")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(LabTheme.foreground)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(LabTheme.background)
                            .clipShape(RoundedRectangle(cornerRadius: LabTheme.innerRadius))
                            .overlay(
                                RoundedRectangle(cornerRadius: LabTheme.innerRadius)
                                    .stroke(LabTheme.inputBorder, lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }

            LabReadouts {
                LabReadout(label: "输入 D", value: "\(d)", color: LabTheme.Trace.second)
                LabReadout(label: "输出 Q", value: "\(q)", color: LabTheme.Trace.voltage)
                LabReadout(
                    label: "Q 和 D",
                    value: d == q ? "一致" : "不一致",
                    sub: d == q ? nil : "等下一个时钟沿"
                )
            }

            LabNote(tone: noteTone, text: noteText)
        }
    }
}
