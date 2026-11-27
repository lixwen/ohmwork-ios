import SwiftUI

/// Battery + resistor loop beside its I–V line: change V or R, watch the current and the operating point move.
struct OhmsLawLab: View {
    var compact: Bool = false

    @State private var v: Double = 6
    @State private var r: Double = 330

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    var body: some View {
        let i = v / r

        LabCard(
            title: "欧姆定律实验台",
            hint: compact ? nil : "拖动滑块：电压升高或电阻减小，电流都会变大。蓝点的快慢代表电流大小。",
            onReset: {
                v = 6
                r = 330
            }
        ) {
            LabStage {
                let schematic = SchematicCanvas(width: 250, height: 180) {
                    SchematicElement.label(
                        x: 125,
                        y: 19,
                        text: "I = \(SIFormat.formatSI(i, unit: "A"))",
                        color: LabTheme.Trace.current
                    )
                    SchematicElement.wire(
                        points: [CGPoint(x: 40, y: 60), CGPoint(x: 40, y: 30), CGPoint(x: 210, y: 30), CGPoint(x: 210, y: 60)],
                        current: i,
                        scale: 0.05
                    )
                    SchematicElement.wire(
                        points: [CGPoint(x: 210, y: 120), CGPoint(x: 210, y: 150), CGPoint(x: 40, y: 150), CGPoint(x: 40, y: 120)],
                        current: i,
                        scale: 0.05
                    )
                    SchematicElement.battery(x: 40, y: 90, rot: .r90, label: "电池", value: SIFormat.formatSI(v, unit: "V"))
                    SchematicElement.resistor(x: 210, y: 90, rot: .r90, label: "电阻", value: SIFormat.formatSI(r, unit: "Ω"), labelSide: .left)
                }
                .accessibilityLabel("一节电池接一只电阻组成的回路")

                let plot = LabPlotView(
                    x: PlotAxis(min: 0, max: 12, label: "电压 (V)"),
                    y: PlotAxis(min: 0, max: 120, label: "电流 (mA)"),
                    series: [
                        PlotSeries(
                            fn: { x in (x / r) * 1000.0 },
                            label: "这只 \(SIFormat.formatSI(r, unit: "Ω")) 电阻的伏安特性",
                            color: LabTheme.Trace.current
                        )
                    ],
                    markers: [
                        PlotMarker(
                            x: v,
                            y: i * 1000.0,
                            label: SIFormat.formatSI(i, unit: "A"),
                            color: LabTheme.Trace.current
                        )
                    ],
                    height: compact ? 170 : 200
                )

                if horizontalSizeClass == .regular {
                    HStack(alignment: .center, spacing: 20) {
                        schematic
                            .frame(width: 250)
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
                LabSlider(label: "电压 V", value: $v, min: 0, max: 12, step: 0.1, unit: "V", color: LabTheme.Trace.voltage)
                LabSlider(label: "电阻 R", value: $r, min: 100, max: 10000, unit: "Ω", log: true, snap: .e12)
            }

            if compact {
                VStack(alignment: .leading, spacing: 0) {
                    Divider().overlay(LabTheme.border)
                    NativeMathView(
                        latex: "I = \\frac{V}{R} = \\frac{\(SIFormat.texSI(v, unit: "V"))}{\(SIFormat.texSI(r, unit: "Ω"))} = \(SIFormat.texSI(i, unit: "A"))",
                        fontSize: 15,
                        color: LabTheme.mutedForeground
                    )
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                }
            } else {
                LabReadouts {
                    LabReadout(label: "电压 V", value: SIFormat.formatSI(v, unit: "V"), color: LabTheme.Trace.voltage)
                    LabReadout(label: "电阻 R", value: SIFormat.formatSI(r, unit: "Ω"))
                    LabReadout(label: "电流 I = V/R", value: SIFormat.formatSI(i, unit: "A"), color: LabTheme.Trace.current)
                }
            }
        }
    }
}
