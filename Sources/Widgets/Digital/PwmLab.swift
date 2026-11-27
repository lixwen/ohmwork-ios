import SwiftUI

/// PWM on a scope: duty cycle sets the average, frequency sets how fast it
/// repeats. An LED shows the average as brightness; an optional RC low-pass
/// turns it into a real (rippling) analog voltage.
/// Mirrors `ohmwork/src/widgets/digital/PwmLab.tsx`.
struct PwmLab: View {
    private static let vh: Double = 5
    private static let iLedMax: Double = (vh - 2.0) / 330.0
    private static let tauRC: Double = 10e3 * 1e-6 // 10 kΩ × 1 μF = 10 ms
    private static let flickerHz: Double = 50

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var dutyPct: Double = 30
    @State private var f: Double = 1000
    @State private var rc: Bool = false

    /// The time window, like a scope's timebase: the next 1-2-5 value that fits at least four periods.
    private static func timebase(_ period: Double) -> Double {
        let want = period * 4.0
        let decade = pow(10.0, floor(log10(want)))
        let m = want / decade
        let mult: Double = m <= 1.0 ? 1.0 : (m <= 2.0 ? 2.0 : (m <= 5.0 ? 5.0 : 10.0))
        return mult * decade
    }

    private func buildWaves(
        span: Double,
        period: Double,
        duty: Double,
        tOn: Double,
        vAvg: Double,
        vMin: Double,
        vMax: Double
    ) -> (square: [(Double, Double)], filtered: [(Double, Double)]) {
        if duty <= 0 || duty >= 1 {
            return ([(0, vAvg), (span, vAvg)], [(0, vAvg), (span, vAvg)])
        }
        let cycles = Int(ceil(span / period - 1e-9))
        let steps = 16
        var square: [(Double, Double)] = []
        var filtered: [(Double, Double)] = []
        square.reserveCapacity(cycles * 2 + 1)
        filtered.reserveCapacity(cycles * steps * 2 + 1)

        for k in 0..<cycles {
            let t0 = Double(k) * period
            square.append((t0, Self.vh))
            square.append((t0 + tOn, 0))
            for i in 0..<steps {
                let dt = (tOn * Double(i)) / Double(steps)
                filtered.append((t0 + dt, Self.vh + (vMin - Self.vh) * exp(-dt / Self.tauRC)))
            }
            for i in 0..<steps {
                let dt = ((period - tOn) * Double(i)) / Double(steps)
                filtered.append((t0 + tOn + dt, vMax * exp(-dt / Self.tauRC)))
            }
        }
        square.append((Double(cycles) * period, Self.vh))
        filtered.append((Double(cycles) * period, vMin))
        return (square, filtered)
    }

    private func schematicView(duty: Double, iLed: Double) -> some View {
        let blink = f < Self.flickerHz && duty > 0 && duty < 1 && !reduceMotion
        return TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: !blink)) { timeline in
            let brightness: Double = {
                guard blink else { return duty }
                let t = timeline.date.timeIntervalSinceReferenceDate
                let phase = (t * f).truncatingRemainder(dividingBy: 1.0)
                return phase < duty ? 1.0 : 0.0
            }()
            let rcWireColor: Color? = rc ? nil : LabTheme.foreground.opacity(0.3)

            return SchematicCanvas(width: 260, height: 192) {
                SchematicElement.label(x: 12, y: 26, text: "PWM 引脚", anchor: .start, muted: true)
                SchematicElement.wire(points: [CGPoint(x: 20, y: 40), CGPoint(x: 70, y: 40)], current: iLed, scale: 0.01)
                SchematicElement.wire(points: [CGPoint(x: 130, y: 40), CGPoint(x: 150, y: 40)], current: iLed, scale: 0.01)
                SchematicElement.wire(points: [CGPoint(x: 210, y: 40), CGPoint(x: 236, y: 40), CGPoint(x: 236, y: 56)], current: iLed, scale: 0.01)
                SchematicElement.resistor(x: 100, y: 40, value: "330 Ω")
                SchematicElement.led(x: 180, y: 40, glowColor: .red, brightness: brightness, label: "LED", labelSide: .bottom)
                SchematicElement.ground(x: 236, y: 56)

                // Optional RC filter branch
                SchematicElement.wire(points: [CGPoint(x: 44, y: 40), CGPoint(x: 44, y: 110), CGPoint(x: 70, y: 110)], color: rcWireColor)
                SchematicElement.wire(points: [CGPoint(x: 130, y: 110), CGPoint(x: 200, y: 110)], color: rcWireColor)
                SchematicElement.junction(x: 44, y: 40, color: rcWireColor)
                SchematicElement.junction(x: 160, y: 110, color: rcWireColor)
                SchematicElement.resistor(x: 100, y: 110, value: "10 kΩ", dim: !rc)
                SchematicElement.capacitor(x: 160, y: 140, rot: .r90, value: "1 μF", dim: !rc)
                SchematicElement.ground(x: 160, y: 170, color: rcWireColor)
                SchematicElement.port(
                    x: 200,
                    y: 110,
                    label: "输出",
                    color: rc ? LabTheme.Trace.second : LabTheme.foreground.opacity(0.3)
                )

                SchematicElement.port(x: 20, y: 40, color: LabTheme.Trace.voltage)
            }
            .accessibilityLabel("单片机的 PWM 引脚经限流电阻点亮 LED，另一路经过 RC 低通滤波器输出平均电压")
        }
    }

    var body: some View {
        let duty = dutyPct / 100.0
        let period = 1.0 / f
        let tOn = duty * period
        let vAvg = duty * Self.vh
        let span = Self.timebase(period)

        // steady state of the RC filter: climbs towards VH while high, decays towards 0 while low
        let a = tOn / Self.tauRC
        let b = (period - tOn) / Self.tauRC
        let vMax: Double = duty <= 0 ? 0 : (duty >= 1 ? Self.vh : (Self.vh * expm1(-a)) / expm1(-(a + b)))
        let vMin = vMax * exp(-b)
        let ripple = vMax - vMin

        let waves = buildWaves(span: span, period: period, duty: duty, tOn: tOn, vAvg: vAvg, vMin: vMin, vMax: vMax)
        let flicker = f < Self.flickerHz && duty > 0 && duty < 1
        let iLed = duty * Self.iLedMax

        var series: [PlotSeries] = [
            PlotSeries(points: waves.square, label: "PWM 引脚", color: LabTheme.Trace.voltage, step: true),
            PlotSeries(points: [(0, vAvg), (span, vAvg)], label: "平均电压", color: LabTheme.Trace.good, dashed: true),
        ]
        if rc {
            series.append(PlotSeries(points: waves.filtered, label: "RC 滤波后", color: LabTheme.Trace.second))
        }

        let plot = LabPlotView(
            x: PlotAxis(min: 0, max: span, label: "时间（自动量程）", format: { SIFormat.formatSI($0, unit: "s") }),
            y: PlotAxis(min: 0, max: 5.5, label: "电压 (V)", ticks: [0, 1, 2, 3, 4, 5]),
            series: series,
            height: 240
        )
        .accessibilityLabel("PWM 方波、它的平均电压，以及经过 RC 滤波后的电压")

        let noteTone: LabNoteTone = (flicker || (rc && ripple > 0.5)) ? .warn : ((rc && duty > 0 && duty < 1) ? .good : .neutral)
        let noteText: String
        if flicker {
            noteText = "\(SIFormat.formatSI(f, unit: "Hz")) 太慢了：每次亮 \(SIFormat.formatSI(tOn, unit: "s"))、灭 \(SIFormat.formatSI(period - tOn, unit: "s"))，人眼看得出 LED 在一亮一灭。调光至少要用几百赫兹。"
        } else if duty <= 0 {
            noteText = "占空比 0%：引脚一直是低电平，LED 不亮，平均电压 0 V。"
        } else if duty >= 1 {
            noteText = "占空比 100%：引脚一直是高电平，相当于直接接在 \(Int(Self.vh)) V 上。"
        } else if rc {
            if ripple > 0.5 {
                noteText = "滤波器的时间常数是 10 ms，PWM 的周期有 \(SIFormat.formatSI(period, unit: "s"))：电容来不及把方波抹平，纹波还有 \(SIFormat.formatSI(ripple, unit: "V"))。把频率调高试试。"
            } else {
                noteText = "滤波之后稳在 \(SIFormat.fixed(vAvg, decimals: 2)) V 附近，纹波只剩 \(SIFormat.formatSI(ripple, unit: "V"))。频率越高纹波越小：PWM 加 RC，就是一个简易的 DAC。"
            }
        } else {
            noteText = "每个周期亮 \(SIFormat.formatSI(tOn, unit: "s"))、灭 \(SIFormat.formatSI(period - tOn, unit: "s"))，切换得足够快，眼睛只看到 \(Int(dutyPct.rounded()))% 的平均亮度。"
        }

        return LabCard(
            title: "PWM 示波器",
            hint: "拖占空比，看平均电压和 LED 亮度；把频率降到几十赫兹以下，LED 会真的闪起来。再打开 RC 滤波，看方波被抹成一条带纹波的直流。",
            onReset: {
                dutyPct = 30
                f = 1000
                rc = false
            }
        ) {
            LabStage {
                if horizontalSizeClass == .regular {
                    HStack(alignment: .center, spacing: 20) {
                        schematicView(duty: duty, iLed: iLed).frame(width: 260)
                        plot
                    }
                } else {
                    VStack(spacing: 14) {
                        schematicView(duty: duty, iLed: iLed)
                        plot
                    }
                }
            }

            LabControls {
                LabSlider(label: "占空比", value: $dutyPct, min: 0, max: 100, step: 1, unit: "%", color: LabTheme.Trace.voltage)
                LabSlider(label: "PWM 频率", value: $f, min: 1, max: 50000, unit: "Hz", log: true)
                VStack(alignment: .leading, spacing: 2) {
                    LabToggle(label: "加 RC 低通滤波", isOn: $rc)
                    Text("10 kΩ + 1 μF，时间常数 10 ms")
                        .font(.caption)
                        .foregroundStyle(LabTheme.mutedForeground)
                }
            }

            LabReadouts {
                LabReadout(
                    label: "平均电压",
                    value: "\(SIFormat.fixed(vAvg, decimals: 2)) V",
                    color: LabTheme.Trace.good,
                    sub: "\(Int(dutyPct.rounded()))% × \(Int(Self.vh)) V"
                )
                LabReadout(label: "周期", value: SIFormat.formatSI(period, unit: "s"))
                LabReadout(label: "高电平时间", value: SIFormat.formatSI(tOn, unit: "s"), color: LabTheme.Trace.voltage)
                if rc {
                    LabReadout(
                        label: "滤波后的纹波",
                        value: SIFormat.formatSI(ripple, unit: "V"),
                        color: LabTheme.Trace.second,
                        sub: "峰峰值"
                    )
                }
            }

            LabNote(tone: noteTone, text: noteText)
        }
    }
}
