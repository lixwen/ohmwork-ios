import SwiftUI

/// Strain gauges in a Wheatstone bridge: a weight changes 350 Ω by a fraction
/// of an ohm, the bridge turns that into millivolts around zero, and the HX711
/// turns millivolts into hundreds of counts per gram.
/// Mirrors `ohmwork/src/widgets/sensors/WheatstoneLab.tsx`.
struct WheatstoneLab: View {
    /// Foil strain gauge: 350 Ω, gauge factor 2.
    private static let r0: Double = 350
    private static let gf: Double = 2
    /// Bridge excitation (also the HX711's analog supply, so the reading is ratiometric).
    private static let vex: Double = 5
    /// This load cell: 500 με at its rated 5 kg, i.e. 1 mV/V as a full bridge.
    private static let strainPerKg: Double = 100e-6
    private static let ratedKg: Double = 5
    private static let maxKg: Double = 6
    /// HX711, channel A at gain 128: full scale ±0.5 · AVDD / 128 maps to ±2^23.
    private static let hxCountsPerVolt: Double = (128.0 * pow(2.0, 24.0)) / vex
    /// The naive alternative: gauge + fixed resistor as a divider into a 12-bit ADC referenced to 5 V.
    private static let adcLevels: Double = 4096

    private static let stretchColor: Color = LabTheme.Trace.voltage
    private static let squeezeColor: Color = LabTheme.Trace.third

    private enum Mode: String, Hashable, CaseIterable {
        case quarter, half, full

        var label: String {
            switch self {
            case .quarter: return "1/4 桥"
            case .half: return "半桥"
            case .full: return "全桥"
            }
        }

        var name: String {
            switch self {
            case .quarter: return "四分之一桥"
            case .half: return "半桥"
            case .full: return "全桥"
            }
        }

        var gain: Int {
            switch self {
            case .quarter: return 1
            case .half: return 2
            case .full: return 4
            }
        }

        var color: Color {
            switch self {
            case .quarter: return LabTheme.Trace.third
            case .half: return LabTheme.Trace.second
            case .full: return LabTheme.Trace.voltage
            }
        }

        /// How each arm moves: +1 stretched, -1 compressed, 0 a fixed resistor. Order: R1 R2 R3 R4.
        var armSigns: [Int] {
            switch self {
            case .quarter: return [0, 1, 0, 0]
            case .half: return [-1, 1, 0, 0]
            case .full: return [-1, 1, 1, -1]
            }
        }
    }

    private static let groupFormatter: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.maximumFractionDigits = 0
        f.locale = Locale(identifier: "en_US")
        return f
    }()

    private static func group(_ n: Double) -> String {
        groupFormatter.string(from: NSNumber(value: n.rounded())) ?? "\(Int(n.rounded()))"
    }

    private static func deltaR(_ kg: Double) -> Double {
        r0 * gf * strainPerKg * kg
    }

    /// Differential output: left midpoint (between R1 and R2) minus right midpoint (between R3 and R4).
    private static func bridgeOut(_ mode: Mode, kg: Double) -> Double {
        let dr = deltaR(kg)
        let r = mode.armSigns.map { r0 + Double($0) * dr }
        return vex * (r[1] / (r[0] + r[1]) - r[3] / (r[2] + r[3]))
    }

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @State private var kg: Double = 2
    @State private var mode: Mode = .full

    private func armMeta(index: Int, signs: [Int], ohms: [Double]) -> (label: String, value: String, color: Color?) {
        let s = signs[index]
        let label = "R\(index + 1)\(s > 0 ? " 拉伸" : (s < 0 ? " 压缩" : ""))"
        let value = s == 0 ? "\(Int(Self.r0)) Ω" : "\(SIFormat.fixed(ohms[index], decimals: 2)) Ω"
        let color: Color? = s > 0 ? Self.stretchColor : (s < 0 ? Self.squeezeColor : nil)
        return (label, value, color)
    }

    var body: some View {
        let dR = Self.deltaR(kg)
        let signs = mode.armSigns
        let ohms = signs.map { Self.r0 + Double($0) * dR }
        let vOut = Self.bridgeOut(mode, kg: kg)
        let iLeft = Self.vex / (ohms[0] + ohms[1])
        let iRight = Self.vex / (ohms[2] + ohms[3])
        let counts = vOut * Self.hxCountsPerVolt
        let countsPerGram = Self.bridgeOut(mode, kg: 0.001) * Self.hxCountsPerVolt
        let dividerCode = min(Int(Self.adcLevels) - 1, Int(floor(((Self.r0 + dR) / (2.0 * Self.r0 + dR)) * Self.adcLevels + 1e-9)))
        let dividerMoved = dividerCode - Int(Self.adcLevels) / 2

        let r1 = armMeta(index: 0, signs: signs, ohms: ohms)
        let r2 = armMeta(index: 1, signs: signs, ohms: ohms)
        let r3 = armMeta(index: 2, signs: signs, ohms: ohms)
        let r4 = armMeta(index: 3, signs: signs, ohms: ohms)

        let overload = kg > Self.ratedKg
        let note: String
        if overload {
            note = "超过了额定的 \(Int(Self.ratedKg)) kg：金属弹性体可能留下永久变形，卸掉重物后零点也回不去。选称重传感器要留余量。"
        } else if kg == 0 {
            note = "空载：四个桥臂都是 350 Ω，左右两个中点的电压相等，输出 0 V。这就是电桥平衡。"
        } else {
            let adcMovedText = dividerMoved == 0 ? "还停在 2048，完全看不出来" : "只从 2048 变成 \(dividerCode)"
            note = "\(SIFormat.sig(kg)) kg 只让应变片的阻值变了 \(SIFormat.percent(dR / Self.r0, decimals: 3))（\(SIFormat.formatSI(dR, unit: "Ω"))）。直接分压再用 12 位 ADC 读，读数\(adcMovedText)；\(mode.name)配上 HX711，同样的变化是 \(Self.group(counts)) 个计数。"
        }

        let schematic = SchematicCanvas(width: 300, height: 228) {
            SchematicElement.rail(x: 150, y: 40, label: "5 V")
            SchematicElement.wire(points: [CGPoint(x: 150, y: 40), CGPoint(x: 90, y: 40), CGPoint(x: 90, y: 50)], current: iLeft, scale: 0.01)
            SchematicElement.wire(points: [CGPoint(x: 150, y: 40), CGPoint(x: 210, y: 40), CGPoint(x: 210, y: 50)], current: iRight, scale: 0.01)
            SchematicElement.junction(x: 150, y: 40)

            SchematicElement.resistor(x: 90, y: 80, rot: .r90, label: r1.label, value: r1.value, labelSide: .left, color: r1.color)
            SchematicElement.wire(points: [CGPoint(x: 90, y: 110), CGPoint(x: 90, y: 130)], current: iLeft, scale: 0.01)
            SchematicElement.resistor(x: 90, y: 160, rot: .r90, label: r2.label, value: r2.value, labelSide: .left, color: r2.color)

            SchematicElement.resistor(x: 210, y: 80, rot: .r90, label: r3.label, value: r3.value, color: r3.color)
            SchematicElement.wire(points: [CGPoint(x: 210, y: 110), CGPoint(x: 210, y: 130)], current: iRight, scale: 0.01)
            SchematicElement.resistor(x: 210, y: 160, rot: .r90, label: r4.label, value: r4.value, color: r4.color)

            SchematicElement.wire(points: [CGPoint(x: 90, y: 120), CGPoint(x: 120, y: 120)])
            SchematicElement.wire(points: [CGPoint(x: 180, y: 120), CGPoint(x: 210, y: 120)])
            SchematicElement.junction(x: 90, y: 120)
            SchematicElement.junction(x: 210, y: 120)
            SchematicElement.meter(x: 150, y: 120, letter: "V", label: "差分输出", value: SIFormat.formatSI(vOut, unit: "V"))
            SchematicElement.label(x: 106, y: 113, text: "+")
            SchematicElement.label(x: 194, y: 113, text: "−")

            SchematicElement.wire(points: [CGPoint(x: 90, y: 190), CGPoint(x: 90, y: 200), CGPoint(x: 150, y: 200)], current: iLeft, scale: 0.01)
            SchematicElement.wire(points: [CGPoint(x: 210, y: 190), CGPoint(x: 210, y: 200), CGPoint(x: 150, y: 200)], current: iRight, scale: 0.01)
            SchematicElement.junction(x: 150, y: 200)
            SchematicElement.ground(x: 150, y: 200)
        }
        .accessibilityLabel("四个电阻组成的惠斯通电桥，两个中点之间接电压表")

        let plotSeries = Mode.allCases.map { m in
            PlotSeries(
                fn: { x in Self.bridgeOut(m, kg: x) * 1000.0 },
                label: m.label,
                color: m.color,
                dashed: m != mode,
                width: m == mode ? 2.5 : 1.5
            )
        }

        let plot = LabPlotView(
            x: PlotAxis(min: 0, max: Self.maxKg, label: "重量 (kg)"),
            y: PlotAxis(min: 0, max: 8, label: "电桥输出 (mV)"),
            series: plotSeries,
            markers: [
                PlotMarker(x: kg, y: vOut * 1000.0, label: SIFormat.formatSI(vOut, unit: "V"), color: mode.color)
            ],
            lines: [
                PlotRefLine(x: Self.ratedKg, label: "额定 5 kg")
            ],
            height: 228
        )

        return LabCard(
            title: "电桥称重实验台",
            hint: "加重量，看应变片的阻值只动了小数点后面，电桥却给出清楚的毫伏信号。再切换接法，比一比灵敏度。",
            onReset: {
                kg = 2
                mode = .full
            }
        ) {
            LabStage {
                if horizontalSizeClass == .regular {
                    HStack(alignment: .center, spacing: 20) {
                        schematic.frame(width: 300)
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
                LabSlider(label: "重量", value: $kg, min: 0, max: Self.maxKg, step: 0.05, format: { "\(SIFormat.sig($0)) kg" })
                LabSegmented("电桥接法", selection: $mode, options: Mode.allCases.map { ($0, $0.label) })
            }

            LabReadouts {
                LabReadout(
                    label: "受拉应变片的阻值",
                    value: "\(SIFormat.fixed(Self.r0 + dR, decimals: 2)) Ω",
                    color: Self.stretchColor,
                    sub: "只变了 \(SIFormat.percent(dR / Self.r0, decimals: 3))"
                )
                LabReadout(
                    label: "电桥差分输出",
                    value: SIFormat.formatSI(vOut, unit: "V"),
                    sub: "灵敏度是 1/4 桥的 \(mode.gain) 倍"
                )
                LabReadout(
                    label: "HX711 读数（×128，24 位）",
                    value: Self.group(counts),
                    sub: "每克约 \(SIFormat.fixed(countsPerGram, decimals: 0)) 个计数"
                )
                LabReadout(
                    label: "直接分压 + 12 位 ADC",
                    value: "\(dividerCode)",
                    sub: dividerMoved == 0 ? "和空载一样，没变" : "比空载多 \(dividerMoved) 个码"
                )
            }

            LabNote(tone: overload ? .warn : .neutral, text: note)
        }
    }
}
