import SwiftUI

/// A 3.3 V pin switches a 12 V lamp through an NPN transistor: choose the base
/// resistor, watch cutoff / active / saturation.
/// Mirrors `ohmwork/src/widgets/semiconductors/BjtSwitchLab.tsx`.
struct BjtSwitchLab: View {
    private static let vcc: Double = 12
    private static let rLoad: Double = 120
    private static let vbe: Double = 0.7
    private static let vceSat: Double = 0.2
    private static let icSat: Double = (12.0 - 0.2) / 120.0
    private static let pMax: Double = 0.3

    private enum Region {
        case cutoff, active, saturated
    }

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @State private var vin: Double = 3.3
    @State private var rb: Double = 270
    @State private var beta: Double = 200

    /// Any real current gets at least a crawl of dots, so "base flows, collector flows" always reads together.
    private func flow(_ i: Double, scale: Double) -> Double {
        i > 1e-9 ? max(i, scale * 0.005) : 0
    }

    var body: some View {
        let ib = max(0.0, (vin - Self.vbe) / rb)
        let ic = min(beta * ib, Self.icSat)
        let vce = Self.vcc - ic * Self.rLoad
        let pq = vce * ic + (ib > 0 ? Self.vbe * ib : 0)
        let region: Region = ib <= 0 ? .cutoff : (beta * ib < Self.icSat ? .active : .saturated)
        let overdrive = (beta * ib) / Self.icSat
        let brightness = pow(ic / Self.icSat, 2)

        let (tone, note) = buildNote(
            ib: ib,
            ic: ic,
            vce: vce,
            pq: pq,
            region: region,
            overdrive: overdrive
        )

        // The plot is log–log: keep the operating point on the frame even when the currents are tiny or zero.
        let markX = CircuitMath.clamp(ib * 1000.0, min: 0.001, max: 100.0)
        let markY = CircuitMath.clamp(ic * 1000.0, min: 0.1, max: 1000.0)

        let schematicView = SchematicCanvas(width: 300, height: 196) {
            SchematicElement.wire(
                points: [CGPoint(x: 40, y: 130), CGPoint(x: 80, y: 130)],
                current: flow(ib, scale: 0.002),
                scale: 0.002
            )
            SchematicElement.wire(
                points: [CGPoint(x: 140, y: 130), CGPoint(x: 160, y: 130)],
                current: flow(ib, scale: 0.002),
                scale: 0.002
            )
            SchematicElement.wire(
                points: [CGPoint(x: 204, y: 30), CGPoint(x: 204, y: 40)],
                current: flow(ic, scale: 0.03),
                scale: 0.03
            )
            SchematicElement.wire(
                points: [CGPoint(x: 204, y: 160), CGPoint(x: 204, y: 172)],
                current: flow(ic + ib, scale: 0.03),
                scale: 0.03
            )
            SchematicElement.rail(x: 204, y: 30, label: "12 V")
            SchematicElement.lamp(x: 204, y: 70, rot: .r90, brightness: brightness, label: "灯")
            SchematicElement.bjt(
                x: 190,
                y: 130,
                label: "S8050",
                value: "Vce \(SIFormat.fixed(vce, decimals: 1)) V",
                color: (region == .active && pq > Self.pMax * 0.5) ? LabTheme.Trace.power : nil
            )
            SchematicElement.ground(x: 204, y: 172)
            SchematicElement.resistor(
                x: 110,
                y: 130,
                label: "Rb",
                value: SIFormat.formatSI(rb, unit: "Ω")
            )
            SchematicElement.port(
                x: 40,
                y: 130,
                label: "\(SIFormat.fixed(vin, decimals: 2)) V",
                side: .bottom,
                color: LabTheme.Trace.voltage
            )
            SchematicElement.label(x: 40, y: 117, text: "引脚", muted: true)
        }
        .accessibilityLabel("单片机引脚经基极电阻驱动 NPN 三极管，三极管在灯和地之间做开关")

        let plotView = VStack(alignment: .leading, spacing: 4) {
            LabPlotView(
                x: PlotAxis(
                    min: 0.001,
                    max: 100,
                    label: "基极电流 Ib (mA)",
                    log: true,
                    format: { SIFormat.sig($0, digits: 2) }
                ),
                y: PlotAxis(
                    min: 0.1,
                    max: 1000,
                    label: "集电极电流 Ic (mA)",
                    log: true,
                    format: { SIFormat.sig($0, digits: 3) }
                ),
                series: [
                    PlotSeries(
                        fn: { x in min(beta * x, Self.icSat * 1000.0) },
                        label: "Ic = \(Int(beta)) × Ib，到 \(SIFormat.formatSI(Self.icSat, unit: "A")) 封顶",
                        color: LabTheme.Trace.current
                    )
                ],
                markers: [
                    PlotMarker(
                        x: markX,
                        y: markY,
                        label: region == .cutoff ? "截止" : SIFormat.formatSI(ic, unit: "A"),
                        color: LabTheme.Trace.current
                    )
                ],
                lines: [
                    PlotRefLine(
                        x: (Self.icSat * 1000.0) / 10.0,
                        label: "Ib = Ic ÷ 10",
                        color: LabTheme.Trace.good
                    )
                ],
                height: 230
            )
            Text("两条轴都是对数刻度，每一格是 10 倍。斜线段是放大区，平台是饱和区。")
                .font(.caption)
                .foregroundStyle(LabTheme.mutedForeground)
        }

        LabCard(
            title: "三极管开关实验台",
            hint: "3.3 V 的引脚通过 NPN 三极管控制一只 12 V、约 100 mA 的灯。把基极电阻往大拖，看灯什么时候变暗；再把 β 调小试试。",
            onReset: {
                vin = 3.3
                rb = 270
                beta = 200
            }
        ) {
            LabStage {
                if horizontalSizeClass == .regular {
                    HStack(alignment: .center, spacing: 20) {
                        schematicView
                            .frame(width: 300)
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
                    label: "引脚输出电压",
                    value: $vin,
                    min: 0,
                    max: 3.3,
                    step: 0.05,
                    format: { "\(SIFormat.fixed($0, decimals: 2)) V" },
                    color: LabTheme.Trace.voltage
                )
                LabSlider(
                    label: "基极电阻 Rb",
                    value: $rb,
                    min: 100,
                    max: 1e6,
                    unit: "Ω",
                    log: true,
                    snap: .e12
                )
                LabSlider(
                    label: "电流放大倍数 β",
                    value: $beta,
                    min: 50,
                    max: 400,
                    step: 10,
                    format: { "\(Int($0.rounded()))" }
                )
            }

            LabReadouts {
                LabReadout(
                    label: "工作区",
                    value: region == .cutoff ? "截止" : (region == .active ? "放大" : "饱和")
                )
                LabReadout(
                    label: "基极电流 Ib",
                    value: SIFormat.formatSI(ib, unit: "A"),
                    color: LabTheme.Trace.current
                )
                LabReadout(
                    label: "集电极电流 Ic",
                    value: SIFormat.formatSI(ic, unit: "A"),
                    color: LabTheme.Trace.current
                )
                LabReadout(
                    label: "Vce",
                    value: "\(SIFormat.fixed(vce, decimals: 2)) V",
                    color: LabTheme.Trace.voltage
                )
                LabReadout(
                    label: "三极管功耗",
                    value: SIFormat.formatSI(pq, unit: "W"),
                    color: LabTheme.Trace.power
                )
            }

            LabNote(tone: tone, text: note)
        }
    }

    private func buildNote(
        ib: Double,
        ic: Double,
        vce: Double,
        pq: Double,
        region: Region,
        overdrive: Double
    ) -> (LabNoteTone, String) {
        switch region {
        case .cutoff:
            return (
                .neutral,
                "截止：控制电压没超过 0.7 V，基极没有电流，集电极也就没有电流。三极管像一只断开的开关，12 V 全压在它身上，灯不亮。"
            )
        case .active:
            let tone: LabNoteTone = pq > Self.pMax * 0.5 ? .bad : .warn
            let limitNote = pq > Self.pMax * 0.5 ? "，贴片 S8050 的上限才 300 mW" : ""
            return (
                tone,
                "放大区：Ic = β·Ib = \(Int(beta)) × \(SIFormat.formatSI(ib, unit: "A")) = \(SIFormat.formatSI(ic, unit: "A"))，灯没全亮。三极管自己扛着 \(SIFormat.fixed(vce, decimals: 1)) V，发热 \(SIFormat.formatSI(pq, unit: "W"))\(limitNote)。当开关用要避开这个状态：把基极电阻减小。"
            )
        case .saturated:
            if overdrive < 2 {
                return (
                    .warn,
                    "刚好饱和：基极电流只比最低要求多 \(SIFormat.fixed((overdrive - 1) * 100, decimals: 0))%。换一只 β 小一点的管子、天气冷一点，就会掉回放大区。基极电阻还要再小。"
                )
            } else if ib > 0.02 {
                return (
                    .warn,
                    "饱和了，但基极电流有 \(SIFormat.formatSI(ib, unit: "A"))，多数单片机引脚出不了这么多（一般不超过 20 mA）。基极电阻不用这么小。"
                )
            } else if ic / ib > 30 {
                let ratioStr = SIFormat.sig(ic / ib, digits: 2)
                return (
                    .neutral,
                    "饱和，但余量不算多：Ic / Ib ≈ \(ratioStr)。β 是 \(Int(beta)) 的这只管子没问题，换一只 β 低于 \(ratioStr) 的就会掉回放大区。经验做法是把 Ic / Ib 压到 10–20。"
                )
            } else {
                return (
                    .good,
                    "深度饱和：Ic / Ib ≈ \(SIFormat.sig(ic / ib, digits: 2))，基极电流是最低要求的 \(SIFormat.sig(overdrive, digits: 2)) 倍，就算换一只 β 只有 50 的管子也照样导通。Vce 只剩 \(SIFormat.fixed(vce, decimals: 1)) V，灯全亮，三极管只耗 \(SIFormat.formatSI(pq, unit: "W"))。"
                )
            }
        }
    }
}
