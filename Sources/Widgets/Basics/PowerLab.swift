import SwiftUI
import UIKit

/// Battery + resistor loop where the resistor heats up with P = V² / R, beside the P–V parabola.
struct PowerLab: View {
    private enum RatingId: String, CaseIterable, Hashable {
        case tenth = "0.1"
        case quarter = "0.25"
        case one = "1"

        var label: String {
            switch self {
            case .tenth: return "1/10 W"
            case .quarter: return "1/4 W"
            case .one: return "1 W"
            }
        }

        var watts: Double {
            switch self {
            case .tenth: return 0.1
            case .quarter: return 0.25
            case .one: return 1.0
            }
        }

        var displayName: String {
            switch self {
            case .tenth: return "1/10 W（0603 贴片）"
            case .quarter: return "1/4 W（常见直插）"
            case .one: return "1 W"
            }
        }
    }

    @State private var v: Double = 5
    @State private var r: Double = 100
    @State private var rating: RatingId = .quarter

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    var body: some View {
        let i = v / r
        let p = v * i
        let ratio = p / rating.watts
        let heat = CircuitMath.clamp(ratio, min: 0, max: 1)
        let bodyColor = Self.blend(LabTheme.foreground, LabTheme.Trace.power, t: heat)
        let glow = CircuitMath.clamp(ratio, min: 0, max: 3)

        let (tone, note) = statusNote(p: p, ratio: ratio)

        LabCard(
            title: "电阻发热实验台",
            hint: "调电压和电阻，看电阻上的功率。电压往上拉，注意功率涨得有多快。",
            onReset: {
                v = 5
                r = 100
                rating = .quarter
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
                    if glow > 0.25 {
                        SchematicElement.circleShape(
                            x: 210,
                            y: 90,
                            r: 12 + glow * 5,
                            fill: LabTheme.Trace.power.opacity(0.06 + glow * 0.09)
                        )
                    }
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
                    SchematicElement.resistor(
                        x: 210,
                        y: 90,
                        rot: .r90,
                        label: "电阻",
                        value: SIFormat.formatSI(r, unit: "Ω"),
                        labelSide: .left,
                        color: bodyColor
                    )
                    if ratio > 1 {
                        let heatAlpha = CircuitMath.clamp(ratio - 0.6, min: 0.4, max: 1.0)
                        SchematicElement.customPath(
                            path: Self.heatWavesPath(),
                            stroke: LabTheme.Trace.power.opacity(heatAlpha),
                            lineWidth: 1.5
                        )
                    }
                    SchematicElement.label(
                        x: 125,
                        y: 136,
                        text: "P = \(SIFormat.formatSI(p, unit: "W"))",
                        color: LabTheme.Trace.power
                    )
                }
                .accessibilityLabel("电池接一只电阻，电阻随功率升高而发红")

                let plot = LabPlotView(
                    x: PlotAxis(min: 0, max: 12, label: "电压 (V)"),
                    y: PlotAxis(min: 0, max: 1.5, label: "功率 (W)"),
                    series: [
                        PlotSeries(
                            fn: { x in (x * x) / r },
                            label: "\(SIFormat.formatSI(r, unit: "Ω")) 电阻的功率 P = V² ÷ R",
                            color: LabTheme.Trace.power
                        )
                    ],
                    markers: [
                        PlotMarker(
                            x: v,
                            y: p,
                            label: SIFormat.formatSI(p, unit: "W"),
                            color: LabTheme.Trace.power
                        )
                    ],
                    lines: [
                        PlotRefLine(y: rating.watts, label: "额定 \(rating.label)")
                    ],
                    height: 200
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
                LabSegmented(
                    "电阻的额定功率",
                    selection: $rating,
                    options: RatingId.allCases.map { ($0, $0.label) }
                )
            }

            LabReadouts {
                LabReadout(label: "电流 I = V/R", value: SIFormat.formatSI(i, unit: "A"), color: LabTheme.Trace.current)
                LabReadout(label: "功率 P = VI", value: SIFormat.formatSI(p, unit: "W"), color: LabTheme.Trace.power)
                LabReadout(label: "占额定功率", value: SIFormat.percent(ratio), sub: "额定 \(rating.displayName)")
            }

            LabNote(tone: tone, text: note)
        }
    }

    private func statusNote(p: Double, ratio: Double) -> (LabNoteTone, String) {
        if p == 0 {
            return (.neutral, "电压是 0，没有电流，电阻不发热。")
        }
        if ratio <= 0.5 {
            return (.good, "功率 \(SIFormat.formatSI(p, unit: "W"))，是额定 \(rating.label) 的 \(SIFormat.percent(ratio))。在一半以内，留有余量，可以长期工作。")
        }
        if ratio <= 1 {
            return (.warn, "功率 \(SIFormat.formatSI(p, unit: "W"))，已经用到额定 \(rating.label) 的 \(SIFormat.percent(ratio))。没超，但电阻会明显发烫。设计时一般只用到额定值的一半。")
        }
        if ratio <= 2 {
            return (.bad, "功率 \(SIFormat.formatSI(p, unit: "W"))，超过了额定的 \(rating.label)（\(SIFormat.percent(ratio))）。电阻会过热变色、阻值漂移，时间一长就烧坏。换额定功率更大的电阻，或者加大阻值。")
        }
        return (.bad, "功率 \(SIFormat.formatSI(p, unit: "W"))，是额定 \(rating.label) 的 \(SIFormat.sig(ratio, digits: 2)) 倍。这只电阻很快就会冒烟烧毁。")
    }

    private static func heatWavesPath() -> Path {
        Path { p in
            for x in [CGFloat(228), CGFloat(239)] {
                p.move(to: CGPoint(x: x, y: 108))
                p.addQuadCurve(to: CGPoint(x: x, y: 96), control: CGPoint(x: x - 5, y: 102))
                p.addQuadCurve(to: CGPoint(x: x, y: 84), control: CGPoint(x: x + 5, y: 90))
                p.addQuadCurve(to: CGPoint(x: x, y: 72), control: CGPoint(x: x - 5, y: 78))
            }
        }
    }

    private static func blend(_ a: Color, _ b: Color, t: Double) -> Color {
        let clamped = CGFloat(CircuitMath.clamp(t, min: 0, max: 1))
        return Color(uiColor: UIColor { trait in
            let ca = UIColor(a).resolvedColor(with: trait)
            let cb = UIColor(b).resolvedColor(with: trait)
            var r1: CGFloat = 0, g1: CGFloat = 0, b1: CGFloat = 0, a1: CGFloat = 0
            var r2: CGFloat = 0, g2: CGFloat = 0, b2: CGFloat = 0, a2: CGFloat = 0
            ca.getRed(&r1, green: &g1, blue: &b1, alpha: &a1)
            cb.getRed(&r2, green: &g2, blue: &b2, alpha: &a2)
            return UIColor(
                red: r1 + (r2 - r1) * clamped,
                green: g1 + (g2 - g1) * clamped,
                blue: b1 + (b2 - b1) * clamped,
                alpha: a1 + (a2 - a1) * clamped
            )
        })
    }
}
