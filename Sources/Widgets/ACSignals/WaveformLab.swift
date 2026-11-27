import SwiftUI

private enum WaveShape: String, Hashable {
    case sine, square, triangle
}

/// A function generator feeding a scope: pick a shape, set amplitude / frequency / offset, read Vpp, RMS, period and mean.
struct WaveformLab: View {
    @State private var shape: WaveShape = .sine
    @State private var amp: Double = 3
    @State private var freq: Double = 500
    @State private var offset: Double = 0
    @State private var dutyPct: Double = 50

    /// The screen always shows the same 4 ms, so a higher frequency packs more cycles into it.
    private let windowMs: Double = 4

    private func volts(_ v: Double) -> String {
        SIFormat.formatSI(v, unit: "V")
    }

    private func waveform(shape: WaveShape, amp: Double, offset: Double, freq: Double, duty: Double) -> [(Double, Double)] {
        let period = 1000.0 / freq
        var pts: [(Double, Double)] = []
        switch shape {
        case .sine:
            let n = 800
            pts.reserveCapacity(n + 1)
            for k in 0...n {
                let t = (windowMs * Double(k)) / Double(n)
                pts.append((t, offset + amp * sin((CircuitMath.tau * t) / period)))
            }
        case .triangle:
            // a corner every quarter period: centre, top, centre, bottom ... (the plot clips what runs past the window)
            let levels: [Double] = [0, 1, 0, -1]
            var k = 0
            while Double(k - 1) * (period / 4.0) < windowMs {
                pts.append((Double(k) * period / 4.0, offset + amp * levels[k % 4]))
                k += 1
            }
        case .square:
            let hi = offset + amp
            let lo = offset - amp
            var k = 0
            while Double(k) * period < windowMs {
                let t0 = Double(k) * period
                let fall = t0 + duty * period
                pts.append((t0, hi))
                pts.append((fall, hi))
                pts.append((fall, lo))
                pts.append((t0 + period, lo))
                k += 1
            }
        }
        return pts
    }

    var body: some View {
        let duty = dutyPct / 100.0
        let points = waveform(shape: shape, amp: amp, offset: offset, freq: freq, duty: duty)

        let vmax = offset + amp
        let vmin = offset - amp
        // mean = the DC part; the AC part's RMS depends on the shape; the two add like the sides of a right triangle
        let mean = shape == .square ? offset + amp * (2 * duty - 1) : offset
        let acRms: Double = {
            switch shape {
            case .sine: return amp / sqrt(2.0)
            case .triangle: return amp / sqrt(3.0)
            case .square: return 2.0 * amp * sqrt(duty * (1.0 - duty))
            }
        }()
        let rms = hypot(mean, acRms)
        let period = 1.0 / freq

        let unipolar = vmin >= -1e-9
        let rmsHint: String = {
            if amp == 0 {
                return "直流的有效值就是它本身"
            } else if abs(mean) > 1e-9 {
                return "其中交流部分 \(volts(acRms))"
            } else {
                switch shape {
                case .sine: return "幅度 × 0.707"
                case .triangle: return "幅度 × 0.577"
                case .square: return "方波：等于幅度"
                }
            }
        }()

        let tone: LabNoteTone
        let note: String
        if amp == 0 {
            tone = .neutral
            note = "幅度是 0，波形成了一条平线：这就是 \(volts(offset)) 的直流，电压不再随时间变化。"
        } else if unipolar && vmax <= 3.3 + 1e-9 {
            tone = .good
            note = "整条波形都落在 0–3.3 V 之间，没有负电压，可以直接送进 3.3 V 单片机的 ADC 引脚。"
        } else if shape == .square {
            tone = .neutral
            note = "方波在一个周期里有 \(SIFormat.sig(dutyPct, digits: 3))% 的时间停在 \(volts(vmax))，其余时间停在 \(volts(vmin))，所以平均值是 \(volts(mean))。"
        } else if unipolar {
            tone = .neutral
            note = "偏置把整条波形抬到了 0 V 以上：电压还在起伏，但方向不再改变。有效值 \(volts(rms)) 把直流部分也算了进去。"
        } else if offset != 0 {
            tone = .neutral
            note = "波形以 \(volts(offset)) 为中心上下摆动，平均值就是这个偏置。有效值 \(volts(rms)) 由直流和交流两部分合成。"
        } else if shape == .sine {
            tone = .neutral
            note = "正弦波的有效值是幅度的 0.707 倍：\(volts(amp)) × 0.707 = \(volts(rms))。它让电阻发的热，和 \(volts(rms)) 的直流一样多。"
        } else {
            tone = .neutral
            note = "三角波的有效值是幅度的 0.577 倍：\(volts(amp)) × 0.577 = \(volts(rms))。幅度相同时，它发的热比正弦波少。"
        }

        let refLines: [PlotRefLine] = amp > 0
            ? [
                PlotRefLine(x: period * 1000.0, label: "周期 \(SIFormat.formatSI(period, unit: "s"))"),
                PlotRefLine(y: vmax, label: "最高 \(volts(vmax))"),
                PlotRefLine(y: vmin)
            ]
            : []

        return LabCard(
            title: "波形参数实验台",
            hint: "换波形，调幅度、频率和偏置。两条横虚线是波形的最高点和最低点，间距就是峰峰值；竖虚线标出一个周期。",
            onReset: {
                shape = .sine
                amp = 3
                freq = 500
                offset = 0
                dutyPct = 50
            }
        ) {
            LabStage {
                LabPlotView(
                    x: PlotAxis(min: 0, max: windowMs, label: "时间 (ms)"),
                    y: PlotAxis(min: -8, max: 8, label: "电压 (V)", ticks: [-8, -4, 0, 4, 8]),
                    series: [
                        PlotSeries(points: points, label: "电压", color: LabTheme.Trace.voltage),
                        PlotSeries(
                            points: [(0, mean), (windowMs, mean)],
                            label: "平均值",
                            color: LabTheme.Trace.second,
                            dashed: true,
                            width: 1.5
                        )
                    ],
                    lines: refLines,
                    height: 250
                )
            }
            LabControls {
                LabSegmented("波形", selection: $shape, options: [
                    (.sine, "正弦波"),
                    (.square, "方波"),
                    (.triangle, "三角波")
                ])
                LabSlider(label: "幅度（峰值）", value: $amp, min: 0, max: 5, step: 0.05, unit: "V", color: LabTheme.Trace.voltage)
                LabSlider(label: "频率", value: $freq, min: 250, max: 2500, step: 50, unit: "Hz")
                LabSlider(label: "直流偏置", value: $offset, min: -3, max: 3, step: 0.05, unit: "V", color: LabTheme.Trace.second)
                LabSlider(label: "占空比（只对方波有效）", value: $dutyPct, min: 5, max: 95, step: 1, unit: "%", disabled: shape != .square)
            }
            LabReadouts {
                LabReadout(
                    label: "峰峰值",
                    value: volts(2 * amp),
                    color: LabTheme.Trace.voltage,
                    sub: "\(volts(vmin)) 到 \(volts(vmax))"
                )
                LabReadout(
                    label: "有效值",
                    value: volts(rms),
                    sub: rmsHint
                )
                LabReadout(
                    label: "周期",
                    value: SIFormat.formatSI(period, unit: "s"),
                    sub: "1/\(SIFormat.formatSI(freq, unit: "Hz"))"
                )
                LabReadout(
                    label: "平均值",
                    value: volts(mean),
                    color: LabTheme.Trace.second,
                    sub: shape == .square ? "随占空比变化" : "等于直流偏置"
                )
            }
            LabNote(tone: tone, text: note)
        }
    }
}
