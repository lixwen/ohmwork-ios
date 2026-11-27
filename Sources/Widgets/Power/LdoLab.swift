import SwiftUI

/// A linear regulator as a self-adjusting series resistor: output, heat, efficiency and junction temperature.
/// Mirrors `ohmwork/src/widgets/power/LdoLab.tsx`.
struct LdoLab: View {
    enum Target: String, Hashable {
        case v3_3 = "3.3"
        case v5 = "5"

        var voltage: Double {
            self == .v3_3 ? 3.3 : 5.0
        }
    }

    enum Regulator: String, Hashable {
        case ams1117
        case modern

        /// Dropout voltage: how far the input must stay above the output.
        var dropout: Double {
            self == .ams1117 ? 1.1 : 0.2
        }
    }

    enum Package: String, Hashable {
        case sot23
        case sot223
        case to220

        /// Junction-to-ambient thermal resistance in °C/W, typical order of magnitude on a small board without a heatsink.
        var thetaJA: Double {
            switch self {
            case .sot23: return 250
            case .sot223: return 90
            case .to220: return 60
            }
        }
    }

    private static let ambient: Double = 25
    /// Rated maximum junction temperature, and roughly where thermal shutdown trips.
    private static let tRated: Double = 125
    private static let tShutdown: Double = 150
    /// Most low-dropout CMOS regulators are only rated for about 6 V at the input.
    private static let modernVinMax: Double = 6
    private static let vinMax: Double = 15

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @State private var vin: Double = 12
    @State private var target: Target = .v3_3
    @State private var i: Double = 0.5
    @State private var regulator: Regulator = .ams1117
    @State private var pkg: Package = .sot223

    private static func temp(_ t: Double) -> String {
        "\(Int(t.rounded())) °C"
    }

    var body: some View {
        let vset = target.voltage
        let dropout = regulator.dropout
        let vinMin = vset + dropout
        let regulating = vin >= vinMin
        // below "output + dropout" the pass element is fully on and the output just follows the input down
        let vout = regulating ? vset : max(0.0, vin - dropout)
        let vdrop = vin - vout
        let heat = vdrop * i
        let efficiency = vout / vin
        let theta = pkg.thetaJA
        let tj = Self.ambient + heat * theta
        let rPass = vdrop / i

        let tone: LabNoteTone
        let note: String
        if regulator == .modern && vin > Self.modernVinMax {
            tone = .bad
            note = "大多数低压差的 CMOS LDO 输入耐压只有 \(Int(Self.modernVinMax)) V 左右，接 \(SIFormat.formatSI(vin, unit: "V")) 会直接击穿。输入电压高时要选耐压够的型号，或者先用 DC-DC 降一级。"
        } else if !regulating {
            tone = .warn
            note = "输入 \(SIFormat.formatSI(vin, unit: "V")) 低于「输出 + 压差」= \(SIFormat.formatSI(vinMin, unit: "V"))。调整管已经开到最大也不够，输出掉到 \(SIFormat.formatSI(vout, unit: "V"))，而且输入怎么变它就跟着怎么变，稳压失效。"
        } else if tj > Self.tShutdown {
            tone = .bad
            note = "发热 \(SIFormat.formatSI(heat, unit: "W"))，按热阻估算结温要到 \(Self.temp(tj))。真实芯片到 \(Int(Self.tShutdown)) °C 左右就会过热保护、切断输出，凉下来再接通，电路表现为反复重启。降低输入电压，或者换成 DC-DC。"
        } else if tj > Self.tRated {
            tone = .warn
            note = "结温约 \(Self.temp(tj))，超过了 \(Int(Self.tRated)) °C 的允许工作上限，再热一点就会触发过热保护。换散热更好的封装、加大铜皮，或者减小压降。"
        } else {
            tone = .good
            note = "发热 \(SIFormat.formatSI(heat, unit: "W"))，结温约 \(Self.temp(tj))，可以长期工作。效率 \(SIFormat.percent(efficiency))：输入的每 1 W 里有 \(SIFormat.fixed(1.0 - efficiency, decimals: 2)) W 变成了热。"
        }

        let schematic = SchematicCanvas(width: 280, height: 190) {
            SchematicElement.wire(points: [CGPoint(x: 40, y: 80), CGPoint(x: 40, y: 50), CGPoint(x: 120, y: 50)], current: i, scale: 1)
            SchematicElement.wire(points: [CGPoint(x: 180, y: 50), CGPoint(x: 250, y: 50), CGPoint(x: 250, y: 80)], current: i, scale: 1)
            SchematicElement.wire(points: [CGPoint(x: 250, y: 140), CGPoint(x: 250, y: 170), CGPoint(x: 40, y: 170), CGPoint(x: 40, y: 140)], current: i, scale: 1)
            SchematicElement.source(x: 40, y: 110, rot: .r90, kind: .dc, label: "输入", value: SIFormat.formatSI(vin, unit: "V"))
            SchematicElement.resistor(x: 150, y: 50, variable: true, color: tj > Self.tRated ? LabTheme.Trace.power : nil)
            SchematicElement.label(x: 150, y: 24, text: "调整管")
            SchematicElement.label(x: 150, y: 80, text: "压降 \(SIFormat.formatSI(vdrop, unit: "V"))", muted: true)
            SchematicElement.label(x: 150, y: 96, text: "发热 \(SIFormat.formatSI(heat, unit: "W"))", color: LabTheme.Trace.power)
            SchematicElement.label(x: 215, y: 38, text: SIFormat.formatSI(vout, unit: "V"), color: LabTheme.Trace.voltage)
            SchematicElement.resistor(x: 250, y: 110, rot: .r90, label: "负载", value: SIFormat.formatSI(i, unit: "A"), labelSide: .left)
        }
        .accessibilityLabel("输入电源经过一只自动调节的串联电阻（调整管）给负载供电")

        let plot = LabPlotView(
            x: PlotAxis(min: 0, max: Self.vinMax, label: "输入电压 (V)"),
            y: PlotAxis(min: 0, max: 6.5, label: "输出电压 (V)"),
            series: [
                // stops short of the top band, where the "最低输入" label sits
                PlotSeries(points: [(0, 0), (5.5, 5.5)], label: "输出 = 输入", color: LabTheme.Trace.ref, dashed: true, width: 1.5),
                PlotSeries(points: [(0, 0), (dropout, 0), (vinMin, vset), (Self.vinMax, vset)], label: "稳压器的输出", color: LabTheme.Trace.voltage),
            ],
            markers: [
                PlotMarker(x: vin, y: vout, label: SIFormat.formatSI(vout, unit: "V"), color: LabTheme.Trace.voltage)
            ],
            lines: [
                PlotRefLine(x: vinMin, label: "最低输入 \(SIFormat.formatSI(vinMin, unit: "V"))")
            ],
            height: 220
        )

        return LabCard(
            title: "线性稳压器实验台",
            hint: "初始状态是 12 V 降到 3.3 V、负载 0.5 A。把输入电压往下拖，看发热和结温怎么变；再拖到比输出还低试试。",
            onReset: {
                vin = 12
                target = .v3_3
                i = 0.5
                regulator = .ams1117
                pkg = .sot223
            }
        ) {
            LabStage {
                if horizontalSizeClass == .regular {
                    HStack(alignment: .center, spacing: 20) {
                        schematic
                            .frame(maxWidth: 280)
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
                LabSlider(label: "输入电压", value: $vin, min: 2, max: Self.vinMax, step: 0.1, unit: "V", color: LabTheme.Trace.voltage)
                LabSlider(label: "负载电流", value: $i, min: 0.01, max: 1, step: 0.01, unit: "A", color: LabTheme.Trace.current)
                LabSegmented(
                    "输出电压",
                    selection: $target,
                    options: [
                        (.v3_3, "3.3 V"),
                        (.v5, "5 V"),
                    ]
                )
                LabSegmented(
                    "稳压器的压差",
                    selection: $regulator,
                    options: [
                        (.ams1117, "AMS1117 约 1.1 V"),
                        (.modern, "新型 LDO 约 0.2 V"),
                    ]
                )
                LabSegmented(
                    "封装（热阻为典型量级）",
                    selection: $pkg,
                    options: [
                        (.sot23, "SOT-23"),
                        (.sot223, "SOT-223"),
                        (.to220, "TO-220"),
                    ]
                )
            }

            LabReadouts {
                LabReadout(label: "输出电压", value: SIFormat.formatSI(vout, unit: "V"), color: LabTheme.Trace.voltage)
                LabReadout(
                    label: "发热 (Vin − Vout) × I",
                    value: SIFormat.formatSI(heat, unit: "W"),
                    color: LabTheme.Trace.power,
                    sub: "调整管等效 \(SIFormat.formatSI(rPass, unit: "Ω"))"
                )
                LabReadout(label: "效率 ≈ Vout / Vin", value: SIFormat.percent(efficiency, decimals: 1))
                LabReadout(
                    label: "结温估算",
                    value: Self.temp(tj),
                    sub: "\(Int(Self.ambient)) °C + \(SIFormat.formatSI(heat, unit: "W")) × \(Int(theta)) °C/W"
                )
            }

            LabNote(tone: tone, text: note)
        }
    }
}
