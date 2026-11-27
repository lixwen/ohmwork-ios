import SwiftUI

/// NTC thermistor in a divider: the B equation, the S-shaped output, and why
/// the fixed resistor should match the NTC near the temperature you care about.
/// Mirrors `ohmwork/src/widgets/sensors/NtcLab.tsx`.
struct NtcLab: View {
    /// The classic part: 10 kΩ at 25 °C, B = 3950 K.
    private static let r25: Double = 10_000
    private static let bCoeff: Double = 3950
    private static let t25: Double = 298.15
    private static let vcc: Double = 3.3
    /// 12-bit ADC referenced to the same 3.3 V.
    private static let levels: Double = 4096

    private static let tMin: Double = -20
    private static let tMax: Double = 100
    private static let rColor: Color = LabTheme.Trace.second

    private static let thermistorMarkPath: Path = {
        var p = Path()
        p.move(to: CGPoint(x: 60, y: 81))
        p.addLine(to: CGPoint(x: 82, y: 59))
        p.addLine(to: CGPoint(x: 89, y: 59))
        return p
    }()

    /// NTC resistance at `tc` °C, from the B-parameter equation.
    private static func ntc(_ tc: Double) -> Double {
        r25 * exp(bCoeff * (1.0 / (tc + 273.15) - 1.0 / t25))
    }

    /// Temperature in °C at which the NTC has resistance `r`: the same equation, inverted.
    private static func tempOf(_ r: Double) -> Double {
        1.0 / (1.0 / t25 + log(r / r25) / bCoeff) - 273.15
    }

    /// Divider output: NTC on top, fixed resistor to ground, so the voltage rises with temperature.
    private static func divider(_ tc: Double, rf: Double) -> Double {
        (vcc * rf) / (ntc(tc) + rf)
    }

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @State private var temp: Double = 25
    @State private var rf: Double = 10_000

    var body: some View {
        let r = Self.ntc(temp)
        let v = Self.divider(temp, rf: rf)
        let i = Self.vcc / (r + rf)
        let code = min(Int(Self.levels) - 1, Int(floor((v / Self.vcc) * Self.levels)))
        // what the firmware does: code -> resistance -> temperature
        let rBack = rf * (Self.levels / Double(max(code, 1)) - 1.0)
        let tBack = Self.tempOf(rBack)
        // slope of the output here, in volts per °C, then in ADC codes per °C
        let tk = temp + 273.15
        let slope = (Self.vcc * rf * r * (Self.bCoeff / (tk * tk))) / pow(r + rf, 2.0)
        let codesPerDeg = slope / (Self.vcc / Self.levels)
        let selfHeat = i * i * r
        // the temperature where the NTC equals the fixed resistor (output = half the supply)
        let tEqual = Self.tempOf(rf)

        // one way of printing the sensitivity, so the readout and the sentence below always agree
        let perDeg = codesPerDeg >= 10 ? SIFormat.fixed(codesPerDeg, decimals: 0) : SIFormat.sig(codesPerDeg, digits: 2)
        let hot = selfHeat > 0.5e-3
        let tone: LabNoteTone = (codesPerDeg < 10 || hot) ? .warn : (codesPerDeg >= 30 ? .good : .neutral)
        let main: String
        if codesPerDeg >= 30 {
            main = "这一段最灵敏：温度变 1 °C，ADC 读数变 \(perDeg) 个码，能分辨约 \(SIFormat.sig(1.0 / codesPerDeg, digits: 2)) °C。"
        } else if codesPerDeg >= 10 {
            main = "温度变 1 °C，读数变 \(perDeg) 个码，够用。离「NTC = R」的温度（\(SIFormat.fixed(tEqual, decimals: 0)) °C）越远，曲线越平。"
        } else {
            main = "曲线在这里已经变平：1 °C 只对应 \(perDeg) 个码，分辨率掉到约 \(SIFormat.sig(1.0 / codesPerDeg, digits: 2)) °C。想在这个温度附近测得细，固定电阻要换成接近 NTC 此刻阻值（\(SIFormat.formatSI(r, unit: "Ω"))）的。"
        }
        let heat = hot ? "另外 NTC 自己在耗散 \(SIFormat.formatSI(selfHeat, unit: "W"))：固定电阻太小，电流大，自热会把读数抬高。" : ""

        let rfNow = rf

        let schematic = SchematicCanvas(width: 190, height: 228) {
            SchematicElement.rail(x: 70, y: 34, label: "3.3 V")
            SchematicElement.wire(points: [CGPoint(x: 70, y: 34), CGPoint(x: 70, y: 40)], current: i, scale: 0.002)
            SchematicElement.resistor(
                x: 70, y: 70, rot: .r90,
                label: "NTC",
                value: SIFormat.formatSI(r, unit: "Ω"),
                labelSide: .left,
                color: Self.rColor
            )
            // thermistor mark: a slanted line with a flat tail
            SchematicElement.customPath(path: Self.thermistorMarkPath, stroke: Self.rColor, lineWidth: 1.75)
            SchematicElement.wire(points: [CGPoint(x: 70, y: 100), CGPoint(x: 70, y: 140)], current: i, scale: 0.002)
            SchematicElement.wire(points: [CGPoint(x: 70, y: 120), CGPoint(x: 130, y: 120)])
            SchematicElement.junction(x: 70, y: 120)
            SchematicElement.port(x: 130, y: 120, label: "ADC")
            SchematicElement.label(x: 102, y: 111, text: "\(SIFormat.fixed(v, decimals: 2)) V", color: LabTheme.Trace.voltage)
            SchematicElement.resistor(x: 70, y: 170, rot: .r90, label: "R", value: SIFormat.formatSI(rfNow, unit: "Ω"), labelSide: .left)
            SchematicElement.ground(x: 70, y: 200)
        }
        .accessibilityLabel("NTC 在上、固定电阻在下的分压电路，中点接 ADC")

        let plots = VStack(spacing: 12) {
            LabPlotView(
                x: PlotAxis(min: Self.tMin, max: Self.tMax, label: "温度 (°C)"),
                y: PlotAxis(min: 300, max: 300_000, label: "阻值 (Ω)", log: true),
                series: [
                    PlotSeries(fn: Self.ntc, label: "NTC 阻值（纵轴是对数）", color: Self.rColor),
                    PlotSeries(fn: { _ in rfNow }, label: "固定电阻 R", color: LabTheme.Trace.ref, dashed: true),
                ],
                markers: [
                    PlotMarker(x: temp, y: r, label: SIFormat.formatSI(r, unit: "Ω"), color: Self.rColor)
                ],
                height: 180
            )
            LabPlotView(
                x: PlotAxis(min: Self.tMin, max: Self.tMax, label: "温度 (°C)"),
                y: PlotAxis(min: 0, max: Self.vcc, label: "分压输出 (V)", ticks: [0, 1, 2, 3]),
                series: [
                    PlotSeries(fn: { t in Self.divider(t, rf: rfNow) }, label: "分压输出", color: LabTheme.Trace.voltage)
                ],
                markers: [
                    PlotMarker(x: temp, y: v, label: "\(SIFormat.fixed(v, decimals: 2)) V", color: LabTheme.Trace.voltage)
                ],
                lines: [
                    PlotRefLine(x: tEqual, label: "NTC = R")
                ],
                height: 180
            )
        }

        return LabCard(
            title: "NTC 测温实验台",
            hint: "拖温度，看阻值和分压输出怎么走。再换一换固定电阻 R，看 S 形曲线最陡的那一段搬到哪里。",
            onReset: {
                temp = 25
                rf = 10_000
            }
        ) {
            LabStage {
                if horizontalSizeClass == .regular {
                    HStack(alignment: .center, spacing: 20) {
                        schematic.frame(width: 190)
                        plots
                    }
                } else {
                    VStack(spacing: 14) {
                        schematic
                        plots
                    }
                }
            }

            LabControls {
                LabSlider(label: "温度", value: $temp, min: Self.tMin, max: Self.tMax, step: 1, format: { "\(SIFormat.fixed($0, decimals: 0)) °C" })
                LabSlider(label: "固定电阻 R", value: $rf, min: 1000, max: 100_000, unit: "Ω", log: true, snap: .e12)
            }

            LabReadouts {
                LabReadout(label: "NTC 阻值", value: SIFormat.formatSI(r, unit: "Ω"), color: Self.rColor)
                LabReadout(label: "分压输出", value: "\(SIFormat.fixed(v, decimals: 3)) V", color: LabTheme.Trace.voltage)
                LabReadout(label: "ADC 读数（12 位）", value: "\(code)", sub: "反算温度 \(SIFormat.fixed(tBack, decimals: 2)) °C")
                LabReadout(label: "这里的灵敏度", value: "\(perDeg) 码/°C", sub: "1 个码 ≈ \(SIFormat.sig(1.0 / codesPerDeg, digits: 2)) °C")
                LabReadout(label: "NTC 自热功率", value: SIFormat.formatSI(selfHeat, unit: "W"), color: LabTheme.Trace.power)
            }

            LabNote(tone: tone, text: main + heat)
        }
    }
}
