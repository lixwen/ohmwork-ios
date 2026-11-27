import SwiftUI

/// How far the decoupling capacitor sits from the pin decides how big the supply spike is.
/// Mirrors `ohmwork/src/widgets/design/LoopInductanceLab.tsx`.
struct LoopInductanceLab: View {
    /*
     * A decoupling capacitor at distance d from a chip's supply pin.
     *   loop inductance  L ≈ 1 nH per mm of distance   (rule of thumb, a rough estimate)
     *   spike on the pin V = L · di/dt,  di = 100 mA switching in t_r
     */
    private static let nhPerMm: Double = 1
    private static let di: Double = 0.1
    private static let vdd: Double = 3.3
    /// Pads are drawn neutral so they never read as part of the coloured loop.
    private static let padColor = LabTheme.mutedForeground

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @State private var d: Double = 10
    @State private var tr: Double = 5

    private static func spike(d: Double, tr: Double) -> Double {
        (nhPerMm * d * 1e-9 * di) / (tr * 1e-9)
    }

    var body: some View {
        let lNh = Self.nhPerMm * d
        let v = Self.spike(d: d, tr: tr)
        let ratio = v / Self.vdd
        let tone: LabNoteTone = ratio <= 0.05 ? .good : (ratio <= 0.1 ? .warn : .bad)
        let loopColor: Color = {
            switch tone {
            case .good: return LabTheme.Trace.good
            case .warn: return LabTheme.warning
            case .bad, .neutral: return LabTheme.destructive
            }
        }()

        let xr = CGFloat(242.0 - (6.0 + 5.4 * d))
        let cx = xr - 10

        let note: String
        switch tone {
        case .good:
            note = "电容离电源脚 \(Int(d)) mm，回路电感约 \(SIFormat.sig(lNh, digits: 3)) nH。100 mA 在 \(SIFormat.sig(tr)) ns 里跳变，只激起 \(SIFormat.formatSI(v, unit: "V")) 的尖峰，不到 3.3 V 的 5%，芯片感觉不到。"
        case .warn:
            note = "尖峰 \(SIFormat.formatSI(v, unit: "V"))，超过了 3.3 V 的 5%。电流跳变的那几纳秒里，电只能从这颗电容来，却被 \(Int(d)) mm 走线的电感挡了一下。把电容再挪近些。"
        case .bad, .neutral:
            note = "尖峰 \(SIFormat.formatSI(v, unit: "V"))，是 3.3 V 的 \(SIFormat.percent(ratio))。电源脚上这样晃，逻辑电平会被搅乱，ADC 读数乱跳，严重时芯片复位。\(v > Self.vdd ? "按公式算已经超过了电源电压，实际上电压早被拉垮了。" : "")这颗电容离得太远，等于没放。"
        }

        let schematic = SchematicCanvas(width: 340, height: 168) {
            // the loop: tinted area, then the path the fast current takes
            SchematicElement.box(
                x: cx, y: 62, w: 262 - cx, h: 36,
                cornerRadius: 0,
                fill: loopColor.opacity(0.14),
                stroke: nil
            )
            SchematicElement.wire(
                points: [
                    CGPoint(x: cx, y: 62),
                    CGPoint(x: 262, y: 62),
                    CGPoint(x: 262, y: 98),
                    CGPoint(x: cx, y: 98),
                    CGPoint(x: cx, y: 62),
                ],
                current: 1,
                scale: 1,
                color: loopColor,
                width: 3
            )

            // supply coming in, and the capacitor's ground via
            SchematicElement.customPath(
                path: {
                    var p = Path()
                    p.move(to: CGPoint(x: cx, y: 16)); p.addLine(to: CGPoint(x: cx, y: 54))
                    p.move(to: CGPoint(x: cx, y: 106)); p.addLine(to: CGPoint(x: cx, y: 114))
                    return p
                }(),
                stroke: LabTheme.foreground,
                lineWidth: 1.5
            )
            SchematicElement.circleShape(x: cx, y: 119, r: 5, fill: LabTheme.background, stroke: LabTheme.foreground, lineWidth: 1.5)
            SchematicElement.circleShape(x: cx, y: 119, r: 1.5, fill: LabTheme.foreground, stroke: nil)
            SchematicElement.label(x: cx + 8, y: 28, text: "3.3 V", anchor: .start, color: LabTheme.Trace.voltage)
            SchematicElement.label(x: cx - 10, y: 123.5, text: "地孔", anchor: .end, muted: true)

            // capacitor: two pads and the body
            SchematicElement.box(x: cx - 10, y: 54, w: 20, h: 14, cornerRadius: 0, fill: Self.padColor, stroke: nil)
            SchematicElement.box(x: cx - 10, y: 92, w: 20, h: 14, cornerRadius: 0, fill: Self.padColor, stroke: nil)
            SchematicElement.box(x: cx - 8, y: 68, w: 16, h: 24, cornerRadius: 0, fill: LabTheme.background, stroke: LabTheme.foreground, lineWidth: 1.25)
            SchematicElement.label(x: cx, y: 84.5, text: "C", size: 12)

            // chip
            SchematicElement.customPath(
                path: {
                    var p = Path()
                    p.move(to: CGPoint(x: 316, y: 56)); p.addLine(to: CGPoint(x: 326, y: 56))
                    p.move(to: CGPoint(x: 316, y: 80)); p.addLine(to: CGPoint(x: 326, y: 80))
                    p.move(to: CGPoint(x: 316, y: 104)); p.addLine(to: CGPoint(x: 326, y: 104))
                    return p
                }(),
                stroke: LabTheme.foreground,
                lineWidth: 1.5
            )
            SchematicElement.box(x: 252, y: 38, w: 64, h: 84, cornerRadius: 3, fill: LabTheme.background, stroke: LabTheme.foreground, lineWidth: 1.5)
            SchematicElement.label(x: 258, y: 66.5, text: "VDD", anchor: .start, size: 12, muted: true)
            SchematicElement.label(x: 258, y: 102.5, text: "GND", anchor: .start, size: 12, muted: true)
            SchematicElement.label(x: 294, y: 86, text: "芯片", bold: true)

            if d >= 10 {
                SchematicElement.label(x: (cx + 10 + 242) / 2, y: 84.5, text: "电流回路", color: loopColor)
            }

            // distance dimension
            SchematicElement.customPath(
                path: {
                    var p = Path()
                    p.move(to: CGPoint(x: xr, y: 140)); p.addLine(to: CGPoint(x: 242, y: 140))
                    p.move(to: CGPoint(x: xr, y: 134)); p.addLine(to: CGPoint(x: xr, y: 146))
                    p.move(to: CGPoint(x: 242, y: 134)); p.addLine(to: CGPoint(x: 242, y: 146))
                    return p
                }(),
                stroke: LabTheme.mutedForeground,
                lineWidth: 1.25
            )
            SchematicElement.label(x: (xr + 242) / 2, y: 160, text: "d = \(Int(d)) mm", muted: true)
        }
        .accessibilityLabel("俯视图：去耦电容离芯片电源脚 \(Int(d)) mm，电容、电源脚和地脚围成一个电流回路")

        let plot = LabPlotView(
            x: PlotAxis(min: 0, max: 30, label: "电容到电源脚的距离 (mm)"),
            y: PlotAxis(min: 0, max: 1000, label: "电压尖峰 (mV)"),
            series: [
                PlotSeries(
                    fn: { x in Self.spike(d: x, tr: tr) * 1000 },
                    label: "100 mA 在 \(SIFormat.sig(tr)) ns 内跳变",
                    color: LabTheme.Trace.voltage
                )
            ],
            markers: [
                PlotMarker(
                    x: d,
                    y: min(v * 1000, 1000),
                    label: v > 1 ? "\(SIFormat.formatSI(v, unit: "V"))（超出图外）" : SIFormat.formatSI(v, unit: "V"),
                    color: LabTheme.Trace.voltage
                )
            ],
            lines: [
                PlotRefLine(y: 165, label: "3.3 V 的 5%"),
                PlotRefLine(y: 330, label: "10%"),
            ],
            height: 210
        )

        return LabCard(
            title: "去耦电容离多远",
            hint: "把电容拉远、把电流跳变调快，看电源脚上的尖峰。回路电感按每毫米约 1 nH 粗略估算。",
            onReset: {
                d = 10
                tr = 5
            }
        ) {
            LabStage {
                if horizontalSizeClass == .regular {
                    HStack(alignment: .center, spacing: 24) {
                        schematic
                            .frame(maxWidth: 360)
                        plot
                    }
                } else {
                    VStack(spacing: 16) {
                        schematic
                        plot
                    }
                }
            }

            LabControls {
                LabSlider(label: "电容到电源脚的距离 d", value: $d, min: 1, max: 30, step: 1, format: { "\(Int($0)) mm" })
                LabSlider(label: "电流跳变用的时间", value: $tr, min: 1, max: 10, step: 0.5, format: { "\(SIFormat.sig($0)) ns" })
            }

            LabReadouts {
                LabReadout(label: "回路电感（粗估）", value: "约 \(SIFormat.sig(lNh, digits: 3)) nH")
                LabReadout(
                    label: "电流变化率",
                    value: "\(SIFormat.sig((Self.di / tr) * 1000, digits: 3)) A/μs",
                    color: LabTheme.Trace.current,
                    sub: "100 mA / \(SIFormat.sig(tr)) ns"
                )
                LabReadout(
                    label: "电源脚上的尖峰",
                    value: SIFormat.formatSI(v, unit: "V"),
                    color: LabTheme.Trace.voltage,
                    sub: "3.3 V 的 \(SIFormat.percent(ratio, decimals: ratio < 0.1 ? 1 : 0))"
                )
            }

            LabNote(tone: tone, text: note)
        }
    }
}
