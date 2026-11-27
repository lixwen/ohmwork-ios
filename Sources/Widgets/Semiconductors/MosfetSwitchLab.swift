import SwiftUI

/// A gate voltage, two kinds of N-MOSFET and a 12 V load: how "on" is the
/// switch, and where does the heat go.
/// Mirrors `ohmwork/src/widgets/semiconductors/MosfetSwitchLab.tsx`.
struct MosfetSwitchLab: View {
    enum Kind: String, Hashable {
        case logic
        case standard

        var spec: (name: String, vth: Double, k: Double, rs: Double) {
            switch self {
            case .logic: return ("逻辑电平管", 1.5, 30, 0.015)
            case .standard: return ("标准管", 3.0, 30, 0.015)
            }
        }
    }

    private enum ChannelState {
        case off, half, on
    }

    private static let vdd: Double = 12

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @State private var vgs: Double = 3.3
    @State private var iLoad: Double = 2
    @State private var kind: Kind = .logic

    private func operate(
        vgs: Double,
        fet: (name: String, vth: Double, k: Double, rs: Double),
        rl: Double
    ) -> (id: Double, vds: Double, state: ChannelState) {
        let vov = vgs - fet.vth
        if vov <= 0 {
            return (0, Self.vdd, .off)
        }
        let rTot = rl + fet.rs
        let idSat = (fet.k / 2.0) * vov * vov
        // Saturation: even carrying idSat, the channel still has more than Vov across it
        if Self.vdd - idSat * rTot >= vov {
            return (idSat, Self.vdd - idSat * rl, .half)
        }
        // Triode: bisect to find the channel voltage where channel current equals load current
        var lo = 0.0
        var hi = min(vov, Self.vdd)
        for _ in 0..<50 {
            let mid = (lo + hi) / 2.0
            if fet.k * (vov * mid - (mid * mid) / 2.0) < (Self.vdd - mid) / rTot {
                lo = mid
            } else {
                hi = mid
            }
        }
        let id = (Self.vdd - (lo + hi) / 2.0) / rTot
        return (id, Self.vdd - id * rl, .on)
    }

    private func rdsAt(
        _ v: Double,
        fet: (name: String, vth: Double, k: Double, rs: Double),
        rl: Double
    ) -> Double {
        let o = operate(vgs: v, fet: fet, rl: rl)
        return o.id > 0 ? o.vds / o.id : .infinity
    }

    var body: some View {
        let fet = kind.spec
        let other = (kind == .logic ? Kind.standard : Kind.logic).spec
        let rl = Self.vdd / iLoad

        let (id, vds, state) = operate(vgs: vgs, fet: fet, rl: rl)
        let rds = id > 0 ? vds / id : .infinity
        let p = vds * id
        let brightness = pow(id / iLoad, 2)

        let (tone, note) = buildNote(fet: fet, rl: rl, id: id, vds: vds, rds: rds, p: p, state: state)

        let schematicView = SchematicCanvas(width: 260, height: 196) {
            SchematicElement.wire(points: [CGPoint(x: 50, y: 130), CGPoint(x: 110, y: 130)])
            SchematicElement.wire(
                points: [CGPoint(x: 154, y: 30), CGPoint(x: 154, y: 40)],
                current: id,
                scale: 2
            )
            SchematicElement.wire(
                points: [CGPoint(x: 154, y: 160), CGPoint(x: 154, y: 172)],
                current: id,
                scale: 2
            )
            SchematicElement.rail(x: 154, y: 30, label: "12 V")
            SchematicElement.lamp(x: 154, y: 70, rot: .r90, brightness: brightness, label: "负载")
            SchematicElement.mosfet(
                x: 140,
                y: 130,
                label: "N-MOS",
                value: "Vds \(vds >= 1 ? "\(SIFormat.fixed(vds, decimals: 1)) V" : SIFormat.formatSI(vds, unit: "V"))",
                color: p >= 1 ? LabTheme.Trace.power : nil
            )
            SchematicElement.ground(x: 154, y: 172)
            SchematicElement.port(
                x: 50,
                y: 130,
                label: "\(SIFormat.fixed(vgs, decimals: 1)) V",
                side: .bottom,
                color: LabTheme.Trace.voltage
            )
            SchematicElement.label(x: 50, y: 117, text: "栅极", muted: true)
        }
        .accessibilityLabel("N 沟道 MOSFET 接在 12 V 负载和地之间做低边开关")

        let plotView = VStack(alignment: .leading, spacing: 4) {
            LabPlotView(
                x: PlotAxis(min: 0, max: 10, label: "栅源电压 Vgs (V)"),
                y: PlotAxis(
                    min: 0.01,
                    max: 1000,
                    label: "D–S 之间的电阻 (Ω)",
                    log: true,
                    format: { v in
                        if !v.isFinite {
                            return v.isNaN ? "—" : "∞"
                        }
                        return v >= 1000 ? "\(SIFormat.sig(v / 1000.0, digits: 3))k" : SIFormat.sig(v, digits: 3)
                    }
                ),
                series: [
                    PlotSeries(
                        fn: { v in rdsAt(v, fet: fet, rl: rl) },
                        label: "\(fet.name)（Vth \(SIFormat.fixed(fet.vth, decimals: 1)) V）",
                        color: LabTheme.Trace.second
                    ),
                    PlotSeries(
                        fn: { v in rdsAt(v, fet: other, rl: rl) },
                        label: "\(other.name)，对比",
                        color: LabTheme.Trace.ref,
                        dashed: true
                    ),
                ],
                markers: [
                    PlotMarker(
                        x: vgs,
                        y: CircuitMath.clamp(rds, min: 0.01, max: 1000),
                        label: state == .off ? "关断" : SIFormat.formatSI(rds, unit: "Ω"),
                        color: LabTheme.Trace.second
                    )
                ],
                lines: [
                    PlotRefLine(y: rl, label: "负载 \(SIFormat.formatSI(rl, unit: "Ω"))")
                ],
                height: 230
            )
            Text("纵轴是对数刻度，每一格是 10 倍。曲线和负载那条线相交的地方，管子发热最厉害。")
                .font(.caption)
                .foregroundStyle(LabTheme.mutedForeground)
        }

        LabCard(
            title: "MOSFET 开关实验台",
            hint: "先把栅极电压停在 3.3 V，切换两种管子对比；再从 0 慢慢往上拖，看 D–S 之间的电阻怎么从无穷大掉到毫欧级。",
            onReset: {
                vgs = 3.3
                iLoad = 2
                kind = .logic
            }
        ) {
            LabStage {
                if horizontalSizeClass == .regular {
                    HStack(alignment: .center, spacing: 20) {
                        schematicView
                            .frame(width: 260)
                        plotView
                    }
                } else {
                    VStack(spacing: 14) {
                        schematicView
                        plotView
                    }
                }
            }

            LabControls {
                LabSlider(
                    label: "栅极电压 Vgs",
                    value: $vgs,
                    min: 0,
                    max: 10,
                    step: 0.1,
                    format: { "\(SIFormat.fixed($0, decimals: 1)) V" },
                    color: LabTheme.Trace.voltage
                )
                LabSlider(
                    label: "负载电流（全开时）",
                    value: $iLoad,
                    min: 0.5,
                    max: 5,
                    step: 0.1,
                    format: { "\(SIFormat.fixed($0, decimals: 1)) A" },
                    color: LabTheme.Trace.current
                )
                LabSegmented(
                    "MOSFET 类型",
                    selection: $kind,
                    options: [
                        (.logic, "逻辑电平管"),
                        (.standard, "标准管"),
                    ]
                )
            }

            LabReadouts {
                LabReadout(
                    label: "状态",
                    value: state == .off ? "关断" : (state == .half ? "半开" : "导通")
                )
                LabReadout(
                    label: "D–S 之间的电阻",
                    value: SIFormat.formatSI(rds, unit: "Ω"),
                    color: LabTheme.Trace.second,
                    sub: state == .on ? "就是 Rds(on)" : (state == .half ? "远大于 Rds(on)" : nil)
                )
                LabReadout(
                    label: "漏极电流 Id",
                    value: SIFormat.formatSI(id, unit: "A"),
                    color: LabTheme.Trace.current
                )
                LabReadout(
                    label: "管子功耗",
                    value: SIFormat.formatSI(p, unit: "W"),
                    color: LabTheme.Trace.power
                )
            }

            LabNote(tone: tone, text: note)
        }
    }

    private func buildNote(
        fet: (name: String, vth: Double, k: Double, rs: Double),
        rl: Double,
        id: Double,
        vds: Double,
        rds: Double,
        p: Double,
        state: ChannelState
    ) -> (LabNoteTone, String) {
        switch state {
        case .off:
            return (
                .neutral,
                "关断：Vgs 没超过阈值电压（\(SIFormat.fixed(fet.vth, decimals: 1)) V），沟道没有形成，D–S 之间不通，负载没有电流。"
            )
        case .half:
            let tone: LabNoteTone = p >= 1 ? .bad : .warn
            let burnNote = p >= 1 ? "，贴片小管子几秒钟就烧毁" : ""
            let advice = (kind == .standard && vgs <= 3.5)
                ? "单片机的 3.3 V 引脚带不动标准管，要换逻辑电平管。"
                : "栅极电压要再高一些。"
            return (
                tone,
                "半开半关：管子只放得过 \(SIFormat.formatSI(id, unit: "A"))，负载本来要 \(SIFormat.formatSI(iLoad, unit: "A"))。12 V 里有 \(SIFormat.fixed(vds, decimals: 1)) V 压在管子上，发热 \(SIFormat.formatSI(p, unit: "W"))\(burnNote)。\(advice)"
            )
        case .on:
            if p >= 1 {
                return (
                    .warn,
                    "导通了，但 Rds(on) 还有 \(SIFormat.formatSI(rds, unit: "Ω"))，\(SIFormat.formatSI(id, unit: "A")) 流过去要发热 \(SIFormat.formatSI(p, unit: "W"))，得加散热片。栅极电压再高一些，或者换 Rds(on) 更小的管子。"
                )
            } else {
                return (
                    .good,
                    "完全导通：Rds(on) 只有 \(SIFormat.formatSI(rds, unit: "Ω"))，比负载的 \(SIFormat.formatSI(rl, unit: "Ω")) 小得多。管子上只掉 \(SIFormat.formatSI(vds, unit: "V"))，发热 \(SIFormat.formatSI(p, unit: "W"))，栅极不需要持续的电流。"
                )
            }
        }
    }
}
