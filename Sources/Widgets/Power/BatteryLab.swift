import SwiftUI

/// A lithium-ion cell discharging into a constant-current load: terminal voltage against capacity drawn.
/// Mirrors `ohmwork/src/widgets/power/BatteryLab.tsx`.
struct BatteryLab: View {
    private static let steps: Int = 400
    private static let capacityMax: Double = 5000

    private struct Discharge {
        /// [discharged capacity in mAh, volts]
        let open: [(Double, Double)]
        let loaded: [(Double, Double)]
        /// Capacity delivered before the terminal voltage reaches the cut-off, mAh.
        let delivered: Double
        /// Energy delivered, Wh.
        let energy: Double
    }

    @State private var current: Double = 1
    @State private var capacity: Double = 2500
    @State private var r: Double = 0.08

    /// Terminal voltage = open-circuit voltage(state of charge) − I × r, followed
    /// from full until it reaches the cut-off voltage. The area under the loaded
    /// curve is the energy the load actually gets.
    private static func discharge(capacity: Double, current: Double, r: Double) -> Discharge {
        var open: [(Double, Double)] = []
        var loaded: [(Double, Double)] = []
        open.reserveCapacity(steps + 1)
        loaded.reserveCapacity(steps + 1)

        var delivered = 0.0
        var energy = 0.0
        var done = false
        var prevV = 0.0
        var prevX = 0.0

        for k in 0...steps {
            let soc = 1.0 - Double(k) / Double(steps)
            let ocv = BatteryModel.openCircuitVoltage(soc)
            let v = ocv - current * r
            let x = (1.0 - soc) * capacity
            open.append((x, ocv))
            if !done {
                if v <= BatteryModel.vCutoff {
                    if k > 0 {
                        // the exact point where the curve crosses the cut-off line
                        let xCut = prevX + ((prevV - BatteryModel.vCutoff) / (prevV - v)) * (x - prevX)
                        loaded.append((xCut, BatteryModel.vCutoff))
                        energy += (((prevV + BatteryModel.vCutoff) / 2.0) * (xCut - prevX)) / 1000.0
                        delivered = xCut
                    }
                    done = true
                } else {
                    loaded.append((x, v))
                    if k > 0 {
                        energy += (((prevV + v) / 2.0) * (x - prevX)) / 1000.0
                    }
                    delivered = x
                }
            }
            prevV = v
            prevX = x
        }
        return Discharge(open: open, loaded: loaded, delivered: delivered, energy: energy)
    }

    var body: some View {
        let sim = Self.discharge(capacity: capacity, current: current, r: r)
        let cRate = current / (capacity / 1000.0)
        let sag = current * r
        let heat = current * current * r
        let fraction = sim.delivered / capacity
        let hours = sim.delivered / 1000.0 / current
        let dead = sim.delivered <= 0
        let average = dead ? 0.0 : sim.energy / (sim.delivered / 1000.0)

        let tone: LabNoteTone
        let note: String
        if dead {
            tone = .bad
            note = "\(SIFormat.formatSI(current, unit: "A")) 流过 \(SIFormat.formatSI(r, unit: "Ω")) 的内阻，压降就有 \(SIFormat.formatSI(sag, unit: "V"))。一接上负载，端电压立刻低于 \(SIFormat.fixed(BatteryModel.vCutoff, decimals: 1)) V 的截止电压，保护板会马上切断，一点电也放不出来。"
        } else if fraction < 0.9 {
            tone = .warn
            note = "内阻上的压降 \(SIFormat.formatSI(sag, unit: "V")) 让端电压提前碰到截止线，只放出了标称容量的 \(SIFormat.percent(fraction))。剩下的电还在电池里，只是这么大的电流取不出来。"
        } else if cRate > 2 {
            tone = .warn
            note = "\(SIFormat.sig(cRate, digits: 2))C 放电，超过了容量型电芯常见的 1C–2C 上限，要用动力型电芯才行。内阻发热 \(SIFormat.formatSI(heat, unit: "W"))，电池会明显发烫。"
        } else {
            tone = .neutral
            note = "带上负载后，端电压整体比空载低 \(SIFormat.formatSI(sag, unit: "V"))（内阻发热 \(SIFormat.formatSI(heat, unit: "W"))）。到 \(SIFormat.fixed(BatteryModel.vCutoff, decimals: 1)) V 截止时放出了标称容量的 \(SIFormat.percent(fraction))。"
        }

        return LabCard(
            title: "锂电池放电曲线",
            hint: "加大负载电流或内阻，看端电压曲线怎么整体下沉，又在哪里提前碰到 3.0 V 截止线。",
            onReset: {
                current = 1
                capacity = 2500
                r = 0.08
            }
        ) {
            LabStage {
                LabPlotView(
                    x: PlotAxis(
                        min: 0,
                        max: Self.capacityMax,
                        label: "已放出的容量 (mAh)",
                        ticks: [0, 1000, 2000, 3000, 4000, 5000],
                        format: { "\(Int($0.rounded()))" }
                    ),
                    y: PlotAxis(
                        min: 2.8,
                        max: 4.4,
                        label: "电压 (V)",
                        format: { SIFormat.fixed($0, decimals: 2) }
                    ),
                    series: [
                        PlotSeries(points: sim.open, label: "空载电压（开路）", color: LabTheme.Trace.ref, dashed: true, width: 1.5),
                        PlotSeries(points: sim.loaded, label: "带负载的端电压", color: LabTheme.Trace.voltage),
                    ],
                    markers: dead ? [] : [
                        PlotMarker(
                            x: sim.delivered,
                            y: BatteryModel.vCutoff,
                            label: "\(Int(sim.delivered.rounded())) mAh",
                            color: LabTheme.Trace.voltage
                        )
                    ],
                    lines: [
                        PlotRefLine(
                            y: BatteryModel.vCutoff,
                            label: "截止电压 \(SIFormat.fixed(BatteryModel.vCutoff, decimals: 1)) V",
                            color: LabTheme.Trace.power
                        )
                    ],
                    height: 250
                )
            }

            LabControls {
                LabSlider(
                    label: "负载电流",
                    value: $current,
                    min: 0.05,
                    max: 10,
                    format: { v in
                        "\(SIFormat.formatSI(v, unit: "A"))（\(SIFormat.sig(v / (capacity / 1000.0), digits: 2))C）"
                    },
                    log: true,
                    color: LabTheme.Trace.current
                )
                LabSlider(
                    label: "电池容量",
                    value: $capacity,
                    min: 500,
                    max: Self.capacityMax,
                    step: 100,
                    format: { v in "\(Int(v.rounded())) mAh" }
                )
                LabSlider(
                    label: "电池内阻",
                    value: $r,
                    min: 0.02,
                    max: 0.5,
                    unit: "Ω",
                    log: true
                )
            }

            LabReadouts {
                LabReadout(label: "续航时间", value: BatteryModel.formatHours(hours))
                LabReadout(
                    label: "放出的容量",
                    value: "\(Int(sim.delivered.rounded())) mAh",
                    sub: "标称容量的 \(SIFormat.percent(fraction))"
                )
                LabReadout(
                    label: "平均电压",
                    value: dead ? "—" : "\(SIFormat.fixed(average, decimals: 2)) V",
                    color: LabTheme.Trace.voltage
                )
                LabReadout(
                    label: "放出的能量",
                    value: SIFormat.formatSI(sim.energy, unit: "Wh"),
                    sub: "平均电压 × 容量"
                )
            }

            LabNote(tone: tone, text: note)
        }
    }
}
