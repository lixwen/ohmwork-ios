import SwiftUI

/// A loaded voltage divider, with and without a voltage follower in between.
/// Mirrors `ohmwork/src/widgets/analog/FollowerLab.tsx`.
struct FollowerLab: View {
    private static let vs: Double = 5
    private static let r1: Double = 10e3
    private static let r2: Double = 10e3
    private static let vOpen: Double = (vs * r2) / (r1 + r2) // 2.5 V with nothing connected
    private static let iMax: Double = 0.02 // what this op-amp's output can deliver

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @State private var rl: Double = 1000
    @State private var buffer: Bool = false

    /// The divider feeding the load directly: the load sits in parallel with R2.
    private static func direct(_ rl: Double) -> Double {
        let lower = CircuitMath.parallel(r2, rl)
        return (vs * lower) / (r1 + lower)
    }

    /// Through a follower: the output copies the tap, until the output current limit.
    private static func buffered(_ rl: Double) -> Double {
        min(vOpen, iMax * rl)
    }

    var body: some View {
        let v = buffer ? Self.buffered(rl) : Self.direct(rl)
        let iLoad = v / rl
        let tap = buffer ? Self.vOpen : v
        let limited = buffer && Self.iMax * rl < Self.vOpen
        let drop = 1.0 - v / Self.vOpen
        let color = buffer ? LabTheme.Trace.good : LabTheme.Trace.voltage

        let tone: LabNoteTone
        let note: String
        if buffer && limited {
            tone = .warn
            note = "\(SIFormat.formatSI(rl, unit: "Ω")) 的负载在 2.5 V 下要 \(SIFormat.formatSI(Self.vOpen / rl, unit: "A"))，超过了这只运放 20 mA 的输出能力，电压掉到 \(SIFormat.formatSI(v, unit: "V"))。跟随器也不是什么都带得动。"
        } else if buffer {
            tone = .good
            note = "运放的输入端不取电流，分压点稳稳停在 2.5 V；输出端跟着它也是 2.5 V，负载要的 \(SIFormat.formatSI(iLoad, unit: "A")) 全部由运放的电源提供。"
        } else if drop > 0.05 {
            tone = .warn
            note = "负载和 R2 并联，下面这一臂从 10 kΩ 变成了 \(SIFormat.formatSI(CircuitMath.parallel(Self.r2, rl), unit: "Ω"))，电压从 2.5 V 掉到 \(SIFormat.formatSI(v, unit: "V"))（少了 \(SIFormat.percent(drop))）。"
        } else {
            tone = .neutral
            note = "负载比分压电阻大得多，只抽走 \(SIFormat.formatSI(iLoad, unit: "A"))，电压只掉了 \(SIFormat.percent(drop, decimals: 1))。负载越小，掉得越多。"
        }

        let schematic = SchematicCanvas(width: 300, height: 196) {
            SchematicElement.rail(x: 60, y: 30, label: "5 V")
            SchematicElement.resistor(x: 60, y: 60, rot: .r90, label: "R1", value: "10 kΩ", labelSide: .left)
            SchematicElement.wire(points: [CGPoint(x: 60, y: 90), CGPoint(x: 60, y: 100)])
            SchematicElement.resistor(x: 60, y: 130, rot: .r90, label: "R2", value: "10 kΩ", labelSide: .left)
            SchematicElement.ground(x: 60, y: 160)
            SchematicElement.junction(x: 60, y: 95)
            SchematicElement.resistor(x: 232, y: 140, rot: .r90, label: "RL", value: SIFormat.formatSI(rl, unit: "Ω"))
            SchematicElement.ground(x: 232, y: 170)

            if buffer {
                SchematicElement.wire(points: [CGPoint(x: 60, y: 95), CGPoint(x: 110, y: 95)], current: 0, scale: 0.002)
                SchematicElement.wire(points: [CGPoint(x: 150, y: 56), CGPoint(x: 150, y: 94)], current: iLoad, scale: 0.002)
                SchematicElement.rail(x: 150, y: 56, label: "5 V")
                SchematicElement.wire(points: [
                    CGPoint(x: 194, y: 109),
                    CGPoint(x: 194, y: 152),
                    CGPoint(x: 100, y: 152),
                    CGPoint(x: 100, y: 123),
                    CGPoint(x: 110, y: 123),
                ])
                SchematicElement.wire(
                    points: [CGPoint(x: 194, y: 109), CGPoint(x: 232, y: 109), CGPoint(x: 232, y: 110)],
                    current: iLoad,
                    scale: 0.002
                )
                SchematicElement.opAmp(x: 150, y: 109, plusOnTop: true)
                SchematicElement.junction(x: 194, y: 109)
                SchematicElement.label(x: 88, y: 87, text: SIFormat.formatSI(tap, unit: "V"), color: LabTheme.Trace.voltage)
                SchematicElement.label(x: 240, y: 99, text: SIFormat.formatSI(v, unit: "V"), color: color)
            } else {
                SchematicElement.wire(
                    points: [CGPoint(x: 60, y: 95), CGPoint(x: 232, y: 95), CGPoint(x: 232, y: 110)],
                    current: iLoad,
                    scale: 0.002
                )
                SchematicElement.label(x: 146, y: 86, text: SIFormat.formatSI(v, unit: "V"), color: color)
            }
        }
        .accessibilityLabel(buffer ? "分压器经过电压跟随器再接负载" : "分压器直接接负载")

        let plot = LabPlotView(
            x: PlotAxis(min: 10, max: 1e6, label: "负载电阻 (Ω)", log: true),
            y: PlotAxis(min: 0, max: 3, label: "负载上的电压 (V)"),
            series: [
                PlotSeries(fn: Self.direct, label: "直接接负载", color: LabTheme.Trace.voltage, dashed: buffer),
                PlotSeries(fn: Self.buffered, label: "经过跟随器", color: LabTheme.Trace.good, dashed: !buffer),
            ],
            markers: [PlotMarker(x: rl, y: v, color: color)],
            height: 220
        )

        return LabCard(
            title: "分压器带负载：直接接和加跟随器",
            hint: "先把负载电阻往小拖，看电压怎么掉下去；再打开跟随器。",
            onReset: {
                rl = 1000
                buffer = false
            }
        ) {
            LabStage {
                if horizontalSizeClass == .regular {
                    HStack(alignment: .center, spacing: 20) {
                        schematic.frame(width: 300)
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
                LabSlider(label: "负载电阻 RL", value: $rl, min: 10, max: 1e6, unit: "Ω", log: true, snap: .e12)
                VStack(alignment: .leading, spacing: 2) {
                    LabToggle(label: "接入电压跟随器", isOn: $buffer)
                    Text("在分压点和负载之间加一级运放")
                        .font(.caption)
                        .foregroundStyle(LabTheme.mutedForeground)
                }
            }

            LabReadouts {
                LabReadout(label: "空载时的分压", value: SIFormat.formatSI(Self.vOpen, unit: "V"))
                LabReadout(label: "负载上的电压", value: SIFormat.formatSI(v, unit: "V"), color: color)
                LabReadout(
                    label: "从分压点抽走的电流",
                    value: buffer ? "≈ 0" : SIFormat.formatSI(iLoad, unit: "A"),
                    color: LabTheme.Trace.current,
                    sub: buffer ? "运放输入端不取电流" : "全部流进负载"
                )
            }

            LabNote(tone: tone, text: note)
        }
    }
}
