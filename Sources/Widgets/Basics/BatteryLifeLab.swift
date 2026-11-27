import SwiftUI

/// Runtime = capacity ÷ load current, energy = capacity × voltage. The line on the log–log plot is the whole trade-off.
struct BatteryLifeLab: View {
    private struct BatteryPreset: Identifiable, Hashable {
        let id: String
        let label: String
        let cap: Double
        let volt: Double
    }

    private static let presets: [BatteryPreset] = [
        BatteryPreset(id: "cr2032", label: "CR2032", cap: 220, volt: 3),
        BatteryPreset(id: "aa", label: "5 号", cap: 2500, volt: 1.5),
        BatteryPreset(id: "18650", label: "18650", cap: 3000, volt: 3.7),
        BatteryPreset(id: "bank", label: "充电宝", cap: 10000, volt: 3.7),
    ]

    private static let hoursPerYear: Double = 8760

    private static let timeTicks: [(Double, String)] = [
        (1.0 / 60.0, "1 分钟"),
        (1.0, "1 小时"),
        (24.0, "1 天"),
        (720.0, "30 天"),
        (8760.0, "1 年"),
        (87600.0, "10 年"),
        (876000.0, "100 年"),
    ]

    @State private var cap: Double = 3000   // mAh
    @State private var volt: Double = 3.7   // V
    @State private var load: Double = 0.1   // A

    var body: some View {
        let hours = cap / (load * 1000.0)
        let energy = (cap / 1000.0) * volt // Wh
        let power = volt * load            // W
        let matchedPreset = Self.presets.first { $0.cap == cap && $0.volt == volt }

        let presetBinding = Binding<String?>(
            get: { matchedPreset?.id },
            set: { id in
                guard let id, let b = Self.presets.first(where: { $0.id == id }) else { return }
                cap = b.cap
                volt = b.volt
            }
        )

        let (tone, note) = buildNote(presetId: matchedPreset?.id, hours: hours, energy: energy, power: power)

        LabCard(
            title: "电池续航估算",
            hint: "选一种电池，再拖动负载电流。电流每小 10 倍，续航就长 10 倍。",
            onReset: {
                cap = 3000
                volt = 3.7
                load = 0.1
            }
        ) {
            LabStage {
                LabPlotView(
                    x: PlotAxis(
                        min: 0.01,
                        max: 2000,
                        label: "负载电流 (mA)",
                        log: true,
                        format: { SIFormat.sig($0, digits: 3) }
                    ),
                    y: PlotAxis(
                        min: 1.0 / 60.0,
                        max: 3e6,
                        label: "续航时间",
                        log: true,
                        ticks: Self.timeTicks.map(\.0),
                        format: Self.timeLabel
                    ),
                    series: [
                        PlotSeries(
                            fn: { x in cap / x },
                            label: "\(SIFormat.sig(cap, digits: 3)) mAh 电池的续航",
                            color: LabTheme.Trace.second
                        )
                    ],
                    markers: [
                        PlotMarker(
                            x: load * 1000.0,
                            y: hours,
                            label: Self.duration(hours),
                            color: LabTheme.Trace.second
                        )
                    ],
                    height: 230
                )
            }

            LabControls {
                LabSegmented(
                    "常见电池",
                    selection: presetBinding,
                    options: Self.presets.map { (Optional($0.id), $0.label) }
                )
                LabSlider(label: "负载电流", value: $load, min: 0.00001, max: 2, unit: "A", log: true, color: LabTheme.Trace.current)
                LabSlider(
                    label: "电池容量",
                    value: $cap,
                    min: 100,
                    max: 20000,
                    format: { "\(SIFormat.sig($0, digits: 3)) mAh" },
                    log: true
                )
                LabSlider(label: "电池电压", value: $volt, min: 1.2, max: 12, step: 0.1, unit: "V", color: LabTheme.Trace.voltage)
            }

            LabReadouts {
                LabReadout(
                    label: "续航 = 容量 ÷ 电流",
                    value: Self.duration(hours),
                    sub: hours >= 48 ? "\(SIFormat.sig(hours, digits: 3)) 小时" : nil
                )
                LabReadout(label: "电池能量 = 容量 × 电压", value: SIFormat.formatSI(energy, unit: "Wh"))
                LabReadout(label: "负载功率 = 电压 × 电流", value: SIFormat.formatSI(power, unit: "W"), color: LabTheme.Trace.power)
            }

            LabNote(tone: tone, text: note)
        }
    }

    private func buildNote(presetId: String?, hours: Double, energy: Double, power: Double) -> (LabNoteTone, String) {
        let (n, unit) = Self.durationParts(hours)
        let sum = "\(SIFormat.sig(cap, digits: 3)) mAh ÷ \(SIFormat.formatSI(load, unit: "A")) = \(n) \(unit)"

        if presetId == "cr2032" && load > 0.003 {
            // Coin cell internal resistance is too high for mA-scale continuous loads.
            return (.warn, "\(sum)，但这只是照公式算的。纽扣电池内阻大，只适合平均电流很小（几 mA 以内）的负载。电流这么大，电压会被拉低，实际放出的容量远小于标称值。")
        }
        if hours < 1 {
            return (.warn, "\(sum)。不到 1 小时就放完。放电这么急，多数电池实际能放出的容量比标称值少，还会明显发热。")
        }
        if hours > 5 * Self.hoursPerYear {
            return (.warn, "\(sum)。这只是算出来的数：电池放着不用也会慢慢掉电（自放电），实际撑不了这么久。")
        }
        return (.neutral, "\(sum)。电池里一共存着 \(SIFormat.formatSI(energy, unit: "Wh")) 的能量，负载每小时用掉 \(SIFormat.formatSI(power, unit: "Wh"))。")
    }

    /// Hours as the unit a person would say: 分钟, 小时, 天, or 年.
    private static func durationParts(_ hours: Double) -> (String, String) {
        if hours < 1 { return (SIFormat.sig(hours * 60.0, digits: 3), "分钟") }
        if hours < 48 { return (SIFormat.sig(hours, digits: 3), "小时") }
        if hours < hoursPerYear { return (SIFormat.sig(hours / 24.0, digits: 3), "天") }
        return (SIFormat.sig(hours / hoursPerYear, digits: 3), "年")
    }

    private static func duration(_ hours: Double) -> String {
        let (n, u) = durationParts(hours)
        return "\(n) \(u)"
    }

    private static func timeLabel(_ hours: Double) -> String {
        timeTicks.first { abs(hours / $0.0 - 1.0) < 1e-9 }?.1 ?? duration(hours)
    }
}
