import SwiftUI

/// The water analogy next to the real thing: pump ↔ battery, narrow pipe ↔ resistor, valve ↔ switch.
struct WaterCircuitLab: View {
    @State private var v: Double = 6
    @State private var r: Double = 300
    @State private var on: Bool = true

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    private let waterColor = LabTheme.catTeal

    var body: some View {
        let i = on ? v / r : 0
        // The narrow pipe gets thinner as resistance grows (log scale, like the slider).
        let bore = CircuitMath.lerp(13, 2.5, log(r / 100.0) / log(20.0))

        LabCard(
            title: "水路和电路",
            hint: "左边是水，右边是电。调电压和电阻，再把回路断开试试。",
            onReset: {
                v = 6
                r = 300
                on = true
            }
        ) {
            LabStage {
                let figures = Group {
                    waterFigure(current: i, bore: bore)
                    circuitFigure(current: i)
                }

                if horizontalSizeClass == .regular {
                    HStack(alignment: .top, spacing: 32) {
                        figures
                    }
                    .frame(maxWidth: .infinity)
                } else {
                    VStack(spacing: 16) {
                        figures
                    }
                    .frame(maxWidth: .infinity)
                }
            }

            LabControls {
                LabSlider(
                    label: "电压（水压）",
                    value: $v,
                    min: 1,
                    max: 12,
                    step: 0.5,
                    unit: "V",
                    color: LabTheme.Trace.voltage
                )
                LabSlider(
                    label: "电阻（管子越细越大）",
                    value: $r,
                    min: 100,
                    max: 2000,
                    unit: "Ω",
                    log: true
                )
                LabToggle(label: "接通回路", isOn: $on)
            }

            LabReadouts {
                LabReadout(label: "电压", value: SIFormat.formatSI(v, unit: "V"), color: LabTheme.Trace.voltage)
                LabReadout(label: "电阻", value: SIFormat.formatSI(r, unit: "Ω"))
                LabReadout(label: "电流", value: SIFormat.formatSI(i, unit: "A"), color: LabTheme.Trace.current)
            }

            LabNote(
                tone: on ? .neutral : .warn,
                text: on
                    ? "\(SIFormat.formatSI(v, unit: "V")) 的电压推着电荷流过 \(SIFormat.formatSI(r, unit: "Ω")) 的电阻，形成 \(SIFormat.formatSI(i, unit: "A")) 的电流。"
                    : "回路断开了：电池的电压还在，但电荷无路可走，电流是 0。"
            )
        }
    }

    private func waterFigure(current: Double, bore: Double) -> some View {
        let pipeLoop = Path { p in
            p.addRect(CGRect(x: 40, y: 30, width: 170, height: 120))
        }
        let funnelPath = Path { p in
            p.move(to: CGPoint(x: 202, y: 58))
            p.addLine(to: CGPoint(x: 218, y: 58))
            p.addLine(to: CGPoint(x: 210 + bore / 2.0, y: 72))
            p.addLine(to: CGPoint(x: 210 + bore / 2.0, y: 108))
            p.addLine(to: CGPoint(x: 218, y: 122))
            p.addLine(to: CGPoint(x: 202, y: 122))
            p.addLine(to: CGPoint(x: 210 - bore / 2.0, y: 108))
            p.addLine(to: CGPoint(x: 210 - bore / 2.0, y: 72))
            p.closeSubpath()
        }
        let valvePath = Path { p in
            p.move(to: CGPoint(x: 116, y: 22))
            p.addLine(to: CGPoint(x: 134, y: 38))
            p.addLine(to: CGPoint(x: 134, y: 22))
            p.addLine(to: CGPoint(x: 116, y: 38))
            p.closeSubpath()
        }
        let pumpArrow = Path { p in
            p.move(to: CGPoint(x: 33, y: 96))
            p.addLine(to: CGPoint(x: 40, y: 82))
            p.addLine(to: CGPoint(x: 47, y: 96))
            p.closeSubpath()
        }

        return VStack(spacing: 4) {
            SchematicCanvas(width: 250, height: 180) {
                SchematicElement.customPath(path: pipeLoop, stroke: LabTheme.inputBorder, lineWidth: 16)
                // Narrow section with funnels at both ends
                SchematicElement.box(x: 201, y: 58, w: 18, h: 64, cornerRadius: 0, fill: LabTheme.sunken)
                SchematicElement.customPath(path: funnelPath, fill: LabTheme.inputBorder)
                SchematicElement.wire(
                    points: [
                        CGPoint(x: 40, y: 150),
                        CGPoint(x: 40, y: 30),
                        CGPoint(x: 210, y: 30),
                        CGPoint(x: 210, y: 150),
                        CGPoint(x: 40, y: 150),
                    ],
                    current: current,
                    scale: 0.06,
                    color: .clear,
                    dotColor: waterColor
                )
                // Valve
                SchematicElement.customPath(
                    path: valvePath,
                    fill: on ? LabTheme.background : LabTheme.foreground,
                    stroke: LabTheme.foreground,
                    lineWidth: 1.75
                )
                SchematicElement.label(x: 125, y: 14, text: "阀门\(on ? "（开）" : "（关）")", muted: true)
                // Pump
                SchematicElement.circleShape(
                    x: 40,
                    y: 90,
                    r: 17,
                    fill: LabTheme.background,
                    stroke: LabTheme.foreground,
                    lineWidth: 1.75
                )
                SchematicElement.customPath(path: pumpArrow, fill: waterColor)
                SchematicElement.label(x: 64, y: 86, text: "水泵", anchor: .start)
                SchematicElement.label(x: 64, y: 102, text: "提供水压", anchor: .start, muted: true)
                SchematicElement.label(x: 194, y: 86, text: "细管", anchor: .end)
                SchematicElement.label(x: 194, y: 102, text: "阻碍水流", anchor: .end, muted: true)
            }
            .accessibilityLabel("水泵推着水流过一段细管的闭合水路")

            Text("水路：水泵 → 细管 → 回到水泵")
                .font(.caption)
                .foregroundStyle(LabTheme.mutedForeground)
        }
    }

    private func circuitFigure(current: Double) -> some View {
        VStack(spacing: 4) {
            SchematicCanvas(width: 250, height: 180) {
                SchematicElement.wire(
                    points: [CGPoint(x: 40, y: 60), CGPoint(x: 40, y: 30), CGPoint(x: 95, y: 30)],
                    current: current,
                    scale: 0.06
                )
                SchematicElement.wire(
                    points: [CGPoint(x: 155, y: 30), CGPoint(x: 210, y: 30), CGPoint(x: 210, y: 60)],
                    current: current,
                    scale: 0.06
                )
                SchematicElement.wire(
                    points: [CGPoint(x: 210, y: 120), CGPoint(x: 210, y: 150), CGPoint(x: 40, y: 150), CGPoint(x: 40, y: 120)],
                    current: current,
                    scale: 0.06
                )
                SchematicElement.switchPart(
                    x: 125,
                    y: 30,
                    closed: on,
                    label: "开关",
                    labelSide: .bottom,
                    onTap: { on.toggle() }
                )
                SchematicElement.battery(x: 40, y: 90, rot: .r90, label: "电池", value: "提供电压")
                SchematicElement.resistor(x: 210, y: 90, rot: .r90, label: "电阻", value: "阻碍电流", labelSide: .left)
            }
            .accessibilityLabel("电池、开关和电阻组成的闭合电路")

            Text("电路：电池 → 电阻 → 回到电池")
                .font(.caption)
                .foregroundStyle(LabTheme.mutedForeground)
        }
    }
}
