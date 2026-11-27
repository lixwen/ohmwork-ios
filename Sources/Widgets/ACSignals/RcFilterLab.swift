import SwiftUI

private enum FilterKind: String, Hashable {
    case lp, hp
}

/// First-order RC low-pass / high-pass: the Bode plot with the input frequency on it, and what the output looks like in time.
struct RcFilterLab: View {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var kind: FilterKind = .lp
    @State private var r: Double = 1500
    @State private var c: Double = 100e-9
    @State private var freq: Double = 1000

    private let dbFloor: Double = -60
    private let samplesCount: Int = 400

    private func many(_ x: Double) -> String {
        x >= 1e4 ? "\(SIFormat.sig(x / 1e4, digits: 2)) 万倍" : "\(SIFormat.sig(x, digits: 2)) 倍"
    }

    /// |Vout / Vin| and the phase of Vout relative to Vin (degrees) for a first-order RC filter at f / fc = u.
    private func response(kind: FilterKind, u: Double) -> (gain: Double, phase: Double) {
        let gain = (kind == .lp ? 1.0 : u) / hypot(1.0, u)
        let phase = (kind == .lp ? -atan(u) : atan(1.0 / u)) * 180.0 / .pi
        return (gain, phase)
    }

    var body: some View {
        let fc = 1.0 / (CircuitMath.tau * r * c)
        let u = freq / fc
        let resp = response(kind: kind, u: u)
        let gain = resp.gain
        let phase = resp.phase
        let gainDb = CircuitMath.dbV(gain)
        let dbRaw = (gainDb * 10.0).rounded() / 10.0
        let dbShown = dbRaw == 0 ? 0.0 : dbRaw
        let phaseRaw = (phase * 10.0).rounded() / 10.0
        let phaseShown = phaseRaw == 0 ? 0.0 : phaseRaw

        let rad = phase * .pi / 180.0
        var vinPts: [(Double, Double)] = []
        var voutPts: [(Double, Double)] = []
        vinPts.reserveCapacity(samplesCount + 1)
        voutPts.reserveCapacity(samplesCount + 1)
        for k in 0...samplesCount {
            let x = (2.0 * Double(k)) / Double(samplesCount)
            vinPts.append((x, sin(CircuitMath.tau * x)))
            voutPts.append((x, gain * sin(CircuitMath.tau * x + rad)))
        }

        let hz = SIFormat.formatSI(freq, unit: "Hz")
        let fcText = SIFormat.formatSI(fc, unit: "Hz")
        let times = gain >= 0.001 ? "\(SIFormat.sig(gain, digits: 3)) 倍" : "不到 0.001 倍"
        let left = gain >= 0.001 ? "只剩输入的 \(SIFormat.sig(gain, digits: 3)) 倍" : "还不到输入的千分之一"
        let passed = gain > 0.9995 ? "输出和输入几乎一样大" : "输出是输入的 \(SIFormat.percent(gain, decimals: 1))"
        let lp = kind == .lp
        let into = lp ? u : 1.0 / u

        let tone: LabNoteTone
        let note: String
        if into <= 0.2 {
            tone = .good
            note = lp
                ? "\(hz) 远低于截止频率 \(fcText)：电容的容抗比电阻大得多，信号几乎原样通过，\(passed)。"
                : "\(hz) 远高于截止频率 \(fcText)：电容的容抗比电阻小得多，信号几乎原样通过，\(passed)。"
        } else if into < 5 {
            tone = .neutral
            note = "\(hz) 在截止频率 \(fcText) 附近：输出是输入的 \(times)（\(SIFormat.fixed(dbShown, decimals: 1)) dB），并且\(lp ? "滞后" : "超前") \(SIFormat.fixed(abs(phase), decimals: 0))°。正好在截止频率上时是 0.707 倍、45°。"
        } else {
            tone = .warn
            note = lp
                ? "\(hz) 是截止频率 \(fcText) 的 \(many(u))，输出\(left)。在这一段，频率每升高 10 倍，输出就缩小到 1/10（−20 dB）。"
                : "截止频率 \(fcText) 是 \(hz) 的 \(many(1.0 / u))，输出\(left)。在这一段，频率每降低 10 倍，输出就缩小到 1/10（−20 dB）。"
        }

        let rText = SIFormat.formatSI(r, unit: "Ω")
        let cText = SIFormat.formatSI(c, unit: "F")

        let schematic = SchematicCanvas(width: 270, height: 160) {
            SchematicElement.wire(points: [CGPoint(x: 30, y: 50), CGPoint(x: 70, y: 50)])
            SchematicElement.wire(points: [CGPoint(x: 130, y: 50), CGPoint(x: 230, y: 50)])
            SchematicElement.wire(points: [CGPoint(x: 170, y: 50), CGPoint(x: 170, y: 70)])
            if lp {
                SchematicElement.resistor(x: 100, y: 50, label: "R", value: rText)
                SchematicElement.capacitor(x: 170, y: 100, rot: .r90, label: "C", value: cText)
            } else {
                SchematicElement.capacitor(x: 100, y: 50, label: "C", value: cText)
                SchematicElement.resistor(x: 170, y: 100, rot: .r90, label: "R", value: rText)
            }
            SchematicElement.junction(x: 170, y: 50)
            SchematicElement.ground(x: 170, y: 130)
            SchematicElement.port(x: 30, y: 50, label: "Vin", side: .top)
            SchematicElement.port(x: 230, y: 50, label: "Vout", side: .top, color: LabTheme.Trace.voltage)
        }
        .accessibilityLabel(lp ? "RC 低通滤波器：电阻串在信号路径上，电容从输出接到地" : "RC 高通滤波器：电容串在信号路径上，电阻从输出接到地")

        let bodePlot = LabPlotView(
            x: PlotAxis(min: 10, max: 1e6, label: "频率 (Hz)", log: true),
            y: PlotAxis(min: dbFloor, max: 10, label: "增益 (dB)", ticks: [-60, -40, -20, 0]),
            series: [
                PlotSeries(fn: { f in CircuitMath.dbV(response(kind: kind, u: f / fc).gain) }, label: "输出 ÷ 输入", color: LabTheme.Trace.voltage)
            ],
            markers: [
                PlotMarker(x: fc, y: -3.01, color: LabTheme.Trace.ref),
                PlotMarker(x: freq, y: max(gainDb, dbFloor), color: LabTheme.Trace.voltage)
            ],
            lines: [
                PlotRefLine(x: fc, label: "fc \(fcText)")
            ],
            height: 230
        )

        return LabCard(
            title: "RC 滤波器实验台",
            hint: "拖动输入频率，看圆点沿着曲线走；再改 R 或 C，看截止频率 fc（竖虚线，曲线在这里降到 −3 dB）左右移动。",
            onReset: {
                kind = .lp
                r = 1500
                c = 100e-9
                freq = 1000
            }
        ) {
            LabStage {
                if horizontalSizeClass == .regular {
                    HStack(alignment: .center, spacing: 20) {
                        schematic.frame(width: 270)
                        bodePlot
                    }
                } else {
                    VStack(spacing: 14) {
                        schematic
                        bodePlot
                    }
                }
            }
            LabControls {
                LabSegmented("滤波器类型", selection: $kind, options: [
                    (.lp, "低通"),
                    (.hp, "高通")
                ])
                LabSlider(label: "输入频率 f", value: $freq, min: 10, max: 1e6, unit: "Hz", log: true, color: LabTheme.Trace.voltage)
                LabSlider(label: "电阻 R", value: $r, min: 100, max: 100e3, unit: "Ω", log: true, snap: .e12)
                LabSlider(label: "电容 C", value: $c, min: 1e-9, max: 10e-6, unit: "F", log: true, snap: .e12)
            }
            LabStage {
                LabPlotView(
                    x: PlotAxis(min: 0, max: 2, label: "时间 (输入信号的周期)", ticks: [0, 0.5, 1, 1.5, 2]),
                    y: PlotAxis(min: -1.2, max: 1.2, label: "电压 (V)", ticks: [-1, -0.5, 0, 0.5, 1]),
                    series: [
                        PlotSeries(points: vinPts, label: "输入 Vin，峰值 1 V", color: LabTheme.Trace.ref, dashed: true),
                        PlotSeries(points: voutPts, label: "输出 Vout，峰值 \(SIFormat.formatSI(gain, unit: "V"))", color: LabTheme.Trace.voltage)
                    ],
                    height: 200
                )
            }
            LabReadouts {
                LabReadout(label: "截止频率 fc", value: fcText, sub: "1/(2πRC)")
                LabReadout(label: "增益", value: times, color: LabTheme.Trace.voltage, sub: "\(SIFormat.fixed(dbShown, decimals: 1)) dB")
                LabReadout(
                    label: "相移",
                    value: "\(SIFormat.fixed(phaseShown, decimals: 1))°",
                    sub: phaseShown == 0 ? "几乎同步" : (phaseShown < 0 ? "输出滞后于输入" : "输出超前于输入")
                )
                LabReadout(label: "时间常数 RC", value: SIFormat.formatSI(r * c, unit: "s"))
            }
            LabNote(tone: tone, text: note)
        }
    }
}
