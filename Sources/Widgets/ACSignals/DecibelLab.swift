import SwiftUI

private enum RatioKind: String, Hashable {
    case voltage, power
}

/// Ratio ↔ decibels, for voltage ratios (20·log) and power ratios (10·log). The two sliders are the same position on two scales.
struct DecibelLab: View {
    @State private var kind: RatioKind = .voltage
    @State private var ratio: Double = 2

    private let rMin: Double = 0.001
    private let rMax: Double = 1000

    private static let landmarks: [(Double, String)] = [
        (0, "0 dB 就是 1 倍：没有放大，也没有衰减。"),
        (3, "+3 dB：功率翻倍，电压是 1.41 倍。"),
        (-3, "−3 dB：功率减半，电压剩 0.707 倍。RC 滤波器的截止频率就定义在这一点。"),
        (6, "+6 dB：电压翻倍，功率是 4 倍。"),
        (-6, "−6 dB：电压减半，功率剩 1/4。"),
        (10, "+10 dB：功率 10 倍，电压约 3.16 倍。"),
        (-10, "−10 dB：功率剩 1/10，电压约 0.316 倍。"),
        (20, "+20 dB：电压 10 倍，功率 100 倍。"),
        (-20, "−20 dB：电压剩 1/10，功率剩 1/100。"),
        (40, "+40 dB：电压 100 倍，功率 1 万倍。"),
        (-40, "−40 dB：电压剩 1/100，功率剩 1 万分之一。"),
        (60, "+60 dB：电压 1000 倍，功率 100 万倍。"),
        (-60, "−60 dB：电压剩 1/1000，功率剩 100 万分之一。")
    ]

    /// "2 倍", "0.707 倍", "1/1000": small ratios read better as fractions.
    private func times(_ x: Double) -> String {
        x >= 0.1 ? "\(SIFormat.sig(x, digits: 3)) 倍" : "1/\(SIFormat.sig(1.0 / x, digits: 3))"
    }

    /// "+6.0 dB" / "−3.0 dB" / "0.0 dB".
    private func signedDb(_ db: Double) -> String {
        let rounded = (db * 10.0).rounded() / 10.0
        let v = rounded == 0 ? 0.0 : rounded
        return "\(v > 0 ? "+" : "")\(SIFormat.fixed(v, decimals: 1)) dB"
    }

    var body: some View {
        let k: Double = kind == .voltage ? 20.0 : 10.0
        let db = k * log10(ratio)
        // the same dB figure, read as a voltage ratio and as a power ratio (power ∝ voltage²)
        let vRatio = kind == .voltage ? ratio : sqrt(ratio)
        let pRatio = kind == .voltage ? ratio * ratio : ratio

        let landmark = Self.landmarks.first { abs(db - $0.0) < 0.25 }
        let note = landmark?.1
            ?? "\(signedDb(db))：电压是原来的 \(times(vRatio))，功率是原来的 \(times(pRatio))。\(db > 0 ? "正的 dB 表示放大。" : "负的 dB 表示衰减。")"

        let dbBinding = Binding<Double>(
            get: { db },
            set: { v in
                let raw = pow(10.0, v / k)
                let rounded = Double(String(format: "%.4g", raw)) ?? raw
                ratio = CircuitMath.clamp(rounded, min: rMin, max: rMax)
            }
        )

        LabCard(
            title: "倍数和分贝互相换算",
            hint: "两个滑块是同一个位置的两种刻度：上面按倍数（对数刻度），下面按 dB（均匀刻度）。再切换电压比和功率比，看同样的倍数对应多少 dB。",
            onReset: {
                kind = .voltage
                ratio = 2
            }
        ) {
            LabStage {
                LabPlotView(
                    x: PlotAxis(
                        min: rMin,
                        max: rMax,
                        label: "倍数",
                        log: true,
                        ticks: [0.01, 1, 100],
                        format: { v in "×\(SIFormat.sig(v, digits: 3))" }
                    ),
                    y: PlotAxis(
                        min: -60,
                        max: 60,
                        label: "分贝 (dB)",
                        ticks: [-60, -40, -20, 0, 20, 40, 60]
                    ),
                    series: [
                        PlotSeries(
                            fn: { x in 20.0 * log10(x) },
                            label: "电压比：20·lg(倍数)",
                            color: LabTheme.Trace.voltage,
                            dashed: kind != .voltage,
                            width: kind == .voltage ? 2.5 : 1.5
                        ),
                        PlotSeries(
                            fn: { x in 10.0 * log10(x) },
                            label: "功率比：10·lg(倍数)",
                            color: LabTheme.Trace.power,
                            dashed: kind != .power,
                            width: kind == .power ? 2.5 : 1.5
                        )
                    ],
                    markers: [
                        PlotMarker(x: ratio, y: db, color: kind == .voltage ? LabTheme.Trace.voltage : LabTheme.Trace.power)
                    ],
                    lines: [
                        PlotRefLine(x: ratio),
                        PlotRefLine(y: db)
                    ],
                    height: 240
                )
            }
            LabControls {
                LabSegmented("这个倍数指的是", selection: $kind, options: [
                    (.voltage, "电压比"),
                    (.power, "功率比")
                ])
                LabSlider(
                    label: "倍数",
                    value: $ratio,
                    min: rMin,
                    max: rMax,
                    format: { v in "× \(SIFormat.sig(v, digits: 3))" },
                    log: true
                )
                LabSlider(
                    label: "分贝",
                    value: dbBinding,
                    min: -3 * k,
                    max: 3 * k,
                    step: 0.5,
                    format: signedDb
                )
            }
            LabReadouts {
                LabReadout(
                    label: "分贝值",
                    value: signedDb(db),
                    sub: "\(Int(k)) lg \(SIFormat.sig(ratio, digits: 3))"
                )
                LabReadout(
                    label: "相当于电压",
                    value: times(vRatio),
                    color: LabTheme.Trace.voltage
                )
                LabReadout(
                    label: "相当于功率",
                    value: times(pRatio),
                    color: LabTheme.Trace.power
                )
            }
            LabNote(text: note)
        }
    }
}
