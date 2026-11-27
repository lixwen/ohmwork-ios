import SwiftUI

/// Two equal sine waves and the phase between them: shows phase as a shift in time, and what adding them gives.
struct PhaseShiftLab: View {
    @State private var phase: Double = 90
    @State private var showSum: Bool = false

    /// Both waves are 1 kHz, 1 V: one period is 1 ms, so the time shift is easy to read off.
    private let periodMs: Double = 1
    private let windowMs: Double = 2
    private let samplesCount: Int = 400

    var body: some View {
        let rad = (phase * .pi) / 180.0
        var aPts: [(Double, Double)] = []
        var bPts: [(Double, Double)] = []
        var sumPts: [(Double, Double)] = []
        aPts.reserveCapacity(samplesCount + 1)
        bPts.reserveCapacity(samplesCount + 1)
        sumPts.reserveCapacity(samplesCount + 1)
        for k in 0...samplesCount {
            let t = (windowMs * Double(k)) / Double(samplesCount)
            let va = sin((CircuitMath.tau * t) / periodMs)
            let vb = sin((CircuitMath.tau * t) / periodMs + rad)
            aPts.append((t, va))
            bPts.append((t, vb))
            sumPts.append((t, va + vb))
        }

        let shift = (abs(phase) / 360.0) * periodMs * 1e-3 // seconds
        // two equal sines add to one sine of amplitude 2·cos(φ/2); rounding hides the 1e-16 left over at 180°
        let sumAmp = (2.0 * abs(cos(rad / 2.0)) * 1e6).rounded() / 1e6
        // the crest of A in the second cycle, and the crest of B that belongs to it
        let crestA = 1.25 * periodMs
        let crestB = crestA - (phase / 360.0) * periodMs

        let relation: String = {
            if phase == 0 { return "同相" }
            if abs(phase) == 180 { return "反相" }
            return phase > 0 ? "B 超前" : "B 滞后"
        }()

        let note: String = {
            if phase == 0 {
                return "同相：两个波形完全重合，同时到达波峰。把它们加起来，幅度翻倍。"
            } else if abs(phase) == 180 {
                return "反相：A 到波峰时 B 正好在波谷。把它们加起来，处处为 0，完全抵消。"
            } else {
                let dir = phase > 0 ? "超前" : "滞后"
                let timing = phase > 0 ? "早" : "晚"
                return "B \(dir) A \(SIFormat.sig(abs(phase)))°：B 的波峰比 A \(timing)到 \(SIFormat.formatSI(shift, unit: "s"))，也就是 \(SIFormat.sig(abs(phase) / 360.0, digits: 3)) 个周期。两者相加的幅度是 \(SIFormat.formatSI(sumAmp, unit: "V"))。"
            }
        }()

        var series: [PlotSeries] = [
            PlotSeries(points: aPts, label: "A（参考）", color: LabTheme.Trace.voltage),
            PlotSeries(points: bPts, label: "B", color: LabTheme.Trace.second)
        ]
        if showSum {
            series.append(PlotSeries(points: sumPts, label: "A + B", color: LabTheme.Trace.third, dashed: true))
        }

        return LabCard(
            title: "相位差",
            hint: "A 和 B 都是 1 kHz、幅度 1 V 的正弦波。拖动相位，看 B 的波峰（圆点）相对 A 往前还是往后挪。",
            onReset: {
                phase = 90
                showSum = false
            }
        ) {
            LabStage {
                LabPlotView(
                    x: PlotAxis(min: 0, max: windowMs, label: "时间 (ms)"),
                    y: PlotAxis(min: -2.2, max: 2.2, label: "电压 (V)", ticks: [-2, -1, 0, 1, 2]),
                    series: series,
                    markers: [
                        PlotMarker(x: crestA, y: 1, color: LabTheme.Trace.voltage),
                        PlotMarker(x: crestB, y: 1, color: LabTheme.Trace.second)
                    ],
                    height: 230
                )
            }
            LabControls {
                LabSlider(label: "B 相对 A 的相位", value: $phase, min: -180, max: 180, step: 5, unit: "°", color: LabTheme.Trace.second)
                VStack(alignment: .leading, spacing: 2) {
                    LabToggle(label: "显示 A + B", isOn: $showSum, color: LabTheme.Trace.third)
                    Text("两个信号叠加后的波形")
                        .font(.caption)
                        .foregroundStyle(LabTheme.mutedForeground)
                }
            }
            LabReadouts {
                LabReadout(label: "相位差", value: "\(SIFormat.sig(abs(phase)))°", color: LabTheme.Trace.second, sub: relation)
                LabReadout(label: "时间差", value: SIFormat.formatSI(shift, unit: "s"), sub: "相位差 ÷ 360° × 周期")
                LabReadout(label: "A + B 的幅度", value: SIFormat.formatSI(sumAmp, unit: "V"), color: LabTheme.Trace.third, sub: "同相时 2 V，反相时 0")
            }
            LabNote(text: note)
        }
    }
}
