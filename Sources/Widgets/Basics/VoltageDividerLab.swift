import SwiftUI

/// Two-resistor divider with a switchable load. Unloaded: Vout = Vin·R2 / (R1 + R2).
/// Loaded: R2 is replaced by R2 ∥ RL. The plot shows the output sagging as the load gets heavier.
struct VoltageDividerLab: View {
    private static let flowScale: Double = 0.0005
    private static let ratedWatts: Double = 0.25

    @State private var vin: Double = 5
    @State private var r1: Double = 10000
    @State private var r2: Double = 20000
    @State private var load: Bool = false
    @State private var rl: Double = 10000

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    var body: some View {
        let openRatio = r2 / (r1 + r2)
        let ratio = load ? ratioAt(rl) : openRatio
        let vOpen = vin * openRatio
        let vOut = vin * ratio
        let i1 = (vin - vOut) / r1
        let i2 = vOut / r2
        let iL = load ? vOut / rl : 0
        let drop = vOpen - vOut
        let dropShare = 1.0 - ratio / openRatio // openRatio > 0 because R2 >= 100 Ω
        let p1 = (vin - vOut) * i1
        let p2 = vOut * i2
        let hot = p1 > Self.ratedWatts || p2 > Self.ratedWatts

        let (tone, note) = buildNote(
            openRatio: openRatio,
            vOpen: vOpen,
            vOut: vOut,
            drop: drop,
            dropShare: dropShare,
            p1: p1,
            p2: p2,
            hot: hot
        )

        LabCard(
            title: "分压器实验台",
            hint: "先调 R1 和 R2，看 Vout 怎么跟着比值变。再接上负载，看它被拉低多少。",
            onReset: {
                vin = 5
                r1 = 10000
                r2 = 20000
                load = false
                rl = 10000
            }
        ) {
            LabStage {
                let schematic = SchematicCanvas(width: 320, height: 225) {
                    SchematicElement.label(x: 120, y: 28, text: "I1 = \(SIFormat.formatSI(i1, unit: "A"))", color: LabTheme.Trace.current)
                    SchematicElement.wire(
                        points: [CGPoint(x: 60, y: 90), CGPoint(x: 60, y: 40), CGPoint(x: 180, y: 40), CGPoint(x: 180, y: 50)],
                        current: i1,
                        scale: Self.flowScale
                    )
                    SchematicElement.wire(
                        points: [CGPoint(x: 180, y: 110), CGPoint(x: 180, y: 120)],
                        current: i1,
                        scale: Self.flowScale
                    )
                    SchematicElement.wire(
                        points: [CGPoint(x: 180, y: 120), CGPoint(x: 180, y: 130)],
                        current: i2,
                        scale: Self.flowScale
                    )
                    SchematicElement.wire(
                        points: [CGPoint(x: 180, y: 190), CGPoint(x: 180, y: 210)],
                        current: i2,
                        scale: Self.flowScale
                    )
                    SchematicElement.wire(
                        points: [CGPoint(x: 180, y: 210), CGPoint(x: 60, y: 210), CGPoint(x: 60, y: 150)],
                        current: i1,
                        scale: Self.flowScale
                    )
                    SchematicElement.wire(
                        points: [CGPoint(x: 180, y: 120), CGPoint(x: 210, y: 120)],
                        current: iL,
                        scale: Self.flowScale
                    )
                    SchematicElement.wire(
                        points: [CGPoint(x: 270, y: 120), CGPoint(x: 300, y: 120), CGPoint(x: 300, y: 130)],
                        current: iL,
                        scale: Self.flowScale
                    )
                    SchematicElement.wire(
                        points: [CGPoint(x: 300, y: 190), CGPoint(x: 300, y: 210), CGPoint(x: 180, y: 210)],
                        current: iL,
                        scale: Self.flowScale
                    )
                    SchematicElement.junction(x: 180, y: 120)
                    SchematicElement.junction(x: 180, y: 210)
                    SchematicElement.battery(x: 60, y: 120, rot: .r90, label: "Vin", value: SIFormat.formatSI(vin, unit: "V"), labelSide: .left)
                    SchematicElement.resistor(x: 180, y: 80, rot: .r90, label: "R1", value: SIFormat.formatSI(r1, unit: "Ω"), labelSide: .left)
                    SchematicElement.label(
                        x: 196,
                        y: 84.5,
                        text: "压降 \(SIFormat.formatSI(vin - vOut, unit: "V"))",
                        anchor: .start,
                        color: LabTheme.Trace.voltage
                    )
                    SchematicElement.resistor(x: 180, y: 160, rot: .r90, label: "R2", value: SIFormat.formatSI(r2, unit: "Ω"), labelSide: .left)
                    SchematicElement.label(x: 164, y: 187, text: "I2 = \(SIFormat.formatSI(i2, unit: "A"))", anchor: .end, color: LabTheme.Trace.current)
                    SchematicElement.label(x: 164, y: 117, text: "Vout", anchor: .end, color: LabTheme.Trace.voltage, bold: true)
                    SchematicElement.label(
                        x: 164,
                        y: 132,
                        text: SIFormat.formatSI(vOut, unit: "V"),
                        anchor: .end,
                        color: LabTheme.Trace.voltage,
                        bold: true
                    )
                    SchematicElement.switchPart(x: 240, y: 120, closed: load, onTap: { load.toggle() })
                    SchematicElement.resistor(x: 300, y: 160, rot: .r90, label: "负载", value: SIFormat.formatSI(rl, unit: "Ω"), labelSide: .left, dim: !load)
                    SchematicElement.label(
                        x: 284,
                        y: 187,
                        text: "IL = \(SIFormat.formatSI(iL, unit: "A"))",
                        anchor: .end,
                        color: load ? LabTheme.Trace.current : nil,
                        muted: !load
                    )
                }
                .accessibilityLabel("R1 和 R2 串联分压，输出端经开关接到负载")

                let plot = LabPlotView(
                    x: PlotAxis(min: 100, max: 1e6, label: "负载电阻 (Ω)", log: true),
                    y: PlotAxis(min: 0, max: 100, label: "Vout ÷ Vin (%)", format: { "\(SIFormat.sig($0, digits: 3))%" }),
                    series: [
                        PlotSeries(fn: { x in ratioAt(x) * 100.0 }, label: "接上负载后的输出", color: LabTheme.Trace.voltage),
                        PlotSeries(fn: { _ in openRatio * 100.0 }, label: "空载时的输出", color: LabTheme.Trace.ref, dashed: true),
                    ],
                    markers: load ? [PlotMarker(x: rl, y: ratio * 100.0, label: SIFormat.formatSI(vOut, unit: "V"), color: LabTheme.Trace.voltage)] : [],
                    lines: [PlotRefLine(x: 10.0 * r2, label: "10 × R2")],
                    height: 215
                )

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
                LabSlider(label: "输入电压 Vin", value: $vin, min: 1, max: 12, step: 0.1, unit: "V", color: LabTheme.Trace.voltage)
                LabSlider(label: "上面的电阻 R1", value: $r1, min: 100, max: 100000, unit: "Ω", log: true, snap: .e24)
                LabSlider(label: "下面的电阻 R2", value: $r2, min: 100, max: 100000, unit: "Ω", log: true, snap: .e24)
                LabToggle(label: "接上负载（也可以点电路图里的开关）", isOn: $load)
                LabSlider(label: "负载电阻 RL", value: $rl, min: 100, max: 1000000, unit: "Ω", log: true, snap: .e12, disabled: !load)
            }

            LabReadouts {
                LabReadout(
                    label: "空载 Vout",
                    value: SIFormat.formatSI(vOpen, unit: "V"),
                    color: LabTheme.Trace.ref,
                    sub: "Vin 的 \(SIFormat.percent(openRatio, decimals: 1))"
                )
                LabReadout(
                    label: "带载 Vout",
                    value: load ? SIFormat.formatSI(vOut, unit: "V") : "未接负载",
                    color: LabTheme.Trace.voltage,
                    sub: load ? "Vin 的 \(SIFormat.percent(ratio, decimals: 1))" : nil
                )
                LabReadout(
                    label: "被负载拉低",
                    value: load ? SIFormat.formatSI(drop, unit: "V") : "0 V",
                    sub: load ? (dropShare < 0.001 ? "不到 0.1%" : "少了 \(SIFormat.percent(dropShare, decimals: 1))") : nil
                )
                LabReadout(
                    label: "电源电流 I₁ = I₂ + IL",
                    value: SIFormat.formatSI(i1, unit: "A"),
                    color: LabTheme.Trace.current,
                    sub: "\(SIFormat.formatSI(i2, unit: "A")) + \(SIFormat.formatSI(iL, unit: "A"))"
                )
            }

            LabNote(tone: tone, text: note)
        }
    }

    private func ratioAt(_ rLoad: Double) -> Double {
        let low = CircuitMath.parallel(r2, rLoad)
        return low / (r1 + low)
    }

    private func buildNote(
        openRatio: Double,
        vOpen: Double,
        vOut: Double,
        drop: Double,
        dropShare: Double,
        p1: Double,
        p2: Double,
        hot: Bool
    ) -> (LabNoteTone, String) {
        var tone: LabNoteTone = .neutral
        var note: String

        if !load {
            note = "空载：Vout = \(SIFormat.formatSI(vin, unit: "V")) × \(SIFormat.formatSI(r2, unit: "Ω")) / (\(SIFormat.formatSI(r1, unit: "Ω")) + \(SIFormat.formatSI(r2, unit: "Ω"))) = \(SIFormat.formatSI(vOpen, unit: "V"))。打开「接上负载」，看它还稳不稳。"
        } else if dropShare <= 0.1 {
            // RL >= 10·R2 always lands here (sag <= 1/11); so does small R1 regardless of R2.
            tone = .good
            let sag = "Vout 只被拉低 \(SIFormat.formatSI(drop, unit: "V"))（\(dropShare < 0.001 ? "不到 0.1%" : SIFormat.percent(dropShare, decimals: 1))）"
            if rl >= 10.0 * r2 {
                note = "负载 \(SIFormat.formatSI(rl, unit: "Ω")) 是 R2 的 \(SIFormat.sig(rl / r2, digits: 2)) 倍，\(sag)，基本不受影响。"
            } else {
                note = "\(sag)。负载不到 R2 的 10 倍，但 R1 和 R2 的并联值只有 \(SIFormat.formatSI(CircuitMath.parallel(r1, r2), unit: "Ω"))，比负载小得多，所以扛得住。"
            }
        } else if dropShare < 0.5 {
            tone = .warn
            note = "负载 \(SIFormat.formatSI(rl, unit: "Ω")) 和 R2 并联后只剩 \(SIFormat.formatSI(CircuitMath.parallel(r2, rl), unit: "Ω"))，Vout 从 \(SIFormat.formatSI(vOpen, unit: "V")) 被拉低到 \(SIFormat.formatSI(vOut, unit: "V"))，少了 \(SIFormat.percent(dropShare))。负载电阻比 R2 大 10 倍以上才稳。"
        } else {
            tone = .bad
            let left = 1.0 - dropShare
            note = "负载 \(SIFormat.formatSI(rl, unit: "Ω")) 太重：它和 R2 并联后只剩 \(SIFormat.formatSI(CircuitMath.parallel(r2, rl), unit: "Ω"))，Vout 从 \(SIFormat.formatSI(vOpen, unit: "V")) 掉到 \(SIFormat.formatSI(vOut, unit: "V"))，只剩空载时的 \(SIFormat.percent(left, decimals: left < 0.1 ? 1 : 0))。这个分压器带不动它。"
        }

        if hot {
            tone = .bad
            note += "另外，\(p1 >= p2 ? "R1" : "R2") 自己要耗掉 \(SIFormat.formatSI(max(p1, p2), unit: "W"))，超过常见电阻的 1/4 W：阻值取得太小了。"
        }
        return (tone, note)
    }
}
