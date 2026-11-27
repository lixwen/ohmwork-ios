import SwiftUI

/// A row of received bits; the wrong ones are underlined and coloured.
private struct DifferentialBitRowView: View {
    let label: String
    let bits: [Int]
    let expected: [Int]

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(label)
                .font(.caption)
                .foregroundStyle(LabTheme.mutedForeground)
                .frame(width: 64, alignment: .leading)

            HStack(spacing: 8) {
                ForEach([0, 4, 8, 12], id: \.self) { g in
                    HStack(spacing: 1) {
                        ForEach(0..<4, id: \.self) { k in
                            let idx = g + k
                            let b = bits[idx]
                            let match = b == expected[idx]
                            Text("\(b)")
                                .font(.subheadline.monospacedDigit().weight(.medium))
                                .foregroundStyle(match ? LabTheme.foreground : LabTheme.destructive)
                                .underline(!match, color: LabTheme.destructive)
                        }
                    }
                }
            }
        }
    }
}

/// The same interference on a single wire and on a differential pair. On one
/// wire it pushes bits across the threshold; on the pair it lands on both
/// lines alike and drops out of the difference.
/// Mirrors `ohmwork/src/widgets/mcu/DifferentialLab.tsx`.
struct DifferentialLab: View {
    private static let bits: [Int] = [1, 0, 1, 1, 0, 0, 1, 0, 1, 1, 1, 0, 0, 1, 0, 1]
    /// Waveform samples per bit.
    private static let spb: Int = 20
    /// Single-ended signalling: 0 V / 3.3 V, receiver threshold half way.
    private static let vHigh: Double = 3.3
    private static let vTh: Double = vHigh / 2.0
    /// Differential pair: each line swings ±1 V around 2.5 V, in opposite directions, so A − B is ±2 V.
    private static let vCm: Double = 2.5
    private static let vSwing: Double = 1.0
    private static let firstSeed: Int = 1
    private static let xTicks: [Double] = [0, 4, 8, 12, 16]
    private static let yTicks: [Double] = [-4, 0, 4, 8]

    @State private var amp: Double = 2.5
    @State private var seed: Int = firstSeed

    /// Interference picked up along the cable, scaled so its largest excursion is exactly 1. Repeatable for a given seed.
    private static func noiseShape(seed: Int) -> [Double] {
        var raw: [Double] = []
        let total = bits.count * spb
        raw.reserveCapacity(total + 1)
        for i in 0...total {
            let t = Double(i) / Double(spb)
            raw.append(
                0.6 * McuShared.smoothNoise(t * 0.9, seed: seed * 3 + 1)
                    + 0.4 * McuShared.smoothNoise(t * 2.7, seed: seed * 3 + 2)
            )
        }
        let peak = raw.map(abs).max() ?? 1.0
        let safePeak = peak == 0 ? 1.0 : peak
        return raw.map { $0 / safePeak }
    }

    private static func buildTraces(amp: Double, seed: Int) -> (
        single: [(Double, Double)],
        lineA: [(Double, Double)],
        lineB: [(Double, Double)],
        diff: [(Double, Double)]
    ) {
        let shape = noiseShape(seed: seed)
        var single: [(Double, Double)] = []
        var lineA: [(Double, Double)] = []
        var lineB: [(Double, Double)] = []
        var diff: [(Double, Double)] = []
        single.reserveCapacity(shape.count)
        lineA.reserveCapacity(shape.count)
        lineB.reserveCapacity(shape.count)
        diff.reserveCapacity(shape.count)

        for (i, n) in shape.enumerated() {
            let bit = bits[min(bits.count - 1, i / spb)]
            let x = Double(i) / Double(spb)
            let swing = bit == 1 ? vSwing : -vSwing
            let a = vCm + swing + amp * n
            let b = vCm - swing + amp * n
            single.append((x, Double(bit) * vHigh + amp * n))
            lineA.append((x, a))
            lineB.append((x, b))
            diff.append((x, a - b))
        }
        return (single, lineA, lineB, diff)
    }

    var body: some View {
        let traces = Self.buildTraces(amp: amp, seed: seed)
        let single = traces.single
        let lineA = traces.lineA
        let lineB = traces.lineB
        let diff = traces.diff

        let centre: (Int) -> Int = { k in k * Self.spb + Self.spb / 2 }
        let singleRx = Self.bits.indices.map { k in single[centre(k)].1 > Self.vTh ? 1 : 0 }
        let diffRx = Self.bits.indices.map { k in diff[centre(k)].1 > 0 ? 1 : 0 }
        let singleErrors = Self.bits.indices.filter { singleRx[$0] != Self.bits[$0] }.count
        let diffErrors = Self.bits.indices.filter { diffRx[$0] != Self.bits[$0] }.count
        let wrongMarkers = Self.bits.indices
            .filter { singleRx[$0] != Self.bits[$0] }
            .map { k in
                PlotMarker(x: Double(k) + 0.5, y: single[centre(k)].1, color: LabTheme.Trace.power)
            }

        let tone: LabNoteTone
        let note: String
        if singleErrors > 0 {
            tone = .bad
            note = "单端：噪声把 \(singleErrors) 位推过了 1.65 V 的门限，读错了（红点）。差分：同样的噪声同时加在 A 和 B 上，一相减就消掉，\(diffErrors == 0 ? "一位没错" : "错了 \(diffErrors) 位")。"
        } else if amp > Self.vTh {
            tone = .neutral
            note = "噪声峰值 \(SIFormat.fixed(amp, decimals: 1)) V，已经大到能越过单端的门限，只是这一组恰好没碰上采样时刻。换一组噪声再看。"
        } else {
            tone = .good
            note = "噪声峰值 \(SIFormat.fixed(amp, decimals: 1)) V，还够不着单端信号的门限（高、低电平离门限各 1.65 V），两种方式都没读错。继续加大。"
        }

        return LabCard(
            title: "单端信号和差分信号",
            hint: "两种方式传同样的 16 位，线上叠加同样的噪声。加大噪声，看谁先出错。",
            onReset: {
                amp = 2.5
                seed = Self.firstSeed
            }
        ) {
            LabStage {
                VStack(alignment: .leading, spacing: 14) {
                    LabPlotView(
                        x: PlotAxis(min: 0, max: Double(Self.bits.count), ticks: Self.xTicks),
                        y: PlotAxis(min: -5, max: 8, label: "单端：一根信号线对地的电压 (V)", ticks: Self.yTicks),
                        series: [
                            PlotSeries(points: single, label: "信号 + 噪声", color: LabTheme.Trace.voltage)
                        ],
                        markers: wrongMarkers,
                        lines: [
                            PlotRefLine(y: Self.vTh, label: "判决门限 1.65 V")
                        ],
                        height: 180
                    )
                    .accessibilityLabel("单端信号叠加噪声后的波形")

                    LabPlotView(
                        x: PlotAxis(min: 0, max: Double(Self.bits.count), label: "时间 (位)", ticks: Self.xTicks),
                        y: PlotAxis(min: -5, max: 8, label: "差分：两根线各自的电压，以及它们的差 (V)", ticks: Self.yTicks),
                        series: [
                            PlotSeries(points: lineA, label: "A", color: LabTheme.Trace.voltage, width: 1.5),
                            PlotSeries(points: lineB, label: "B", color: LabTheme.Trace.second, width: 1.5),
                            PlotSeries(points: diff, label: "A − B（接收端只看它）", color: LabTheme.Trace.good, width: 2.5),
                        ],
                        height: 200
                    )
                    .accessibilityLabel("差分对 A、B 叠加同样噪声后的波形，以及 A 减 B")

                    VStack(alignment: .leading, spacing: 4) {
                        DifferentialBitRowView(label: "发送", bits: Self.bits, expected: Self.bits)
                        DifferentialBitRowView(label: "单端收到", bits: singleRx, expected: Self.bits)
                        DifferentialBitRowView(label: "差分收到", bits: diffRx, expected: Self.bits)
                    }
                }
            }

            LabControls {
                LabSlider(
                    label: "共模噪声幅度（峰值）",
                    value: $amp,
                    min: 0,
                    max: 4,
                    step: 0.1,
                    unit: "V",
                    color: LabTheme.Trace.power
                )

                VStack(alignment: .leading, spacing: 6) {
                    Text("噪声")
                        .font(.caption)
                        .foregroundStyle(LabTheme.mutedForeground)
                    Button {
                        seed += 1
                    } label: {
                        Text("换一组噪声")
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
                LabReadout(
                    label: "单端误码",
                    value: "\(singleErrors) / \(Self.bits.count) 位",
                    color: LabTheme.Trace.power
                )
                LabReadout(
                    label: "差分误码",
                    value: "\(diffErrors) / \(Self.bits.count) 位",
                    color: LabTheme.Trace.good
                )
                LabReadout(
                    label: "差分电压 A − B",
                    value: "±2 V",
                    sub: "不随噪声变化"
                )
            }

            LabNote(tone: tone, text: note)
        }
    }
}
