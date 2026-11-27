import Combine
import SwiftUI

/// Four flip-flops wired two ways. As a counter each stage halves the frequency
/// of the one before; as a shift register one bit enters per clock and the
/// others move along. The timing diagram records every half period.
/// Mirrors `ohmwork/src/widgets/digital/CounterShiftLab.tsx`.
struct CounterShiftLab: View {
    private enum Mode: String, Hashable {
        case counter
        case shift
    }

    private struct Slot {
        let clk: Int
        var din: Int
        let q: Int
    }

    private struct SimState {
        var mode: Mode
        var q: Int
        var clk: Int
        var din: Int
        var hist: [Slot]
        var wrapped: Bool
    }

    /// Half periods on screen: 16 clock cycles, one full lap of the 4-bit counter.
    private static let window = 32
    /// Centre x of FF0 ... FF3: bit 0 on the right, the way a binary number is written.
    private static let ffX: [CGFloat] = [236, 172, 108, 44]

    private static func start(_ mode: Mode) -> SimState {
        SimState(mode: mode, q: 0, clk: 0, din: 1, hist: [], wrapped: false)
    }

    private static func half(_ s: SimState) -> SimState {
        var next = s
        func push(_ slot: Slot) {
            next.hist = Array((s.hist + [slot]).suffix(window))
        }
        if s.clk == 1 {
            next.clk = 0
            push(Slot(clk: 0, din: s.din, q: s.q))
            return next
        }
        let q = s.mode == .counter ? ((s.q + 1) & 15) : (((s.q << 1) | s.din) & 15)
        next.clk = 1
        next.q = q
        next.wrapped = (s.mode == .counter && q == 0)
        push(Slot(clk: 1, din: s.din, q: q))
        return next
    }

    private static let initialSimState: SimState = {
        var s = start(.counter)
        for _ in 0..<10 {
            s = half(s)
        }
        return s
    }()

    @State private var sim: SimState = initialSimState
    @State private var hz: Double = 2
    @State private var playing: Bool = true
    @State private var phase: Double = 0
    @State private var lastTick: Date? = nil

    private let ticker = Timer.publish(every: 1.0 / 60.0, on: .main, in: .common).autoconnect()

    private static func bin4(_ n: Int) -> String {
        let s = String(n, radix: 2)
        return s.count >= 4 ? s : String(repeating: "0", count: 4 - s.count) + s
    }

    private func bit(_ i: Int) -> Int {
        (sim.q >> i) & 1
    }

    private func row(_ pick: (Slot) -> Int, rest: Int) -> [TimingLevel] {
        (0..<Self.window).map { i in
            let v = i < sim.hist.count ? pick(sim.hist[i]) : rest
            return v == 1 ? .high : .low
        }
    }

    private func setDin(_ value: Int) {
        guard value != sim.din else { return }
        var hist = sim.hist
        if let lastIdx = hist.indices.last, hist[lastIdx].clk == 0 {
            hist[lastIdx].din = value
        }
        sim.din = value
        sim.hist = hist
    }

    private func stepOnce() {
        let base = sim.clk == 1 ? Self.half(sim) : sim
        sim = Self.half(Self.half(base))
    }

    private func schematicElements(counter: Bool) -> [SchematicElement] {
        var els: [SchematicElement] = []
        let redGlow = LabTheme.Glow.red.color

        for (i, x) in Self.ffX.enumerated() {
            let b = bit(i)
            let on = b == 1

            els.append(.label(x: x, y: 12, text: "Q\(i)", muted: true))
            els.append(
                .wire(
                    points: [CGPoint(x: x, y: 40), CGPoint(x: x, y: 56)],
                    color: on ? LabTheme.Trace.voltage : nil,
                    width: on ? 2.25 : 1.75
                )
            )
            if on {
                els.append(.circleShape(x: x, y: 30, r: 15, fill: redGlow.opacity(0.22), stroke: nil))
            }
            els.append(
                .circleShape(
                    x: x,
                    y: 30,
                    r: 10,
                    fill: on ? redGlow : LabTheme.background,
                    stroke: on ? redGlow : LabTheme.foreground,
                    lineWidth: 1.5
                )
            )
            els.append(
                .label(
                    x: x,
                    y: 34.5,
                    text: "\(b)",
                    color: on ? LabTheme.background : nil,
                    bold: true,
                    muted: !on
                )
            )
            els.append(
                .box(
                    x: x - 21,
                    y: 56,
                    w: 42,
                    h: 40,
                    cornerRadius: 3,
                    fill: LabTheme.background,
                    stroke: LabTheme.foreground,
                    lineWidth: 1.75
                )
            )
            els.append(.label(x: x, y: counter ? 73 : 80.5, text: "FF\(i)"))
            if counter {
                els.append(.label(x: x, y: 89, text: "÷2", muted: true))
            }
            if i < 3 {
                els.append(
                    .arrow(
                        from: CGPoint(x: x - 21, y: 76),
                        to: CGPoint(x: Self.ffX[i + 1] + 21, y: 76),
                        color: on ? LabTheme.Trace.voltage : nil
                    )
                )
            }
        }

        let rightActive = (counter ? sim.clk : sim.din) == 1
        els.append(
            .arrow(
                from: CGPoint(x: 292, y: 76),
                to: CGPoint(x: 257, y: 76),
                color: rightActive ? LabTheme.Trace.voltage : nil
            )
        )
        els.append(
            .label(
                x: 296,
                y: 66,
                text: counter ? "CLK" : "DIN",
                anchor: .end,
                color: rightActive ? LabTheme.Trace.voltage : nil,
                muted: true
            )
        )

        if !counter {
            let clkOn = sim.clk == 1
            els.append(
                .wire(
                    points: [CGPoint(x: 292, y: 116), CGPoint(x: 44, y: 116), CGPoint(x: 44, y: 96)],
                    color: clkOn ? LabTheme.Trace.voltage : nil,
                    width: clkOn ? 2.25 : 1.75
                )
            )
            for x in [CGFloat(236), CGFloat(172), CGFloat(108)] {
                els.append(
                    .wire(
                        points: [CGPoint(x: x, y: 116), CGPoint(x: x, y: 96)],
                        color: clkOn ? LabTheme.Trace.voltage : nil,
                        width: clkOn ? 2.25 : 1.75
                    )
                )
                els.append(.junction(x: x, y: 116, color: clkOn ? LabTheme.Trace.voltage : nil))
            }
            els.append(
                .label(
                    x: 296,
                    y: 110,
                    text: "CLK",
                    anchor: .end,
                    color: clkOn ? LabTheme.Trace.voltage : nil,
                    muted: true
                )
            )
        }

        return els
    }

    private func timingSignals(counter: Bool) -> [TimingSignal] {
        var signals: [TimingSignal] = [
            TimingSignal(label: "CLK", values: row(\.clk, rest: sim.clk), color: LabTheme.Trace.ref)
        ]
        if !counter {
            signals.append(TimingSignal(label: "DIN", values: row(\.din, rest: sim.din), color: LabTheme.Trace.second))
        }
        for i in 0..<4 {
            signals.append(
                TimingSignal(
                    label: "Q\(i)",
                    values: row({ ($0.q >> i) & 1 }, rest: bit(i))
                )
            )
        }
        return signals
    }

    var body: some View {
        let counter = sim.mode == .counter

        let noteText: String
        if counter {
            if sim.wrapped {
                noteText = "数到 15（1111）之后再来一拍，4 位装不下 16，回到 0 重新数。"
            } else {
                noteText = "每来一个时钟上升沿，计数值加 1。看时序图：Q0 的频率是时钟的一半，Q1 又是 Q0 的一半，每一级都是一个二分频器。"
            }
        } else {
            noteText = "每来一个时钟上升沿，4 位一起往高位挪一格，DIN 的值进入 Q0。连续送 4 拍，串行送来的 4 位就并排出现在 Q3–Q0 上。"
        }

        return LabCard(
            title: "计数器和移位寄存器",
            hint: "时钟在自动走，右上角可以暂停，然后点「走一拍」手动送时钟。切到移位寄存器，拨动 DIN，看数据一位一位移进去。",
            onReset: {
                sim = Self.initialSimState
                hz = 2
                phase = 0
                lastTick = nil
            },
            isPlaying: playing,
            onTogglePlay: {
                playing.toggle()
                lastTick = nil
            }
        ) {
            LabStage {
                VStack(spacing: 12) {
                    VStack(spacing: 4) {
                        SchematicCanvas(
                            width: 300,
                            height: 128,
                            elements: schematicElements(counter: counter)
                        )
                        .accessibilityLabel(counter ? "4 位计数器，当前计数值 \(sim.q)" : "4 位移位寄存器，Q3 到 Q0 是 \(Self.bin4(sim.q))")

                        Text(counter ? "时钟只送给 FF0；每一级的输出再去当下一级的时钟，每级把频率除以 2。" : "4 个触发器共用一个时钟；每一级的 Q 接到下一级的 D。")
                            .font(.caption)
                            .foregroundStyle(LabTheme.mutedForeground)
                            .multilineTextAlignment(.center)
                    }

                    LabTimingView(
                        signals: timingSignals(counter: counter),
                        cursor: Double(sim.hist.count),
                        minSlot: 6
                    )
                    .accessibilityLabel(counter ? "时序图：时钟和 Q0 到 Q3，每一路的频率是上一路的一半" : "时序图：时钟、串行输入 DIN 和 Q0 到 Q3")
                }
            }

            LabControls {
                LabSegmented(
                    "4 个触发器怎么连",
                    selection: Binding(
                        get: { sim.mode },
                        set: { newMode in
                            if newMode != sim.mode {
                                sim = Self.start(newMode)
                                phase = 0
                            }
                        }
                    ),
                    options: [
                        (.counter, "计数器"),
                        (.shift, "移位寄存器"),
                    ]
                )

                LabSlider(label: "时钟频率", value: $hz, min: 0.5, max: 8, step: 0.5, unit: "Hz")

                VStack(alignment: .leading, spacing: 6) {
                    Text("手动时钟")
                        .font(.caption)
                        .foregroundStyle(LabTheme.mutedForeground)
                    Button {
                        stepOnce()
                    } label: {
                        Text("走一拍")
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

                if !counter {
                    VStack(alignment: .leading, spacing: 2) {
                        LabToggle(
                            label: "串行输入 DIN",
                            isOn: Binding(
                                get: { sim.din == 1 },
                                set: { setDin($0 ? 1 : 0) }
                            )
                        )
                        Text("下一个时钟沿移进 Q0 的那一位")
                            .font(.caption)
                            .foregroundStyle(LabTheme.mutedForeground)
                    }
                }
            }

            if counter {
                LabReadouts {
                    LabReadout(
                        label: "计数值",
                        value: "\(sim.q)",
                        color: LabTheme.Trace.voltage,
                        sub: "\(Self.bin4(sim.q))₂ · 0x\(String(sim.q, radix: 16, uppercase: true))"
                    )
                    LabReadout(
                        label: "Q0 的频率",
                        value: "\(SIFormat.sig(hz / 2.0)) Hz",
                        sub: "时钟 ÷ 2"
                    )
                    LabReadout(
                        label: "Q3 的频率",
                        value: "\(SIFormat.sig(hz / 16.0)) Hz",
                        sub: "时钟 ÷ 16"
                    )
                }
            } else {
                LabReadouts {
                    LabReadout(
                        label: "并行输出 Q3 Q2 Q1 Q0",
                        value: Self.bin4(sim.q),
                        color: LabTheme.Trace.voltage
                    )
                    LabReadout(
                        label: "串行输入 DIN",
                        value: "\(sim.din)",
                        color: LabTheme.Trace.second
                    )
                }
            }

            LabNote(text: noteText)
        }
        .onReceive(ticker) { tickDate in
            guard playing else {
                lastTick = nil
                return
            }
            guard let prev = lastTick else {
                lastTick = tickDate
                return
            }
            let dt = min(0.05, max(0, tickDate.timeIntervalSince(prev)))
            lastTick = tickDate
            phase += dt * hz * 2.0
            if phase >= 1.0 {
                phase = min(phase - 1.0, 1.0)
                sim = Self.half(sim)
            }
        }
    }
}
