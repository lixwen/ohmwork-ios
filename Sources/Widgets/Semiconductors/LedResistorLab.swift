import SwiftUI

/// Supply + resistor + LED: pick the colour, set the resistor, see the current,
/// the glow and what the resistor burns.
/// Mirrors `ohmwork/src/widgets/semiconductors/LedResistorLab.tsx`.
struct LedResistorLab: View {
    enum Hue: String, Hashable {
        case red, green, blue, white

        var spec: (name: String, vf: Double, nVt: Double, rs: Double, glow: LabTheme.Glow) {
            switch self {
            case .red: return ("红", 2.0, 0.05, 5, .red)
            case .green: return ("绿", 2.2, 0.05, 6, .green)
            case .blue: return ("蓝", 3.0, 0.07, 10, .blue)
            case .white: return ("白", 3.0, 0.07, 10, .white)
            }
        }
    }

    private static let iNom: Double = 0.01
    private static let iMax: Double = 0.02
    private static let e12: [Double] = [1, 1.2, 1.5, 1.8, 2.2, 2.7, 3.3, 3.9, 4.7, 5.6, 6.8, 8.2]

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @State private var vs: Double = 5
    @State private var r: Double = 330
    @State private var hue: Hue = .red

    private func ledLoop(vs: Double, r: Double, led: (name: String, vf: Double, nVt: Double, rs: Double, glow: LabTheme.Glow)) -> (i: Double, v: Double) {
        let isat = Self.iNom / (exp((led.vf - Self.iNom * led.rs) / led.nVt) - 1.0)
        let (vd, id) = CircuitMath.solveDiodeLoop(vs: vs, r: r + led.rs, is: isat, nVt: led.nVt)
        return (id, vd + id * led.rs)
    }

    /// The smallest E12 value not below `v` (v > 0).
    private static func ceilE12(_ v: Double) -> Double {
        let decade = pow(10.0, floor(log10(v)))
        for d in [decade, decade * 10.0] {
            for b in e12 {
                let raw = b * d
                let mag = ceil(log10(raw))
                let factor = pow(10.0, 3.0 - mag)
                let c = (raw * factor).rounded() / factor
                if c >= v * 0.999 { return c }
            }
        }
        return v
    }

    var body: some View {
        let led = hue.spec
        let (i, v) = ledLoop(vs: vs, r: r, led: led)
        let pr = i * i * r
        let headroom = vs - led.vf
        let suggested: Double? = headroom > 0 ? Self.ceilE12(headroom / Self.iNom) : nil
        let over = i > Self.iMax

        let (tone, note) = buildNote(led: led, i: i, v: v, pr: pr, headroom: headroom, over: over)

        let schematicView = SchematicCanvas(width: 260, height: 190) {
            SchematicElement.wire(
                points: [CGPoint(x: 40, y: 70), CGPoint(x: 40, y: 40), CGPoint(x: 95, y: 40)],
                current: i,
                scale: 0.02
            )
            SchematicElement.wire(
                points: [CGPoint(x: 155, y: 40), CGPoint(x: 210, y: 40), CGPoint(x: 210, y: 70)],
                current: i,
                scale: 0.02
            )
            SchematicElement.wire(
                points: [CGPoint(x: 210, y: 130), CGPoint(x: 210, y: 160), CGPoint(x: 40, y: 160), CGPoint(x: 40, y: 130)],
                current: i,
                scale: 0.02
            )
            SchematicElement.battery(
                x: 40,
                y: 100,
                rot: .r90,
                label: "电源",
                value: "\(SIFormat.fixed(vs, decimals: 1)) V"
            )
            SchematicElement.resistor(
                x: 125,
                y: 40,
                label: "R = \(SIFormat.formatSI(r, unit: "Ω"))"
            )
            SchematicElement.led(
                x: 210,
                y: 100,
                rot: .r90,
                glowColor: led.glow,
                brightness: i / Self.iMax,
                label: "LED",
                value: "\(SIFormat.fixed(v, decimals: 2)) V",
                labelSide: .left
            )
            SchematicElement.label(
                x: 125,
                y: 180,
                text: "I = \(SIFormat.formatSI(i, unit: "A"))",
                color: over ? LabTheme.Trace.power : LabTheme.Trace.current
            )
        }
        .accessibilityLabel("电源、限流电阻和一颗 LED 串成的回路")

        let plotView = LabPlotView(
            x: PlotAxis(min: 10, max: 10000, label: "限流电阻 (Ω)", log: true),
            y: PlotAxis(min: 0, max: 40, label: "LED 电流 (mA)"),
            series: [
                PlotSeries(
                    fn: { rx in ledLoop(vs: vs, r: rx, led: led).i * 1000.0 },
                    label: "\(SIFormat.fixed(vs, decimals: 1)) V 电源下\(led.name)色 LED 的电流",
                    color: LabTheme.Trace.current
                )
            ],
            markers: [
                PlotMarker(
                    x: r,
                    y: min(i * 1000.0, 40.0),
                    label: SIFormat.formatSI(i, unit: "A"),
                    color: over ? LabTheme.Trace.power : LabTheme.Trace.current
                )
            ],
            lines: [PlotRefLine(y: Self.iMax * 1000.0, label: "上限 20 mA", color: LabTheme.Trace.power)]
                + (suggested.map { [PlotRefLine(x: $0, label: "推荐 \(SIFormat.formatSI($0, unit: "Ω"))", color: LabTheme.Trace.good)] } ?? []),
            height: 220
        )

        LabCard(
            title: "LED 限流电阻实验台",
            hint: "换电源电压和 LED 颜色，再调电阻：电流要落在 20 mA 以下。试试把电阻拖到最小。",
            onReset: {
                vs = 5
                r = 330
                hue = .red
            }
        ) {
            LabStage {
                if horizontalSizeClass == .regular {
                    HStack(alignment: .center, spacing: 20) {
                        schematicView
                            .frame(width: 260)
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
                    min: 1.5,
                    max: 12,
                    step: 0.1,
                    format: { "\(SIFormat.fixed($0, decimals: 1)) V" },
                    color: LabTheme.Trace.voltage
                )
                LabSlider(
                    label: "限流电阻 R",
                    value: $r,
                    min: 10,
                    max: 10000,
                    unit: "Ω",
                    log: true,
                    snap: .e12
                )
                LabSegmented(
                    "LED 颜色",
                    selection: $hue,
                    options: [
                        (.red, "红"),
                        (.green, "绿"),
                        (.blue, "蓝"),
                        (.white, "白"),
                    ]
                )
            }

            LabReadouts {
                LabReadout(
                    label: "LED 电流",
                    value: SIFormat.formatSI(i, unit: "A"),
                    color: over ? LabTheme.Trace.power : LabTheme.Trace.current
                )
                LabReadout(
                    label: "LED 两端电压",
                    value: "\(SIFormat.fixed(v, decimals: 2)) V",
                    color: LabTheme.Trace.voltage
                )
                LabReadout(
                    label: "亮度",
                    value: SIFormat.percent(min(1.0, i / Self.iMax)),
                    sub: "以 20 mA 为 100%"
                )
                LabReadout(
                    label: "电阻功耗",
                    value: SIFormat.formatSI(pr, unit: "W"),
                    color: LabTheme.Trace.power
                )
                LabReadout(
                    label: "推荐阻值",
                    value: suggested.map { SIFormat.formatSI($0, unit: "Ω") } ?? "—",
                    color: LabTheme.Trace.good,
                    sub: suggested != nil ? "按 10 mA 算，往大取标准值" : "电源电压不够点亮"
                )
            }

            LabNote(tone: tone, text: note)
        }
    }

    private func buildNote(
        led: (name: String, vf: Double, nVt: Double, rs: Double, glow: LabTheme.Glow),
        i: Double,
        v: Double,
        pr: Double,
        headroom: Double,
        over: Bool
    ) -> (LabNoteTone, String) {
        var tone: LabNoteTone = .neutral
        var note: String

        if over {
            tone = .bad
            if i > 0.1 {
                note = "电流 \(SIFormat.formatSI(i, unit: "A"))，是 20 mA 上限的 \(SIFormat.fixed(i / Self.iMax, decimals: 0)) 倍，LED 会立刻烧毁。把电阻换大。"
            } else if i > 0.03 {
                note = "电流 \(SIFormat.formatSI(i, unit: "A"))，远超 20 mA 的上限。LED 会过热、很快变暗，用不了多久就烧毁。把电阻换大。"
            } else {
                note = "电流 \(SIFormat.formatSI(i, unit: "A"))，超过了 20 mA 的额定值。一时烧不掉，但 LED 发热变多、寿命缩短。把电阻换大一档。"
            }
        } else if i < 1e-4 && headroom <= 0 {
            tone = .warn
            note = "电源只有 \(SIFormat.fixed(vs, decimals: 1)) V，比这颗 LED 的导通电压（约 \(SIFormat.fixed(led.vf, decimals: 1)) V）还低，电流几乎为 0，点不亮。换多小的电阻都没用。"
        } else if i < 1e-3 {
            tone = .warn
            note = "电流只有 \(SIFormat.formatSI(i, unit: "A"))，LED 很暗，亮一点的环境里几乎看不出来。把电阻换小。"
        } else if i < 5e-3 {
            note = "电流 \(SIFormat.formatSI(i, unit: "A"))：不算亮，但做指示灯够用，还省电。"
        } else {
            tone = .good
            note = "电流 \(SIFormat.formatSI(i, unit: "A"))，落在 5–20 mA 之间，亮度合适。LED 自己占 \(SIFormat.fixed(v, decimals: 2)) V，电阻分担剩下的 \(SIFormat.fixed(vs - v, decimals: 2)) V。"
        }

        if !over && i >= 1e-4 && headroom < 0.8 {
            if tone == .good { tone = .neutral }
            note += "电源电压和 LED 的导通电压太接近，Vf 稍有偏差电流就差一大截，这种搭配亮度很难做一致。"
        }
        if pr > 0.25 {
            note += "电阻要耗 \(SIFormat.formatSI(pr, unit: "W"))，普通的 1/4 W 电阻也会烧。"
        } else if pr > 0.1 && !over {
            note += "电阻要耗 \(SIFormat.formatSI(pr, unit: "W"))，0603 贴片电阻（0.1 W）扛不住，要换大一号的封装。"
        }

        return (tone, note)
    }
}
