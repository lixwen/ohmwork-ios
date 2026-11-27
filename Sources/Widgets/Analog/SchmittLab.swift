import SwiftUI

/// A comparator with two thresholds: it flips high above the upper one and low below the lower one.
/// Mirrors `ohmwork/src/widgets/analog/SchmittLab.tsx`.
struct SchmittLab: View {
    private static let vcc: Double = 5
    private static let mid: Double = 2.5
    private static let swing: Double = 2   // the clean signal is a sine between 0.5 V and 4.5 V
    private static let windowMs: Double = 40 // ms: two periods
    private static let periodMs: Double = 20
    private static let samples: Int = 480
    private static let expected: Int = 4   // a clean signal crosses the middle four times in two periods

    /// One fixed stretch of white noise in −1…1 (same every render, so the picture holds still).
    private static let noiseTable: [Double] = {
        var seed: UInt32 = 20251124
        return (0...samples).map { _ in
            seed = seed &+ 0x6d2b79f5
            var x = (seed ^ (seed >> 15)) &* (1 | seed)
            x = (x &+ ((x ^ (x >> 7)) &* (61 | x))) ^ x
            let u = x ^ (x >> 14)
            return (Double(u) / 4294967296.0) * 2.0 - 1.0
        }
    }()

    @State private var hyst: Double = 0
    @State private var noise: Double = 0.3

    var body: some View {
        let upper = Self.mid + hyst / 2.0
        let lower = Self.mid - hyst / 2.0

        var inputPts: [(Double, Double)] = []
        var outputPts: [(Double, Double)] = []
        inputPts.reserveCapacity(Self.samples + 1)
        outputPts.reserveCapacity(Self.samples + 1)

        var high = false
        var flips = 0
        for k in 0...Self.samples {
            let t = (Self.windowMs * Double(k)) / Double(Self.samples)
            // starts at the bottom of the sine, so the output starts low
            let v = Self.mid - Self.swing * cos((CircuitMath.tau * t) / Self.periodMs) + noise * Self.noiseTable[k]
            if !high && v > upper {
                high = true
                flips += 1
            } else if high && v < lower {
                high = false
                flips += 1
            }
            inputPts.append((t, v))
            outputPts.append((t, high ? Self.vcc : 0))
        }

        let extra = flips - Self.expected
        let tone: LabNoteTone
        let note: String
        if extra > 0 {
            tone = .bad
            note = "输入在门限附近被噪声带着来回越线，输出跟着多翻了 \(extra) 次。单片机会把这些毛刺当成很多次按键或很多个脉冲。\(hyst == 0 ? "把迟滞加上去。" : "迟滞还不够宽，继续加。")"
        } else if hyst == 0 {
            tone = .neutral
            note = "输入很干净，一个门限也只翻转 4 次。把噪声加回来再看。"
        } else if hyst < 2 * noise {
            tone = .warn
            note = "这一段没有出错，但迟滞（\(SIFormat.formatSI(hyst, unit: "V"))）还小于噪声的峰峰值（\(SIFormat.formatSI(2 * noise, unit: "V"))），换一段噪声就可能误翻转。"
        } else {
            tone = .good
            note = "迟滞 \(SIFormat.formatSI(hyst, unit: "V")) 比噪声的峰峰值（\(SIFormat.formatSI(2 * noise, unit: "V"))）宽：越过上门限翻上去之后，要一路掉到下门限才会翻回来，噪声够不着。代价是翻转的时刻稍微晚一点。"
        }

        return LabCard(
            title: "施密特触发器：带迟滞的比较器",
            hint: "迟滞为 0 时就是普通比较器。把迟滞往上拖，看输出的毛刺什么时候消失。",
            onReset: {
                hyst = 0
                noise = 0.3
            }
        ) {
            LabStage {
                LabPlotView(
                    x: PlotAxis(min: 0, max: Self.windowMs, label: "时间 (ms)"),
                    y: PlotAxis(min: -0.5, max: 5.5, label: "电压 (V)", ticks: [0, 1, 2, 3, 4, 5]),
                    series: [
                        PlotSeries(points: inputPts, label: "输入（带噪声）", color: LabTheme.Trace.voltage, width: 1.5),
                        PlotSeries(points: outputPts, label: "输出", color: LabTheme.Trace.second, step: true),
                        PlotSeries(
                            fn: { _ in upper },
                            label: hyst == 0 ? "门限" : "上、下门限",
                            color: LabTheme.Trace.ref,
                            dashed: true,
                            width: 1.25
                        ),
                        PlotSeries(
                            fn: { _ in lower },
                            color: LabTheme.Trace.ref,
                            dashed: true,
                            width: 1.25
                        ),
                    ],
                    height: 250
                )
            }

            LabControls {
                LabSlider(
                    label: "迟滞宽度（上下门限之差）",
                    value: $hyst,
                    min: 0,
                    max: 3,
                    step: 0.05,
                    format: { "\(SIFormat.fixed($0, decimals: 2)) V" }
                )
                LabSlider(
                    label: "噪声幅度（峰值）",
                    value: $noise,
                    min: 0,
                    max: 0.6,
                    step: 0.02,
                    format: { "\(SIFormat.fixed($0, decimals: 2)) V" },
                    color: LabTheme.Trace.voltage
                )
            }

            LabReadouts {
                LabReadout(label: "上门限", value: "\(SIFormat.fixed(upper, decimals: 2)) V")
                LabReadout(label: "下门限", value: "\(SIFormat.fixed(lower, decimals: 2)) V")
                LabReadout(
                    label: "输出翻转次数",
                    value: "\(flips) 次",
                    color: LabTheme.Trace.second,
                    sub: "干净的信号应为 \(Self.expected) 次"
                )
            }

            LabNote(tone: tone, text: note)
        }
    }
}
