import SwiftUI

private enum I2cSpeedMode: String, Hashable {
    case std, fast

    var name: String {
        switch self {
        case .std: return "标准模式"
        case .fast: return "快速模式"
        }
    }

    var limitNs: Double {
        switch self {
        case .std: return 1000
        case .fast: return 300
        }
    }
}

/// The rising edge of an I²C line: the pull-up charges the bus capacitance, so
/// the edge is an RC curve. Rise time (30 % → 70 %) must stay under the limit
/// of the chosen speed; too small a resistor instead overloads the drivers.
/// Mirrors `ohmwork/src/widgets/mcu/I2cPullupLab.tsx`.
struct I2cPullupLab: View {
    private static let vdd: Double = 3.3
    /// The I²C spec measures rise time from 30 % to 70 % of VDD: t = RC · ln(0.7 / 0.3) ≈ 0.8473 · RC.
    private static let kRise: Double = log(0.7 / 0.3)
    /// Low level the spec guarantees, and the current a standard / fast-mode device must be able to sink at it.
    private static let vOl: Double = 0.4
    private static let iSinkMax: Double = 3e-3
    /// Time window of the plot, ns.
    private static let tMax: Double = 2000

    @State private var r: Double = 4700
    @State private var cPf: Double = 100
    @State private var mode: I2cSpeedMode = .std

    var body: some View {
        let name = mode.name
        let limit = mode.limitNs
        let tau = r * cPf * 1e-3 // ns: Ω × pF = 1e-12 s
        let t30 = -log(0.7) * tau
        let t70 = -log(0.3) * tau
        let rise = Self.kRise * tau
        let sink = (Self.vdd - Self.vOl) / r
        let slow = rise > limit
        let overload = sink > Self.iSinkMax

        let tone: LabNoteTone
        let note: String
        if overload {
            tone = .bad
            note = "上拉太小：器件拉低总线时要吸收 \(SIFormat.formatSI(sink, unit: "A"))，超过规范的 3 mA，低电平可能压不到 0.4 V 以下。"
        } else if slow {
            tone = .warn
            note = "上升时间 \(SIFormat.formatSI(rise * 1e-9, unit: "s"))，超过\(name)的 \(Int(limit)) ns 上限：电平还没爬过高电平门限，时钟就该变了。减小上拉电阻，或者降低速率。"
        } else {
            tone = .good
            note = "上升时间 \(SIFormat.formatSI(rise * 1e-9, unit: "s"))，在\(name)的 \(Int(limit)) ns 以内；拉低时灌电流 \(SIFormat.formatSI(sink, unit: "A"))，也没超过 3 mA。这组取值可以用。"
        }

        return LabCard(
            title: "上拉电阻与上升沿",
            hint: "器件一松手，上拉电阻就给总线电容充电。调电阻和电容，看上升沿有多慢。",
            onReset: {
                r = 4700
                cPf = 100
                mode = .std
            }
        ) {
            LabStage {
                VStack(alignment: .leading, spacing: 8) {
                    LabPlotView(
                        x: PlotAxis(min: 0, max: Self.tMax, label: "时间 (ns)", format: { "\(Int($0.rounded()))" }),
                        y: PlotAxis(min: 0, max: 4.2, label: "SCL 电压 (V)", ticks: [0, 1, 2, 3, 4]),
                        series: [
                            PlotSeries(
                                fn: { t in Self.vdd * (1.0 - exp(-t / tau)) },
                                label: "松手后的上升沿",
                                color: LabTheme.Trace.voltage
                            )
                        ],
                        markers: [
                            PlotMarker(x: t30, y: 0.3 * Self.vdd, color: LabTheme.Trace.voltage),
                            PlotMarker(x: t70, y: 0.7 * Self.vdd, color: LabTheme.Trace.voltage),
                        ],
                        lines: [
                            PlotRefLine(y: 0.7 * Self.vdd, label: "70%"),
                            PlotRefLine(y: 0.3 * Self.vdd, label: "30%"),
                            PlotRefLine(x: t30 + limit, label: "最迟在这里到 70%", color: slow ? LabTheme.Trace.power : LabTheme.Trace.good),
                        ],
                        height: 220
                    )

                    Text("两个圆点是电压升到 30% 和 70% 的时刻，它们之间的间隔就是上升时间。")
                        .font(.caption)
                        .foregroundStyle(LabTheme.mutedForeground)
                }
            }

            LabControls {
                LabSlider(label: "上拉电阻", value: $r, min: 470, max: 22000, unit: "Ω", log: true, snap: .e12)
                LabSlider(
                    label: "总线电容",
                    value: $cPf,
                    min: 10,
                    max: 400,
                    step: 10,
                    format: { "\(Int($0.rounded())) pF" }
                )
                LabSegmented("速率", selection: $mode, options: [
                    (.std, "100 kHz"),
                    (.fast, "400 kHz"),
                ])
            }

            LabReadouts {
                LabReadout(
                    label: "上升时间 ≈ 0.8473 RC",
                    value: SIFormat.formatSI(rise * 1e-9, unit: "s"),
                    color: LabTheme.Trace.voltage
                )
                LabReadout(
                    label: "\(name)上限",
                    value: "\(Int(limit)) ns",
                    color: slow ? LabTheme.Trace.power : LabTheme.Trace.good,
                    sub: slow ? "超了" : "满足"
                )
                LabReadout(
                    label: "拉低时的灌电流",
                    value: SIFormat.formatSI(sink, unit: "A"),
                    color: LabTheme.Trace.current,
                    sub: overload ? "超过 3 mA" : "上限 3 mA"
                )
            }

            LabNote(tone: tone, text: note)
        }
    }
}
