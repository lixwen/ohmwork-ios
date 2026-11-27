import SwiftUI

/// Noisy readings and their moving average: more samples per average means
/// less jitter (≈ 1/√N), and a slower answer when the real value changes.
/// Mirrors `ohmwork/src/widgets/sensors/AveragingLab.tsx`.
struct AveragingLab: View {
    /// Samples drawn on screen.
    private static let shown: Int = 200
    /// Longest averaging window (2^6).
    private static let maxN: Int = 64
    /// The true temperature jumps at this sample, to show what averaging costs.
    private static let stepAt: Int = 70
    private static let tBefore: Double = 25
    private static let tAfter: Double = 27

    // One fixed noise record (standard deviation ≈ 1). The first maxN samples are
    // history from before the plot starts, so every averaging window is full.
    private static let noise: [Double] = SensorNoise.gaussianNoise(seed: 2024, count: 4096)
    private static let noiseStd: Double = SensorNoise.stdDev(noise)

    /// Standard deviation of the N-sample moving average of the record, measured for N = 1, 2, 4 ... 64.
    private static let averagedStd: [Double] = (0...6).map { k in
        let n = 1 << k
        var out: [Double] = []
        out.reserveCapacity(noise.count)
        var sum = 0.0
        for i in 0..<noise.count {
            sum += noise[i]
            if i >= n { sum -= noise[i - n] }
            if i >= n - 1 { out.append(sum / Double(n)) }
        }
        return SensorNoise.stdDev(out)
    }

    private static func truth(_ i: Int) -> Double {
        i < stepAt ? tBefore : tAfter
    }

    @State private var sigma: Double = 0.4
    @State private var k: Double = 4

    private func buildSeries(sigma: Double, n: Int) -> (raw: [(Double, Double)], avg: [(Double, Double)]) {
        func reading(_ i: Int) -> Double {
            Self.truth(i) + sigma * Self.noise[i + Self.maxN]
        }
        var rawPts: [(Double, Double)] = []
        var avgPts: [(Double, Double)] = []
        rawPts.reserveCapacity(Self.shown)
        avgPts.reserveCapacity(Self.shown)
        for i in 0..<Self.shown {
            var sum = 0.0
            for j in (i - n + 1)...i {
                sum += reading(j)
            }
            rawPts.append((Double(i), reading(i)))
            avgPts.append((Double(i), sum / Double(n)))
        }
        return (rawPts, avgPts)
    }

    var body: some View {
        let kInt = min(6, max(0, Int(k.rounded())))
        let n = 1 << kInt
        let pts = buildSeries(sigma: sigma, n: n)

        let rawJitter = sigma * Self.noiseStd
        let avgJitter = sigma * Self.averagedStd[kInt]
        let ratio = Self.averagedStd[kInt] / Self.noiseStd
        let theory = 1.0 / sqrt(Double(n))

        let note: String
        if sigma == 0 {
            note = "噪声调到了 0：这时平均没有任何好处，只剩下「反应变慢」这一个代价。"
        } else if n == 1 {
            note = "没有做平均：每次读数都带着全部噪声，但真实温度一变，读数马上跟上。"
        } else {
            note = "\(n) 次平均把抖动压到原来的 \(SIFormat.percent(ratio))（理论值 1/√\(n) = \(SIFormat.percent(theory))）。代价是反应变慢：第 \(Self.stepAt) 次采样时温度突然升了 2 °C，平均值要再过 \(n) 次采样才完全跟上。"
        }

        return LabCard(
            title: "多次采样取平均",
            hint: "细线是每次的原始读数，粗线是最近 N 次的平均。加大 N，看抖动变小，也看它跟上温度突变要多久。",
            onReset: {
                sigma = 0.4
                k = 4
            }
        ) {
            LabStage {
                LabPlotView(
                    x: PlotAxis(min: 0, max: Double(Self.shown), label: "采样次数 (次)"),
                    y: PlotAxis(min: 22, max: 30, label: "读数 (°C)"),
                    series: [
                        PlotSeries(points: pts.raw, label: "原始读数", color: LabTheme.Trace.second, width: 1),
                        PlotSeries(points: pts.avg, label: "最近 \(n) 次的平均", color: LabTheme.Trace.voltage, width: 2.5),
                        PlotSeries(
                            points: [
                                (0, Self.tBefore),
                                (Double(Self.stepAt), Self.tAfter),
                                (Double(Self.shown), Self.tAfter),
                            ],
                            label: "真实温度",
                            color: LabTheme.Trace.ref,
                            dashed: true,
                            step: true
                        ),
                    ],
                    height: 240
                )
            }

            LabControls {
                LabSlider(
                    label: "噪声大小（标准差）",
                    value: $sigma,
                    min: 0,
                    max: 1,
                    step: 0.05,
                    format: { "\(SIFormat.fixed($0, decimals: 2)) °C" },
                    color: LabTheme.Trace.second
                )
                LabSlider(
                    label: "平均次数 N",
                    value: $k,
                    min: 0,
                    max: 6,
                    step: 1,
                    format: { "\(1 << Int($0.rounded())) 次" },
                    color: LabTheme.Trace.voltage
                )
            }

            LabReadouts {
                LabReadout(label: "原始读数的抖动", value: "±\(SIFormat.fixed(rawJitter, decimals: 2)) °C", color: LabTheme.Trace.second)
                LabReadout(label: "平均后的抖动", value: "±\(SIFormat.fixed(avgJitter, decimals: 2)) °C", color: LabTheme.Trace.voltage)
                LabReadout(label: "降到原来的", value: SIFormat.percent(ratio), sub: "理论 1/√\(n) = \(SIFormat.percent(theory))")
                LabReadout(label: "跟上变化需要", value: "\(n) 次采样")
            }

            LabNote(tone: (n >= 32 && sigma > 0) ? .warn : .neutral, text: note)
        }
    }
}
