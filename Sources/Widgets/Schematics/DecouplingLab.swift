import SwiftUI

/// A chip draws a sudden current pulse; the decoupling capacitor and the supply trace
/// decide how far its pin voltage dips.
/// Mirrors `ohmwork/src/widgets/schematics/DecouplingLab.tsx`.
struct DecouplingLab: View {
    private static let v0: Double = 3.3
    private static let rS: Double = 0.3
    private static let cDie: Double = 2e-9
    private static let esr: Double = 0.03
    /// The pulse: starts at 20 ns, 2 ns edges, 40 ns flat top.
    private static let t0: Double = 20e-9
    private static let tr: Double = 2e-9
    private static let tw: Double = 40e-9
    private static let tEnd: Double = 300e-9
    private static let h: Double = 0.02e-9
    private static let perSample = 50
    /// Slider floor that means "no capacitor fitted".
    private static let noneFloor: Double = 1e-9

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @State private var cap: Double = 100e-9
    @State private var l: Double = 10e-9
    @State private var amp: Double = 0.1

    private static func pulse(t: Double, amp: Double) -> Double {
        if t < t0 { return 0 }
        if t < t0 + tr { return amp * (t - t0) / tr }
        if t < t0 + tr + tw { return amp }
        if t < t0 + 2 * tr + tw { return amp * (1.0 - (t - t0 - tr - tw) / tr) }
        return 0
    }

    private static func simulate(c: Double, l: Double, amp: Double) -> (points: [(Double, Double)], min: Double, max: Double) {
        let f: (Double, [Double]) -> [Double] = { t, state in
            let i = state[0]
            let v = state[1]
            let vc = state[2]
            let ic = c > 0 ? (v - vc) / esr : 0.0
            return [
                (v0 - rS * i - v) / l,
                (i - pulse(t: t, amp: amp) - ic) / cDie,
                c > 0 ? ic / c : 0.0,
            ]
        }

        var y = [0.0, v0, v0]
        var t = 0.0
        var minV = v0
        var maxV = v0
        var points: [(Double, Double)] = [(0.0, v0)]
        let steps = Int((tEnd / h).rounded())
        points.reserveCapacity(steps / perSample + 2)

        for k in 1...steps {
            y = CircuitMath.rk4(f, t: t, y: y, h: h)
            t = Double(k) * h
            minV = Swift.min(minV, y[1])
            maxV = Swift.max(maxV, y[1])
            if k % perSample == 0 {
                points.append((t * 1e9, y[1]))
            }
        }
        return (points, minV, maxV)
    }

    var body: some View {
        let none = cap < Self.noneFloor * 1.1
        let c = none ? 0.0 : cap
        let sim = Self.simulate(c: c, l: l, amp: amp)
        let drop = Self.v0 - sim.min
        let over = sim.max - Self.v0
        let share = drop / Self.v0
        let charge = amp * (Self.tw + Self.tr)
        let tone: LabNoteTone = share <= 0.05 ? .good : (share <= 0.1 ? .warn : .bad)

        let note = buildNote(tone: tone, none: none, c: c, drop: drop, share: share, minV: sim.min, maxV: sim.max, over: over)
        let minPoint = sim.points.min { $0.1 < $1.1 } ?? (0.0, sim.min)

        let schematic = SchematicCanvas(width: 320, height: 165) {
            SchematicElement.wire(points: [CGPoint(x: 40, y: 65), CGPoint(x: 40, y: 40), CGPoint(x: 65, y: 40)])
            SchematicElement.wire(points: [CGPoint(x: 125, y: 40), CGPoint(x: 250, y: 40), CGPoint(x: 250, y: 65)])
            SchematicElement.junction(x: 150, y: 40)
            SchematicElement.wire(points: [CGPoint(x: 150, y: 40), CGPoint(x: 150, y: 65)], dashed: none)
            SchematicElement.wire(points: [CGPoint(x: 40, y: 125), CGPoint(x: 40, y: 150), CGPoint(x: 250, y: 150), CGPoint(x: 250, y: 125)])
            SchematicElement.wire(points: [CGPoint(x: 150, y: 125), CGPoint(x: 150, y: 150)], dashed: none)
            SchematicElement.junction(x: 150, y: 150)
            SchematicElement.source(x: 40, y: 95, rot: .r90, label: "稳压器", value: "3.3 V")
            SchematicElement.inductor(x: 95, y: 40, label: "走线电感", value: SIFormat.formatSI(l, unit: "H"))
            SchematicElement.capacitor(x: 150, y: 95, rot: .r90, label: "去耦电容", value: none ? "不装" : SIFormat.formatSI(c, unit: "F"), dim: none)
            SchematicElement.source(x: 250, y: 95, rot: .r90, kind: .current, label: "芯片", value: SIFormat.formatSI(amp, unit: "A"))
            SchematicElement.label(x: 200, y: 32, text: "VDD", color: LabTheme.Trace.voltage, bold: true)
        }
        .accessibilityLabel("稳压器经走线电感给芯片供电，芯片电源脚旁接一只去耦电容到地")

        let plot = LabPlotView(
            x: PlotAxis(min: 0, max: 300, label: "时间 (ns)"),
            y: PlotAxis(min: 2, max: 4.4, label: "芯片电源脚电压 (V)"),
            series: [
                PlotSeries(points: sim.points, label: "电源脚电压", color: LabTheme.Trace.voltage),
                PlotSeries(fn: { _ in Self.v0 * 0.95 }, label: "±5% 界限", color: LabTheme.Trace.ref, dashed: true, width: 1.25),
                PlotSeries(fn: { _ in Self.v0 * 1.05 }, color: LabTheme.Trace.ref, dashed: true, width: 1.25),
            ],
            markers: [
                PlotMarker(x: minPoint.0, y: sim.min, color: LabTheme.Trace.voltage)
            ],
            lines: [
                PlotRefLine(x: Self.t0 * 1e9, label: "开始抽电流")
            ],
            height: 220
        )

        return LabCard(
            title: "去耦电容仿真",
            hint: "芯片在 20 ns 时突然抽一口电流。把去耦电容拖到「不装」，再加大走线电感和电流，看电源脚上的电压。",
            onReset: {
                cap = 100e-9
                l = 10e-9
                amp = 0.1
            }
        ) {
            LabStage {
                if horizontalSizeClass == .regular {
                    HStack(alignment: .center, spacing: 20) {
                        schematic
                            .frame(width: 320)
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
                LabSlider(
                    label: "去耦电容",
                    value: $cap,
                    min: Self.noneFloor,
                    max: 10e-6,
                    format: { v in v < Self.noneFloor * 1.1 ? "不装" : SIFormat.formatSI(v, unit: "F") },
                    log: true
                )
                LabSlider(
                    label: "走线电感",
                    value: $l,
                    min: 1e-9,
                    max: 30e-9,
                    unit: "H",
                    log: true
                )
                LabSlider(
                    label: "脉冲电流",
                    value: $amp,
                    min: 0.01,
                    max: 0.3,
                    step: 0.01,
                    unit: "A",
                    color: LabTheme.Trace.current
                )
            }

            LabReadouts {
                LabReadout(
                    label: "最低电压",
                    value: SIFormat.formatSI(sim.min, unit: "V"),
                    color: LabTheme.Trace.voltage
                )
                LabReadout(
                    label: "最大跌落",
                    value: SIFormat.formatSI(drop, unit: "V"),
                    sub: "3.3 V 的 \(SIFormat.percent(share, decimals: 1))"
                )
                LabReadout(
                    label: "一次抽走的电荷 Q",
                    value: SIFormat.formatSI(charge, unit: "C"),
                    sub: "\(SIFormat.formatSI(amp, unit: "A")) × 42 ns"
                )
                LabReadout(
                    label: "粗估 Q/C",
                    value: none ? "没有电容" : SIFormat.formatSI(charge / c, unit: "V"),
                    sub: "只靠电容供电时的跌落"
                )
            }

            LabNote(tone: tone, text: note)
        }
    }

    private func buildNote(
        tone: LabNoteTone,
        none: Bool,
        c: Double,
        drop: Double,
        share: Double,
        minV: Double,
        maxV: Double,
        over: Double
    ) -> String {
        var text: String
        if tone == .good {
            text = none
                ? "没装去耦电容，但脉冲只有 \(SIFormat.formatSI(amp, unit: "A"))、走线电感只有 \(SIFormat.formatSI(l, unit: "H"))，跌落 \(SIFormat.formatSI(drop, unit: "V"))，还在 5% 以内。电流再大一点就扛不住了。"
                : "\(SIFormat.formatSI(c, unit: "F")) 的电容把这口电流垫上了：电源脚只跌了 \(SIFormat.formatSI(drop, unit: "V"))（\(SIFormat.percent(share, decimals: 1))），芯片感觉不到。"
        } else if tone == .warn {
            text = "电源脚跌了 \(SIFormat.formatSI(drop, unit: "V"))，超过 3.3 V 的 5%。\(none ? "装一只 100 nF 试试。" : "电容再大一些，或者让稳压器离芯片近一点。")"
        } else {
            text = "电源脚跌到 \(SIFormat.formatSI(max(0.0, minV), unit: "V"))，少了 \(SIFormat.percent(share))。\(none ? "电流全靠走线送过来，被电感挡住了。" : "电容太小，垫不住这么大一口电流。")芯片可能复位，ADC 读数也会乱。"
        }
        if over > 0.05 * Self.v0 {
            text += " 电流停下的瞬间，电压还会往上冲到 \(SIFormat.formatSI(maxV, unit: "V"))：这是走线电感和电容在来回振荡。"
        }
        return text
    }
}
