import SwiftUI

/// Inverting / non-inverting / follower: gain set by two resistors, output clipped at the supply rails.
/// Mirrors `ohmwork/src/widgets/analog/OpampGainLab.tsx`.
struct OpampGainLab: View {
    private static let rail: Double = 5 // ±5 V supply, output swings rail to rail
    private static let windowMs: Double = 2 // ms: two periods of a 1 kHz sine
    private static let samples: Int = 400

    private enum Mode: String, Hashable {
        case inv, non, fol
    }

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @State private var mode: Mode = .inv
    @State private var rf: Double = 47e3
    @State private var rin: Double = 10e3
    @State private var amp: Double = 0.5

    var body: some View {
        let gain: Double = {
            switch mode {
            case .inv: return -rf / rin
            case .non: return 1.0 + rf / rin
            case .fol: return 1.0
            }
        }()
        let ideal = abs(gain) * amp
        let clipping = ideal > Self.rail + 1e-9
        let peak = min(ideal, Self.rail)

        var inputPts: [(Double, Double)] = []
        var wantedPts: [(Double, Double)] = []
        var outputPts: [(Double, Double)] = []
        inputPts.reserveCapacity(Self.samples + 1)
        wantedPts.reserveCapacity(Self.samples + 1)
        outputPts.reserveCapacity(Self.samples + 1)

        for k in 0...Self.samples {
            let t = (Self.windowMs * Double(k)) / Double(Self.samples)
            let vi = amp * sin(CircuitMath.tau * t)
            inputPts.append((t, vi))
            wantedPts.append((t, gain * vi))
            outputPts.append((t, CircuitMath.clamp(gain * vi, min: -Self.rail, max: Self.rail)))
        }

        let rfText = SIFormat.formatSI(rf, unit: "Ω")
        let rinText = SIFormat.formatSI(rin, unit: "Ω")

        let tone: LabNoteTone
        let note: String
        if clipping {
            tone = .bad
            note = "输出本该摆到 ±\(SIFormat.formatSI(ideal, unit: "V"))，可电源只有 ±5 V：超出的部分被削平了（削顶失真）。减小输入幅度，或者把增益调低。"
        } else if mode == .inv {
            tone = .neutral
            if rf < rin {
                note = "增益 = −Rf / Rin = \(SIFormat.sig(gain))：Rf 比 Rin 小，输出比输入还小。反相放大器也能当衰减器用。"
            } else {
                note = "增益 = −Rf / Rin = −\(rfText) / \(rinText) = \(SIFormat.sig(gain))：输出是输入的 \(SIFormat.sig(-gain)) 倍，而且上下颠倒。"
            }
        } else if mode == .non {
            tone = .neutral
            note = "增益 = 1 + Rf / Rin = 1 + \(rfText) / \(rinText) = \(SIFormat.sig(gain))：输出和输入同相，增益最小也是 1。"
        } else {
            tone = .neutral
            note = "输出原样跟着输入走：增益是 1，不放大电压，只负责替信号源出电流。Rf 和 Rin 在这个电路里用不上。"
        }

        let schematic = SchematicCanvas(width: 300, height: 170) {
            SchematicElement.opAmp(x: 180, y: 110)
            SchematicElement.wire(points: [CGPoint(x: 224, y: 110), CGPoint(x: 256, y: 110)])
            SchematicElement.junction(x: 234, y: 110)
            SchematicElement.port(x: 256, y: 110, label: "Vout", color: LabTheme.Trace.voltage)

            if mode == .fol {
                SchematicElement.wire(points: [
                    CGPoint(x: 140, y: 96),
                    CGPoint(x: 130, y: 96),
                    CGPoint(x: 130, y: 50),
                    CGPoint(x: 234, y: 50),
                    CGPoint(x: 234, y: 110),
                ])
            } else {
                SchematicElement.wire(points: [CGPoint(x: 120, y: 96), CGPoint(x: 140, y: 96)])
                SchematicElement.wire(points: [CGPoint(x: 130, y: 96), CGPoint(x: 130, y: 50), CGPoint(x: 150, y: 50)])
                SchematicElement.wire(points: [CGPoint(x: 210, y: 50), CGPoint(x: 234, y: 50), CGPoint(x: 234, y: 110)])
                SchematicElement.junction(x: 130, y: 96)
                SchematicElement.resistor(x: 180, y: 50, label: "Rf", value: rfText)
                SchematicElement.resistor(x: 90, y: 96, label: "Rin", value: rinText)
            }

            if mode == .inv {
                SchematicElement.wire(points: [CGPoint(x: 40, y: 96), CGPoint(x: 60, y: 96)])
                SchematicElement.port(x: 40, y: 96, label: "Vin", side: .top, color: LabTheme.Trace.second)
                SchematicElement.wire(points: [CGPoint(x: 140, y: 124), CGPoint(x: 110, y: 124), CGPoint(x: 110, y: 134)])
                SchematicElement.ground(x: 110, y: 134)
                SchematicElement.label(x: 138, y: 116, text: "虚地", anchor: .end, muted: true)
            } else {
                SchematicElement.wire(points: [CGPoint(x: 100, y: 124), CGPoint(x: 140, y: 124)])
                SchematicElement.port(x: 100, y: 124, label: "Vin", side: .left, color: LabTheme.Trace.second)
            }

            if mode == .non {
                SchematicElement.wire(points: [CGPoint(x: 60, y: 96), CGPoint(x: 40, y: 96), CGPoint(x: 40, y: 106)])
                SchematicElement.ground(x: 40, y: 106)
            }
        }
        .accessibilityLabel(mode == .inv ? "反相放大电路" : mode == .non ? "同相放大电路" : "电压跟随器")

        var plotSeries: [PlotSeries] = [
            PlotSeries(points: inputPts, label: "输入 Vin", color: LabTheme.Trace.second, dashed: true),
            PlotSeries(points: outputPts, label: "输出 Vout", color: LabTheme.Trace.voltage),
        ]
        if clipping {
            plotSeries.append(
                PlotSeries(points: wantedPts, label: "本该有的输出", color: LabTheme.Trace.voltage, dashed: true, width: 1.25)
            )
        }
        plotSeries.append(
            PlotSeries(
                points: [(0, Self.rail), (Self.windowMs, Self.rail)],
                label: "电源轨 ±5 V",
                color: LabTheme.Trace.ref,
                dashed: true,
                width: 1.25
            )
        )
        plotSeries.append(
            PlotSeries(
                points: [(0, -Self.rail), (Self.windowMs, -Self.rail)],
                color: LabTheme.Trace.ref,
                dashed: true,
                width: 1.25
            )
        )

        let plot = LabPlotView(
            x: PlotAxis(min: 0, max: Self.windowMs, label: "时间 (ms)"),
            y: PlotAxis(min: -7.5, max: 7.5, label: "电压 (V)", ticks: [-5, -2.5, 0, 2.5, 5]),
            series: plotSeries,
            height: 230
        )

        return LabCard(
            title: "运放放大电路实验台",
            hint: "切换电路，调 Rf 和 Rin 改变增益；再把输入幅度加大，直到输出撞上电源轨。",
            onReset: {
                mode = .inv
                rf = 47e3
                rin = 10e3
                amp = 0.5
            }
        ) {
            LabStage {
                if horizontalSizeClass == .regular {
                    HStack(alignment: .center, spacing: 20) {
                        schematic.frame(width: 300)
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
                LabSegmented(
                    "电路",
                    selection: $mode,
                    options: [
                        (.inv, "反相"),
                        (.non, "同相"),
                        (.fol, "跟随"),
                    ]
                )
                LabSlider(
                    label: "输入幅度（峰值）",
                    value: $amp,
                    min: 0.1,
                    max: 3,
                    step: 0.1,
                    unit: "V",
                    color: LabTheme.Trace.second
                )
                LabSlider(
                    label: "反馈电阻 Rf",
                    value: $rf,
                    min: 1e3,
                    max: 1e6,
                    unit: "Ω",
                    log: true,
                    snap: .e12,
                    disabled: mode == .fol
                )
                LabSlider(
                    label: "输入电阻 Rin",
                    value: $rin,
                    min: 1e3,
                    max: 100e3,
                    unit: "Ω",
                    log: true,
                    snap: .e12,
                    disabled: mode == .fol
                )
            }

            LabReadouts {
                LabReadout(
                    label: "电压增益",
                    value: "\(SIFormat.sig(gain)) 倍",
                    sub: "\(SIFormat.fixed(CircuitMath.dbV(abs(gain)), decimals: 1)) dB\(gain < 0 ? "，反相" : "")"
                )
                LabReadout(
                    label: "输出峰值",
                    value: SIFormat.formatSI(peak, unit: "V"),
                    color: LabTheme.Trace.voltage,
                    sub: clipping ? "本该 \(SIFormat.formatSI(ideal, unit: "V"))" : nil
                )
                LabReadout(
                    label: "输入阻抗",
                    value: mode == .inv ? rinText : "极高",
                    sub: mode == .inv ? "信号源要推动 Rin" : "信号直接进同相端"
                )
            }

            LabNote(tone: tone, text: note)
        }
    }
}
