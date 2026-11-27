import SwiftUI

/// The shunt regulator everyone builds first: output follows the input up to 5.1 V,
/// then holds — as long as the zener keeps some current.
/// Mirrors `ohmwork/src/widgets/semiconductors/ZenerLab.tsx`.
struct ZenerLab: View {
    private static let vz: Double = 5.1
    private static let slope: Double = 0.1
    private static let isZ: Double = 5e-3 * exp(-5.1 / 0.1)
    private static let pMax: Double = 0.5

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @State private var vin: Double = 9
    @State private var r: Double = 330
    @State private var loaded: Bool = false
    @State private var rl: Double = 1000

    private func regulate(vin: Double, r: Double, rl: Double?) -> (vout: Double, iz: Double, il: Double, ir: Double, open: Double) {
        let vth = rl.map { (vin * $0) / (r + $0) } ?? vin
        let rth = rl.map { (r * $0) / (r + $0) } ?? r
        let (vd, id) = CircuitMath.solveDiodeLoop(vs: vth, r: rth, is: Self.isZ, nVt: Self.slope)
        return (
            vout: vd,
            iz: id,
            il: rl.map { vd / $0 } ?? 0,
            ir: (vin - vd) / r,
            open: vth
        )
    }

    var body: some View {
        let load: Double? = loaded ? rl : nil
        let res = regulate(vin: vin, r: r, rl: load)
        let pz = res.vout * res.iz
        let hot = pz > Self.pMax
        let regulating = res.iz >= 1e-3

        let (tone, note) = buildNote(res: res, pz: pz, hot: hot, regulating: regulating)

        let schematicView = SchematicCanvas(width: 320, height: 190) {
            SchematicElement.wire(
                points: [CGPoint(x: 40, y: 80), CGPoint(x: 40, y: 50), CGPoint(x: 90, y: 50)],
                current: res.ir,
                scale: 0.03
            )
            SchematicElement.wire(
                points: [CGPoint(x: 150, y: 50), CGPoint(x: 200, y: 50)],
                current: res.ir,
                scale: 0.03
            )
            SchematicElement.wire(
                points: [CGPoint(x: 200, y: 50), CGPoint(x: 200, y: 80)],
                current: res.iz,
                scale: 0.03
            )
            SchematicElement.wire(
                points: [CGPoint(x: 200, y: 140), CGPoint(x: 200, y: 170)],
                current: res.iz,
                scale: 0.03
            )
            SchematicElement.wire(
                points: [CGPoint(x: 200, y: 170), CGPoint(x: 40, y: 170), CGPoint(x: 40, y: 140)],
                current: res.ir,
                scale: 0.03
            )
            if loaded {
                SchematicElement.wire(
                    points: [CGPoint(x: 200, y: 50), CGPoint(x: 270, y: 50), CGPoint(x: 270, y: 80)],
                    current: res.il,
                    scale: 0.03
                )
                SchematicElement.wire(
                    points: [CGPoint(x: 270, y: 140), CGPoint(x: 270, y: 170), CGPoint(x: 200, y: 170)],
                    current: res.il,
                    scale: 0.03
                )
                SchematicElement.resistor(
                    x: 270,
                    y: 110,
                    rot: .r90,
                    label: "负载",
                    value: SIFormat.formatSI(rl, unit: "Ω"),
                    labelSide: .left
                )
            } else {
                SchematicElement.wire(points: [CGPoint(x: 200, y: 50), CGPoint(x: 270, y: 50)])
                SchematicElement.port(x: 270, y: 50)
            }
            SchematicElement.junction(x: 200, y: 50)
            SchematicElement.junction(x: 200, y: 170)
            SchematicElement.battery(
                x: 40,
                y: 110,
                rot: .r90,
                label: "输入",
                value: "\(SIFormat.fixed(vin, decimals: 1)) V"
            )
            SchematicElement.resistor(
                x: 120,
                y: 50,
                label: "R",
                value: SIFormat.formatSI(r, unit: "Ω")
            )
            SchematicElement.diode(
                x: 200,
                y: 110,
                rot: .r270,
                variant: .zener,
                label: "稳压管",
                value: "5.1 V",
                labelSide: .left,
                color: hot ? LabTheme.Trace.power : nil
            )
            SchematicElement.label(
                x: 236,
                y: 36,
                text: "输出 \(SIFormat.fixed(res.vout, decimals: 2)) V",
                color: LabTheme.Trace.voltage
            )
        }
        .accessibilityLabel("输入电源经串联电阻接到稳压管，负载并联在稳压管两端")

        let plotView = LabPlotView(
            x: PlotAxis(min: 0, max: 15, label: "输入电压 (V)"),
            y: PlotAxis(min: 0, max: 8, label: "输出电压 (V)"),
            series: [
                PlotSeries(
                    fn: { x in regulate(vin: x, r: r, rl: load).vout },
                    label: "输出电压",
                    color: LabTheme.Trace.voltage
                ),
                PlotSeries(
                    fn: { x in load.map { (x * $0) / (r + $0) } ?? x },
                    label: "去掉稳压管会是多少",
                    color: LabTheme.Trace.ref,
                    dashed: true
                ),
            ],
            markers: [
                PlotMarker(
                    x: vin,
                    y: res.vout,
                    label: "\(SIFormat.fixed(res.vout, decimals: 2)) V",
                    color: LabTheme.Trace.voltage
                )
            ],
            lines: [PlotRefLine(y: Self.vz, label: "5.1 V")],
            height: 220
        )

        LabCard(
            title: "稳压二极管实验台",
            hint: "把输入电压从 0 往上拖，看输出在 5.1 V 附近被「按住」。再接上负载，把负载电阻调小试试。",
            onReset: {
                vin = 9
                r = 330
                loaded = false
                rl = 1000
            }
        ) {
            LabStage {
                if horizontalSizeClass == .regular {
                    HStack(alignment: .center, spacing: 20) {
                        schematicView
                            .frame(width: 320)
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
                    label: "输入电压",
                    value: $vin,
                    min: 0,
                    max: 15,
                    step: 0.1,
                    format: { "\(SIFormat.fixed($0, decimals: 1)) V" },
                    color: LabTheme.Trace.voltage
                )
                LabSlider(
                    label: "串联电阻 R",
                    value: $r,
                    min: 47,
                    max: 4700,
                    unit: "Ω",
                    log: true,
                    snap: .e12
                )
                VStack(alignment: .leading, spacing: 2) {
                    LabToggle(label: "接上负载", isOn: $loaded)
                    Text("并联在稳压管两端")
                        .font(.caption)
                        .foregroundStyle(LabTheme.mutedForeground)
                }
                LabSlider(
                    label: "负载电阻",
                    value: $rl,
                    min: 100,
                    max: 10000,
                    unit: "Ω",
                    log: true,
                    snap: .e12,
                    disabled: !loaded
                )
            }

            LabReadouts {
                LabReadout(
                    label: "输出电压",
                    value: "\(SIFormat.fixed(res.vout, decimals: 2)) V",
                    color: LabTheme.Trace.voltage
                )
                LabReadout(
                    label: "稳压管电流",
                    value: SIFormat.formatSI(res.iz, unit: "A"),
                    color: LabTheme.Trace.current
                )
                LabReadout(
                    label: "稳压管功耗",
                    value: SIFormat.formatSI(pz, unit: "W"),
                    color: LabTheme.Trace.power,
                    sub: "额定 0.5 W"
                )
                LabReadout(
                    label: "负载电流",
                    value: loaded ? SIFormat.formatSI(res.il, unit: "A") : "未接负载"
                )
            }

            LabNote(tone: tone, text: note)
        }
    }

    private func buildNote(
        res: (vout: Double, iz: Double, il: Double, ir: Double, open: Double),
        pz: Double,
        hot: Bool,
        regulating: Bool
    ) -> (LabNoteTone, String) {
        if hot {
            return (
                .bad,
                "稳压管要耗 \(SIFormat.formatSI(pz, unit: "W"))，超过它 0.5 W 的额定功耗，会烧毁。串联电阻太小了，把它加大。"
            )
        } else if regulating {
            let tail = loaded
                ? "，负载拿走 \(SIFormat.formatSI(res.il, unit: "A"))，剩下 \(SIFormat.formatSI(res.iz, unit: "A")) 流过稳压管。"
                : "，全部流过稳压管。"
            return (
                .good,
                "稳压管击穿导通，把输出稳在 \(SIFormat.fixed(res.vout, decimals: 2)) V，多出来的 \(SIFormat.fixed(vin - res.vout, decimals: 2)) V 落在串联电阻上。电阻送来 \(SIFormat.formatSI(res.ir, unit: "A"))\(tail)"
            )
        } else if loaded && vin > Self.vz && res.open < Self.vz + 0.2 {
            return (
                .warn,
                "负载要的电流太多：串联电阻和负载分压后只剩 \(SIFormat.fixed(res.open, decimals: 2)) V，稳压管得不到足够的电流（只有 \(SIFormat.formatSI(res.iz, unit: "A"))），稳不住，输出掉到 \(SIFormat.fixed(res.vout, decimals: 2)) V。把串联电阻减小，或者减轻负载。"
            )
        } else if vin > Self.vz {
            return (
                .warn,
                "稳压管里只有 \(SIFormat.formatSI(res.iz, unit: "A"))，还在击穿曲线的拐弯处，输出（\(SIFormat.fixed(res.vout, decimals: 2)) V）会跟着输入晃。一般要让它保持 1 mA 以上。"
            )
        } else {
            return (
                .neutral,
                "输入不到 5.1 V，稳压管没有击穿，几乎不导通，输出\(loaded ? "由串联电阻和负载分压决定" : "跟着输入走")。"
            )
        }
    }
}
