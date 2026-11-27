import SwiftUI

/// Series RLC driven by a 1 V source: the voltage across R (∝ current) against frequency, with f0, Q and the −3 dB bandwidth.
struct ResonanceLab: View {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var l: Double = 1e-3
    @State private var c: Double = 10e-9
    @State private var r: Double = 33

    private let fMin: Double = 1e3
    private let fMax: Double = 1e6

    private func buildCurve(l: Double, c: Double, r: Double, f0: Double, q: Double) -> [(Double, Double)] {
        let h: (Double) -> Double = { f in
            r / hypot(r, CircuitMath.tau * f * l - 1.0 / (CircuitMath.tau * f * c))
        }
        var fs = CircuitMath.logspace(fMin, fMax, 300)
        // a high-Q peak is narrower than one pixel: add points that close in on f0 geometrically so it is never skipped
        for k in 0...120 {
            let d = (0.05 * pow(1.08, Double(k))) / (2.0 * q)
            fs.append(f0 * (1.0 + d))
            if d < 1.0 {
                fs.append(f0 * (1.0 - d))
            }
        }
        fs.append(f0)
        return fs
            .filter { $0 >= fMin && $0 <= fMax }
            .sorted()
            .map { ($0, h($0)) }
    }

    var body: some View {
        let f0 = 1.0 / (CircuitMath.tau * sqrt(l * c))
        let q = sqrt(l / c) / r
        let bw = f0 / q
        // the two frequencies where the response is 1/√2: f0·(√(1 + 1/4Q²) ∓ 1/2Q)
        let half = 1.0 / (2.0 * q)
        let f1 = f0 * (hypot(1.0, half) - half)
        let f2 = f0 * (hypot(1.0, half) + half)
        let curve = buildCurve(l: l, c: c, r: r, f0: f0, q: q)

        let qText = SIFormat.sig(q, digits: 3)
        let tone: LabNoteTone
        let note: String
        if q < 0.5 {
            tone = .warn
            note = "Q 只有 \(qText)：电阻太大，能量刚开始在电感和电容之间来回，就被电阻耗掉了。曲线只剩一个平缓的鼓包，已经挑不出某一个频率。"
        } else if q >= 50 {
            tone = .warn
            note = "Q = \(qText)：峰尖得像一根针，只放行 f₀ 附近 \(SIFormat.formatSI(bw, unit: "Hz")) 宽的频率。代价是谐振时电感、电容两端的电压各是输入的 Q 倍：1 V 的信号源会在电容上产生 \(SIFormat.formatSI(q, unit: "V"))。"
        } else {
            tone = .neutral
            note = "谐振频率 \(SIFormat.formatSI(f0, unit: "Hz"))，Q = \(qText)：输出掉到峰值 0.707 倍的两个频率相距 \(SIFormat.formatSI(bw, unit: "Hz"))。减小 R，峰变尖；增大 R，峰变宽。"
        }

        let schematic = SchematicCanvas(width: 280, height: 185) {
            SchematicElement.wire(points: [CGPoint(x: 40, y: 80), CGPoint(x: 40, y: 50), CGPoint(x: 70, y: 50)])
            SchematicElement.wire(points: [CGPoint(x: 130, y: 50), CGPoint(x: 150, y: 50)])
            SchematicElement.wire(points: [CGPoint(x: 210, y: 50), CGPoint(x: 250, y: 50), CGPoint(x: 250, y: 80)])
            SchematicElement.wire(points: [CGPoint(x: 250, y: 140), CGPoint(x: 250, y: 170), CGPoint(x: 40, y: 170), CGPoint(x: 40, y: 140)])
            SchematicElement.source(x: 40, y: 110, rot: .r90, kind: .ac, label: "信号源", value: "峰值 1 V")
            SchematicElement.inductor(x: 100, y: 50, label: "L", value: SIFormat.formatSI(l, unit: "H"))
            SchematicElement.capacitor(x: 180, y: 50, label: "C", value: SIFormat.formatSI(c, unit: "F"))
            SchematicElement.resistor(x: 250, y: 110, rot: .r90, label: "R", value: SIFormat.formatSI(r, unit: "Ω"), labelSide: .left)
        }
        .accessibilityLabel("信号源、电感、电容、电阻串成一个回路")

        let invSqrt2 = 1.0 / sqrt(2.0)
        let plot = LabPlotView(
            x: PlotAxis(min: fMin, max: fMax, label: "频率 (Hz)", log: true),
            y: PlotAxis(min: 0, max: 1.25, label: "R 上的电压 ÷ 输入电压", ticks: [0, 0.25, 0.5, 0.75, 1]),
            series: [
                PlotSeries(points: curve, label: "R 上的电压（和回路电流成正比）", color: LabTheme.Trace.voltage),
                PlotSeries(
                    points: [(f1, invSqrt2), (f2, invSqrt2)],
                    label: "−3 dB 带宽 \(SIFormat.formatSI(bw, unit: "Hz"))",
                    color: LabTheme.Trace.second,
                    width: 3
                )
            ],
            markers: [
                PlotMarker(x: f1, y: invSqrt2, color: LabTheme.Trace.second),
                PlotMarker(x: f2, y: invSqrt2, color: LabTheme.Trace.second)
            ],
            lines: [
                PlotRefLine(x: f0, label: "f₀ \(SIFormat.formatSI(f0, unit: "Hz"))")
            ],
            height: 250
        )

        return LabCard(
            title: "串联 RLC 谐振",
            hint: "改 L 或 C，峰会左右移动；改 R，峰的位置不动，但会变尖或变宽。峰上那段粗横线是 −3 dB 带宽。",
            onReset: {
                l = 1e-3
                c = 10e-9
                r = 33
            }
        ) {
            LabStage {
                if horizontalSizeClass == .regular {
                    HStack(alignment: .center, spacing: 20) {
                        schematic.frame(width: 280)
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
                LabSlider(label: "电感 L", value: $l, min: 100e-6, max: 10e-3, unit: "H", log: true, snap: .e12)
                LabSlider(label: "电容 C", value: $c, min: 1e-9, max: 1e-6, unit: "F", log: true, snap: .e12)
                LabSlider(label: "电阻 R", value: $r, min: 1, max: 1000, unit: "Ω", log: true, snap: .e12)
            }
            LabReadouts {
                LabReadout(label: "谐振频率 f₀", value: SIFormat.formatSI(f0, unit: "Hz"), sub: "1/(2π√(LC))")
                LabReadout(label: "Q 值", value: qText, sub: "√(L/C)/R")
                LabReadout(label: "带宽", value: SIFormat.formatSI(bw, unit: "Hz"), color: LabTheme.Trace.second, sub: "f₀ / Q")
                LabReadout(label: "谐振时 C 上的电压", value: SIFormat.formatSI(q, unit: "V"), sub: "输入 1 V 的 Q 倍")
            }
            LabNote(tone: tone, text: note)
        }
    }
}
