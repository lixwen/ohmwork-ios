import SwiftUI

/// A source (either polarity) behind a resistor feeds a diode: the I–V curve,
/// the load line and where they meet.
/// Mirrors `ohmwork/src/widgets/semiconductors/DiodeCurveLab.tsx`.
struct DiodeCurveLab: View {
    enum Kind: String, Hashable {
        case si
        case schottky

        var spec: (name: String, variant: DiodeVariant, isat: Double, nVt: Double) {
            switch self {
            case .si:
                // 1N4148 SPICE model (Is 2.5 nA, n 1.75 → n·Vt 45 mV)
                return ("硅二极管", .diode, 2.5e-9, 0.045)
            case .schottky:
                // Generic small rectifier: lower forward drop, 200× leakage
                return ("肖特基", .schottky, 5e-7, 0.028)
            }
        }
    }

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @State private var vs: Double = 5
    @State private var r: Double = 330
    @State private var kind: Kind = .si

    private func fromAxis(_ u: Double) -> Double {
        u < 0 ? u * 10.0 : u
    }

    private func toAxis(_ v: Double) -> Double {
        v < 0 ? v / 10.0 : v
    }

    var body: some View {
        let d = kind.spec
        let (vd, id) = CircuitMath.solveDiodeLoop(vs: vs, r: r, is: d.isat, nVt: d.nVt)
        let vr = vs - vd
        let pr = id * id * r
        let conducting = id > 2e-4
        let hotResistor = pr > 0.25

        let (tone, note) = buildNote(
            d: d,
            vd: vd,
            id: id,
            vr: vr,
            pr: pr,
            conducting: conducting,
            hotResistor: hotResistor
        )

        let schematicView = SchematicCanvas(width: 280, height: 190) {
            SchematicElement.wire(
                points: [CGPoint(x: 40, y: 70), CGPoint(x: 40, y: 40), CGPoint(x: 105, y: 40)],
                current: id,
                scale: 0.05
            )
            SchematicElement.wire(
                points: [CGPoint(x: 165, y: 40), CGPoint(x: 230, y: 40), CGPoint(x: 230, y: 70)],
                current: id,
                scale: 0.05
            )
            SchematicElement.wire(
                points: [CGPoint(x: 230, y: 130), CGPoint(x: 230, y: 160), CGPoint(x: 40, y: 160), CGPoint(x: 40, y: 130)],
                current: id,
                scale: 0.05
            )
            SchematicElement.battery(
                x: 40,
                y: 100,
                rot: vs >= 0 ? .r90 : .r270,
                label: vs < 0 ? "电源（反接）" : "电源",
                value: "\(SIFormat.fixed(abs(vs), decimals: 1)) V"
            )
            SchematicElement.resistor(
                x: 135,
                y: 40,
                label: "R = \(SIFormat.formatSI(r, unit: "Ω"))"
            )
            SchematicElement.diode(
                x: 230,
                y: 100,
                rot: .r90,
                variant: d.variant,
                label: d.name,
                value: "\(SIFormat.fixed(vd, decimals: 2)) V",
                labelSide: .left
            )
            SchematicElement.label(
                x: 135,
                y: 180,
                text: "I = \(SIFormat.formatSI(id, unit: "A"))",
                color: LabTheme.Trace.current
            )
        }
        .accessibilityLabel("电源经一只电阻接到二极管的回路")

        let plotView = VStack(alignment: .leading, spacing: 4) {
            LabPlotView(
                x: PlotAxis(
                    min: -1,
                    max: 1,
                    label: "二极管两端电压 (V)",
                    ticks: [-1, -0.5, 0, 0.5, 1],
                    format: { SIFormat.sig(fromAxis($0), digits: 2) }
                ),
                y: PlotAxis(
                    min: -20,
                    max: 100,
                    label: "电流 (mA)",
                    ticks: [-20, 0, 20, 40, 60, 80, 100],
                    format: { SIFormat.sig($0, digits: 3) }
                ),
                series: [
                    PlotSeries(
                        fn: { u in
                            let ma = CircuitMath.diodeCurrent(fromAxis(u), is: d.isat, nVt: d.nVt) * 1000.0
                            return ma > 200.0 ? .nan : ma
                        },
                        label: "\(d.name)的伏安特性",
                        color: LabTheme.Trace.current
                    ),
                    PlotSeries(
                        fn: { u in
                            (vs >= 0 ? u >= 0 : u <= 0) ? ((vs - fromAxis(u)) / r) * 1000.0 : .nan
                        },
                        label: "负载线（电源和电阻）",
                        color: LabTheme.Trace.ref,
                        dashed: true
                    ),
                ],
                markers: [
                    PlotMarker(
                        x: toAxis(vd),
                        y: id * 1000.0,
                        label: "\(SIFormat.fixed(vd, decimals: vs < 0 ? 1 : 2)) V，\(SIFormat.formatSI(id, unit: "A"))",
                        color: LabTheme.Trace.current
                    )
                ],
                lines: [
                    PlotRefLine(x: -1, label: "反向"),
                    PlotRefLine(x: 0, label: "正向"),
                ],
                height: 230,
                samples: 400
            )
            Text("横轴两边的刻度不同：反向一格 5 V，正向一格 0.5 V。")
                .font(.caption)
                .foregroundStyle(LabTheme.mutedForeground)
        }

        LabCard(
            title: "二极管伏安特性实验台",
            hint: "把电源电压从正拖到负，看圆点（工作点）在曲线上怎么走。再换成肖特基对比。",
            onReset: {
                vs = 5
                r = 330
                kind = .si
            }
        ) {
            LabStage {
                if horizontalSizeClass == .regular {
                    HStack(alignment: .center, spacing: 20) {
                        schematicView
                            .frame(width: 280)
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
                    label: "电源电压",
                    value: $vs,
                    min: -10,
                    max: 10,
                    step: 0.1,
                    format: { "\(SIFormat.fixed($0, decimals: 1)) V" },
                    color: LabTheme.Trace.voltage
                )
                LabSlider(
                    label: "串联电阻 R",
                    value: $r,
                    min: 100,
                    max: 10000,
                    unit: "Ω",
                    log: true,
                    snap: .e12
                )
                LabSegmented(
                    "二极管类型",
                    selection: $kind,
                    options: [
                        (.si, "硅二极管"),
                        (.schottky, "肖特基"),
                    ]
                )
            }

            LabReadouts {
                LabReadout(
                    label: "二极管两端电压",
                    value: "\(SIFormat.fixed(vd, decimals: 2)) V",
                    color: LabTheme.Trace.voltage
                )
                LabReadout(
                    label: "电流",
                    value: SIFormat.formatSI(id, unit: "A"),
                    color: LabTheme.Trace.current
                )
                LabReadout(
                    label: "电阻上的电压",
                    value: "\(SIFormat.fixed(vr, decimals: 2)) V"
                )
                LabReadout(
                    label: "状态",
                    value: vs < 0 ? "反向截止" : (conducting ? "正向导通" : "未导通")
                )
            }

            LabNote(tone: tone, text: note)
        }
    }

    private func buildNote(
        d: (name: String, variant: DiodeVariant, isat: Double, nVt: Double),
        vd: Double,
        id: Double,
        vr: Double,
        pr: Double,
        conducting: Bool,
        hotResistor: Bool
    ) -> (LabNoteTone, String) {
        if vs == 0 {
            return (.neutral, "电源电压是 0，回路里没有电流。往右拖是正向，往左拖是反向。")
        } else if vs < 0 {
            let text = kind == .si
                ? "反向截止：\(SIFormat.fixed(-vs, decimals: 1)) V 的电源电压全部压在二极管上，只漏过 \(SIFormat.formatSI(-id, unit: "A"))，蓝点不动。1N4148 这类硅管要到 100 V 左右才会击穿。"
                : "反向截止，但漏电流有 \(SIFormat.formatSI(-id, unit: "A"))，是硅管的两百倍。压降低的代价是漏电大、耐压低（SS14 只有 40 V）。"
            return (.neutral, text)
        } else if !conducting {
            return (.neutral, "二极管两端只有 \(SIFormat.fixed(vd, decimals: 2)) V，还在门槛下面，电流只有 \(SIFormat.formatSI(id, unit: "A"))，基本不导通。")
        } else {
            let tone: LabNoteTone = hotResistor ? .warn : .good
            var text = "正向导通：二极管上掉 \(SIFormat.fixed(vd, decimals: 2)) V，剩下的 \(SIFormat.fixed(vr, decimals: 2)) V 落在电阻上。电流由电阻决定：(\(SIFormat.fixed(vs, decimals: 1)) V − \(SIFormat.fixed(vd, decimals: 2)) V) ÷ \(SIFormat.formatSI(r, unit: "Ω")) = \(SIFormat.formatSI(id, unit: "A"))。"
            if hotResistor {
                text += "注意电阻要耗 \(SIFormat.formatSI(pr, unit: "W"))，普通的 1/4 W 电阻会烧。"
            }
            return (tone, text)
        }
    }
}
