import SwiftUI

/// One node, three branches. Set the current coming in (I1) and the current one branch takes away (I2);
/// KCL fixes the third: I3 = I1 − I2. When I2 is larger, I3 turns negative: its real direction is into the node.
struct KclNodeLab: View {
    private static let flowScale: Double = 0.005

    // Sliders work in mA so the steps stay exact (0.5 mA), the model in amps.
    @State private var in1: Double = 5
    @State private var out2: Double = 3

    var body: some View {
        let i1 = in1 / 1000.0
        let i2 = out2 / 1000.0
        let i3 = i1 - i2
        let reversed = i3 < 0

        let note = buildNote(i1: i1, i2: i2, i3: i3, reversed: reversed)

        LabCard(
            title: "节点上的电流",
            hint: "调 I1 和 I2，I3 会自己变成让进出相等的那个值。",
            onReset: {
                in1 = 5
                out2 = 3
            }
        ) {
            LabStage {
                SchematicCanvas(width: 300, height: 150) {
                    SchematicElement.wire(
                        points: [CGPoint(x: 30, y: 75), CGPoint(x: 140, y: 75)],
                        current: i1,
                        scale: Self.flowScale
                    )
                    SchematicElement.wire(
                        points: [CGPoint(x: 140, y: 75), CGPoint(x: 140, y: 30), CGPoint(x: 270, y: 30)],
                        current: i2,
                        scale: Self.flowScale
                    )
                    SchematicElement.wire(
                        points: [CGPoint(x: 140, y: 75), CGPoint(x: 140, y: 120), CGPoint(x: 270, y: 120)],
                        current: i3,
                        scale: Self.flowScale
                    )
                    SchematicElement.junction(x: 140, y: 75)
                    SchematicElement.port(x: 30, y: 75)
                    SchematicElement.port(x: 270, y: 30)
                    SchematicElement.port(x: 270, y: 120)
                    SchematicElement.arrow(
                        from: CGPoint(x: 55, y: 89),
                        to: CGPoint(x: 115, y: 89),
                        label: "I1 = \(SIFormat.formatSI(i1, unit: "A"))",
                        color: LabTheme.Trace.current
                    )
                    SchematicElement.arrow(
                        from: CGPoint(x: 175, y: 42),
                        to: CGPoint(x: 235, y: 42),
                        label: "I2 = \(SIFormat.formatSI(i2, unit: "A"))",
                        color: LabTheme.Trace.current
                    )
                    if reversed {
                        SchematicElement.arrow(
                            from: CGPoint(x: 235, y: 108),
                            to: CGPoint(x: 175, y: 108),
                            label: "流入 \(SIFormat.formatSI(-i3, unit: "A"))",
                            color: LabTheme.Trace.current
                        )
                    } else {
                        SchematicElement.arrow(
                            from: CGPoint(x: 175, y: 108),
                            to: CGPoint(x: 235, y: 108),
                            label: "I3 = \(SIFormat.formatSI(i3, unit: "A"))",
                            color: LabTheme.Trace.current,
                            labelSide: -1
                        )
                    }
                }
                .accessibilityLabel("一个节点连着三条支路：一条流入，两条流出")
            }

            LabControls {
                LabSlider(
                    label: "流进节点的 I1",
                    value: $in1,
                    min: 0,
                    max: 10,
                    step: 0.5,
                    format: { SIFormat.formatSI($0 / 1000.0, unit: "A") },
                    color: LabTheme.Trace.current
                )
                LabSlider(
                    label: "支路 2 流走的 I2",
                    value: $out2,
                    min: 0,
                    max: 10,
                    step: 0.5,
                    format: { SIFormat.formatSI($0 / 1000.0, unit: "A") },
                    color: LabTheme.Trace.current
                )
            }

            LabReadouts {
                LabReadout(label: "I1（流入）", value: SIFormat.formatSI(i1, unit: "A"), color: LabTheme.Trace.current)
                LabReadout(label: "I2（流出）", value: SIFormat.formatSI(i2, unit: "A"), color: LabTheme.Trace.current)
                LabReadout(
                    label: "I₃ = I₁ − I₂",
                    value: SIFormat.formatSI(i3, unit: "A"),
                    color: LabTheme.Trace.current,
                    sub: reversed ? "负号：实际是流入" : "流出"
                )
            }

            LabNote(tone: reversed ? .warn : .neutral, text: note)
        }
    }

    private func buildNote(i1: Double, i2: Double, i3: Double, reversed: Bool) -> String {
        if i1 == 0 && i2 == 0 {
            return "三条支路都没有电流。0 = 0 + 0，定律照样成立。"
        }
        if i3 == 0 {
            return "流进 \(SIFormat.formatSI(i1, unit: "A"))，全部从支路 2 流走，支路 3 上没有电流。"
        }
        if i2 == 0 {
            return "支路 2 上没有电流，流进来的 \(SIFormat.formatSI(i1, unit: "A")) 全部从支路 3 流走。"
        }
        if reversed {
            let lead = i1 == 0
                ? "I1 是 0，支路 2 却要流走 \(SIFormat.formatSI(i2, unit: "A"))。这些电流"
                : "支路 2 要流走 \(SIFormat.formatSI(i2, unit: "A"))，比 I1 送来的 \(SIFormat.formatSI(i1, unit: "A")) 还多。差的 \(SIFormat.formatSI(-i3, unit: "A")) "
            return "\(lead)只能由支路 3 补进来：I3 算出来是负数，说明它的实际方向和图上假设的相反，是流进节点的。"
        }
        return "流进节点 \(SIFormat.formatSI(i1, unit: "A"))，流出 \(SIFormat.formatSI(i2, unit: "A")) + \(SIFormat.formatSI(i3, unit: "A"))。进多少，出多少，节点上不会攒下电荷。"
    }
}
