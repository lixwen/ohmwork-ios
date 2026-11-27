import SwiftUI

/// An op-amp with no feedback: Vout = A·(V+ − V−), clipped at the rails.
/// With A ≈ 100 000 that is a comparator.
/// Mirrors `ohmwork/src/widgets/analog/ComparatorLab.tsx`.
struct ComparatorLab: View {
    private static let rail: Double = 5     // supply rails are ±5 V; the output cannot go past them
    private static let amp: Double = 3      // input sine amplitude, volts
    private static let periodMs: Double = 20 // ms (50 Hz)
    private static let windowMs: Double = 40 // ms shown: two periods
    private static let samples: Int = 800

    private enum Feed: String, Hashable {
        case plus, minus
    }

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @State private var vref: Double = 1
    @State private var gain: Double = 100_000
    @State private var feed: Feed = .plus

    private static func vin(_ t: Double) -> Double {
        amp * sin((CircuitMath.tau * t) / periodMs)
    }

    private func gainText(_ a: Double) -> String {
        a >= 10_000 ? "\(SIFormat.sig(a / 10_000)) 万倍" : "\(SIFormat.sig(a)) 倍"
    }

    var body: some View {
        var outputPts: [(Double, Double)] = []
        outputPts.reserveCapacity(Self.samples + 1)
        for k in 0...Self.samples {
            let t = (Self.windowMs * Double(k)) / Double(Self.samples)
            let diff = feed == .plus ? (Self.vin(t) - vref) : (vref - Self.vin(t))
            outputPts.append((t, CircuitMath.clamp(gain * diff, min: -Self.rail, max: Self.rail)))
        }

        // share of the time the signal is above the reference
        let above: Double = vref >= Self.amp ? 0 : (vref <= -Self.amp ? 1 : 0.5 - asin(vref / Self.amp) / .pi)
        let positive = feed == .plus ? above : 1.0 - above
        let stuck = above == 0 || above == 1
        let linear = Self.rail / gain

        let tone: LabNoteTone
        let note: String
        if gain < 1000 {
            tone = .warn
            note = "开环增益只有 \(gainText(gain))：输入差要到 ±\(SIFormat.formatSI(linear, unit: "V")) 输出才顶到电源轨，波形还带着输入的形状。真实运放的增益在 10 万倍上下，这段过渡窄到看不见。"
        } else if stuck {
            tone = .neutral
            note = "参考电压\(vref > 0 ? "高过了输入的最高点（+3 V）" : "低过了输入的最低点（−3 V）")：两个输入端谁高谁低从不改变，输出一直停在 \(positive == 1 ? "+5 V" : "−5 V")。"
        } else if feed == .plus {
            tone = .neutral
            note = "Vin 高于 \(SIFormat.fixed(vref, decimals: 1)) V 时，同相端（+）比反相端（−）高，输出跳到 +5 V；低于时掉到 −5 V。中间没有别的状态。"
        } else {
            tone = .neutral
            note = "信号换到了反相端（−）：Vin 高于 \(SIFormat.fixed(vref, decimals: 1)) V 时输出反而掉到 −5 V，低于时才是 +5 V。"
        }

        let schematic = SchematicCanvas(width: 262, height: 156) {
            SchematicElement.wire(points: [CGPoint(x: 24, y: 71), CGPoint(x: 94, y: 71)])
            SchematicElement.wire(points: [CGPoint(x: 24, y: 99), CGPoint(x: 94, y: 99)])
            SchematicElement.wire(points: [CGPoint(x: 178, y: 85), CGPoint(x: 214, y: 85)])
            SchematicElement.wire(points: [CGPoint(x: 134, y: 45), CGPoint(x: 134, y: 70)])
            SchematicElement.wire(points: [CGPoint(x: 134, y: 100), CGPoint(x: 134, y: 125)])
            SchematicElement.rail(x: 134, y: 45, label: "+5 V")
            SchematicElement.wire(points: [CGPoint(x: 126, y: 125), CGPoint(x: 142, y: 125)])
            SchematicElement.label(x: 134, y: 142, text: "−5 V")
            SchematicElement.opAmp(x: 134, y: 85, plusOnTop: feed == .plus)
            SchematicElement.port(x: 24, y: 71, color: LabTheme.Trace.voltage)
            SchematicElement.port(x: 24, y: 99)
            SchematicElement.port(x: 214, y: 85, label: "Vout", color: LabTheme.Trace.second)
            SchematicElement.label(x: 56, y: 62, text: "Vin", color: LabTheme.Trace.voltage)
            SchematicElement.label(x: 56, y: 118, text: "Vref = \(SIFormat.fixed(vref, decimals: 1)) V", muted: true)
        }
        .accessibilityLabel("没有反馈的运放：一个输入端接信号，另一个接参考电压")

        let plot = LabPlotView(
            x: PlotAxis(min: 0, max: Self.windowMs, label: "时间 (ms)"),
            y: PlotAxis(min: -6, max: 6, label: "电压 (V)", ticks: [-5, -2.5, 0, 2.5, 5]),
            series: [
                PlotSeries(fn: Self.vin, label: "输入 Vin", color: LabTheme.Trace.voltage),
                PlotSeries(fn: { _ in vref }, label: "参考 Vref", color: LabTheme.Trace.ref, dashed: true),
                PlotSeries(points: outputPts, label: "输出 Vout", color: LabTheme.Trace.second),
            ],
            height: 230
        )

        return LabCard(
            title: "开环运放当比较器",
            hint: "拖动参考电压，看输出在哪里翻转；再把开环增益调小，看它为什么不再像比较器。",
            onReset: {
                vref = 1
                gain = 100_000
                feed = .plus
            }
        ) {
            LabStage {
                if horizontalSizeClass == .regular {
                    HStack(alignment: .center, spacing: 20) {
                        schematic.frame(width: 262)
                        plot
                    }
                } else {
                    VStack(spacing: 14) {
                        schematic
                        plot
                    }
                }
            }

            LabControls {
                LabSlider(
                    label: "参考电压 Vref",
                    value: $vref,
                    min: -4,
                    max: 4,
                    step: 0.1,
                    format: { "\(SIFormat.fixed($0, decimals: 1)) V" }
                )
                LabSlider(
                    label: "开环增益 A",
                    value: $gain,
                    min: 1,
                    max: 1_000_000,
                    format: gainText,
                    log: true
                )
                LabSegmented(
                    "信号 Vin 接到",
                    selection: $feed,
                    options: [
                        (.plus, "同相端 +"),
                        (.minus, "反相端 −"),
                    ]
                )
            }

            LabReadouts {
                LabReadout(
                    label: "开环增益",
                    value: gainText(gain),
                    sub: "\(SIFormat.fixed(CircuitMath.dbV(gain), decimals: 0)) dB"
                )
                LabReadout(
                    label: "不饱和的输入差",
                    value: "±\(SIFormat.formatSI(linear, unit: "V"))",
                    sub: "超出就顶到电源轨"
                )
                LabReadout(
                    label: "输出为正的时间",
                    value: SIFormat.percent(positive),
                    color: LabTheme.Trace.second
                )
            }

            LabNote(tone: tone, text: note)
        }
    }
}
