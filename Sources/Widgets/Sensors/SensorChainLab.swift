import SwiftUI

/// One signal chain, stage by stage: temperature -> LM35 (10 mV/°C) -> amplifier -> ADC.
/// Shows how gain and bit count set "how many °C is one LSB", and what clipping costs.
/// Mirrors `ohmwork/src/widgets/sensors/SensorChainLab.tsx`.
struct SensorChainLab: View {
    /// LM35: 10 mV per °C, 0 V at 0 °C.
    private static let sensitivity: Double = 0.01
    /// ADC reference: the highest voltage it can tell apart.
    private static let vref: Double = 3.3
    /// The range this thermometer is supposed to cover.
    private static let tFull: Double = 100

    private static let ampTrianglePath: Path = {
        var p = Path()
        p.move(to: CGPoint(x: 148, y: 32))
        p.addLine(to: CGPoint(x: 148, y: 82))
        p.addLine(to: CGPoint(x: 198, y: 57))
        p.closeSubpath()
        return p
    }()

    @State private var temp: Double = 25
    @State private var gain: Double = 1
    @State private var bits: Double = 12

    var body: some View {
        let vSensor = temp * Self.sensitivity
        let vIdeal = vSensor * gain
        let vAdc = min(Self.vref, vIdeal)
        let clipped = vIdeal > Self.vref * 1.0005
        let levels = Int(pow(2.0, bits))
        let lsb = Self.vref / Double(levels)
        let code = min(levels - 1, Int(floor(vAdc / lsb + 1e-9)))
        let degPerLsb = lsb / (Self.sensitivity * gain)
        // the temperature at which the amplified signal reaches the top of the ADC
        let tClip = Self.vref / (Self.sensitivity * gain)
        let vFull = Self.tFull * Self.sensitivity * gain
        let willClip = vFull > Self.vref * 1.0005
        let used = min(1.0, vFull / Self.vref)

        let tone: LabNoteTone = clipped ? .bad : (willClip ? .warn : (used >= 0.7 ? .good : .neutral))
        let note: String
        if clipped {
            note = "放大后本该是 \(SIFormat.formatSI(vIdeal, unit: "V"))，但 ADC 最高只认 3.3 V：读数顶在 \(levels - 1) 不动，\(SIFormat.fixed(tClip, decimals: 0)) °C 以上的温度全读成同一个数。这就是饱和。"
        } else if willClip {
            note = "现在没事，但温度一过 \(SIFormat.fixed(tClip, decimals: 0)) °C 就会饱和，0–100 °C 的上半段读不出来。放大倍数要降到 3.3 倍以内。"
        } else if used >= 0.7 {
            note = "0–100 °C 用掉了 ADC 量程的 \(SIFormat.percent(used))，没有饱和。现在读数每跳 1 格代表 \(SIFormat.sig(degPerLsb, digits: 2)) °C。"
        } else {
            note = "100 °C 时放大后也只有 \(SIFormat.formatSI(vFull, unit: "V"))，只用了 ADC 量程的 \(SIFormat.percent(used))，其余的码白白空着。加大放大倍数，每一格代表的温度会更小。"
        }

        let gainNow = gain

        return LabCard(
            title: "信号链实验台",
            hint: "温度先变成电压，放大后再变成数字。调放大倍数和 ADC 位数，看读数的一格代表多少度；再把放大倍数拉大，看它怎么饱和。",
            onReset: {
                temp = 25
                gain = 1
                bits = 12
            }
        ) {
            LabStage {
                VStack(spacing: 16) {
                    // Layout (340 x 110). Blocks sit on y = 32...82, signal line at y = 57.
                    // sensor box x 14...84 · amplifier triangle x 148...198 · ADC box x 256...326
                    SchematicCanvas(width: 340, height: 110) {
                        SchematicElement.label(x: 49, y: 22, text: "传感器", size: 12, muted: true)
                        SchematicElement.label(x: 173, y: 22, text: "放大", size: 12, muted: true)
                        SchematicElement.label(x: 291, y: 22, text: "模数转换", size: 12, muted: true)

                        SchematicElement.box(
                            x: 14, y: 32, w: 70, h: 50,
                            cornerRadius: 3,
                            fill: LabTheme.background,
                            stroke: LabTheme.foreground,
                            lineWidth: 1.75
                        )
                        SchematicElement.label(x: 49, y: 54, text: "LM35", bold: true)
                        SchematicElement.label(x: 49, y: 71, text: "10 mV/°C", size: 12, muted: true)

                        SchematicElement.arrow(from: CGPoint(x: 84, y: 57), to: CGPoint(x: 148, y: 57), color: LabTheme.foreground)
                        SchematicElement.label(x: 116, y: 48, text: SIFormat.formatSI(vSensor, unit: "V"), color: LabTheme.Trace.voltage)

                        SchematicElement.customPath(
                            path: Self.ampTrianglePath,
                            fill: LabTheme.background,
                            stroke: LabTheme.foreground,
                            lineWidth: 1.75
                        )

                        SchematicElement.arrow(from: CGPoint(x: 198, y: 57), to: CGPoint(x: 256, y: 57), color: LabTheme.foreground)
                        SchematicElement.label(
                            x: 227,
                            y: 48,
                            text: SIFormat.formatSI(vAdc, unit: "V"),
                            color: clipped ? LabTheme.Trace.power : LabTheme.Trace.voltage
                        )

                        SchematicElement.box(
                            x: 256, y: 32, w: 70, h: 50,
                            cornerRadius: 3,
                            fill: LabTheme.background,
                            stroke: LabTheme.foreground,
                            lineWidth: 1.75
                        )
                        SchematicElement.label(x: 291, y: 54, text: "ADC", bold: true)
                        SchematicElement.label(x: 291, y: 71, text: "\(Int(bits)) 位", size: 12, muted: true)

                        SchematicElement.label(x: 49, y: 101, text: "\(Int(temp)) °C")
                        SchematicElement.label(x: 173, y: 101, text: "×\(SIFormat.sig(gainNow))")
                        SchematicElement.label(x: 291, y: 101, text: "读数 \(code)", color: clipped ? LabTheme.Trace.power : nil)
                    }
                    .accessibilityLabel("信号链：温度经 LM35 变成电压，放大后送进 ADC")

                    LabPlotView(
                        x: PlotAxis(min: 0, max: Self.tFull, label: "温度 (°C)"),
                        y: PlotAxis(min: 0, max: 4, label: "电压 (V)"),
                        series: [
                            PlotSeries(fn: { _ in Self.vref }, label: "ADC 上限 3.3 V", color: LabTheme.Trace.ref, dashed: true),
                            PlotSeries(fn: { t in t * Self.sensitivity }, label: "传感器输出", color: LabTheme.Trace.second, dashed: true),
                            PlotSeries(fn: { t in min(Self.vref, t * Self.sensitivity * gainNow) }, label: "放大后（进 ADC）", color: LabTheme.Trace.voltage),
                        ],
                        markers: [
                            PlotMarker(x: temp, y: vAdc, label: SIFormat.formatSI(vAdc, unit: "V"), color: clipped ? LabTheme.Trace.power : LabTheme.Trace.voltage)
                        ],
                        height: 200
                    )
                }
            }

            LabControls {
                LabSlider(label: "温度", value: $temp, min: 0, max: Self.tFull, step: 1, format: { "\(Int($0)) °C" })
                LabSlider(label: "放大倍数", value: $gain, min: 1, max: 10, step: 0.1, format: { "\(SIFormat.sig($0)) 倍" }, color: LabTheme.Trace.voltage)
                LabSlider(label: "ADC 位数", value: $bits, min: 8, max: 16, step: 2, format: { "\(Int($0)) 位" })
            }

            LabReadouts {
                LabReadout(label: "传感器输出", value: SIFormat.formatSI(vSensor, unit: "V"), color: LabTheme.Trace.second)
                LabReadout(label: "放大后", value: SIFormat.formatSI(vAdc, unit: "V"), color: LabTheme.Trace.voltage, sub: clipped ? "已饱和" : nil)
                LabReadout(label: "ADC 读数", value: "\(code)", sub: "最大 \(levels - 1)")
                LabReadout(
                    label: "1 格（1 LSB）代表",
                    value: "\(SIFormat.sig(degPerLsb, digits: 2)) °C",
                    sub: "\(SIFormat.formatSI(lsb, unit: "V")) / \(SIFormat.sig(Self.sensitivity * gain * 1000.0)) mV/°C"
                )
            }

            LabNote(tone: tone, text: note)
        }
    }
}
