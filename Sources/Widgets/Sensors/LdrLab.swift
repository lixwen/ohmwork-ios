import SwiftUI

/// Photoresistor + divider + comparator: a dusk switch. Light sets the divider
/// voltage; when it climbs above the threshold the comparator turns the lamp on.
/// Mirrors `ohmwork/src/widgets/sensors/LdrLab.tsx`.
struct LdrLab: View {
    private static let vcc: Double = 3.3
    /// Fixed resistor on top of the divider.
    private static let rTop: Double = 10_000
    /// Photoresistor as a power law, R = R10 · (E / 10 lx)^−γ: 15 kΩ at 10 lx, γ = 0.6.
    /// Roughly a GL5528-class part; real ones vary a lot from piece to piece.
    private static let rAt10Lx: Double = 15_000
    private static let gamma: Double = 0.6
    private static let luxMin: Double = 0.1
    private static let luxMax: Double = 100_000
    private static let lightColor: Color = LabTheme.catAmber

    private static func ldr(_ lux: Double) -> Double {
        rAt10Lx * pow(lux / 10.0, -gamma)
    }

    private static func divider(_ lux: Double) -> Double {
        let r = ldr(lux)
        return (vcc * r) / (r + rTop)
    }

    private static func scene(_ lux: Double) -> String {
        if lux < 1 { return "月光下" }
        if lux < 50 { return "黄昏或路灯下" }
        if lux < 1000 { return "室内灯光" }
        if lux < 20_000 { return "阴天室外" }
        return "晴天阳光下"
    }

    @State private var lux: Double = 200
    @State private var vth: Double = 1.65

    var body: some View {
        let r = Self.ldr(lux)
        let v = Self.divider(lux)
        let iDivider = Self.vcc / (r + Self.rTop)
        let lampOn = v > vth
        // the illuminance at which the divider output equals the threshold
        let rSwitch = (Self.rTop * vth) / (Self.vcc - vth)
        let luxSwitch = 10.0 * pow(rSwitch / Self.rAt10Lx, -1.0 / Self.gamma)
        let margin = abs(v - vth)
        let twitchy = margin < 0.05

        let tone: LabNoteTone = twitchy ? .warn : (lampOn ? .good : .neutral)
        let note: String
        if twitchy {
            note = "分压输出离阈值只差 \(SIFormat.fixed(margin * 1000.0, decimals: 0)) mV：一点噪声、一片云影就会让灯忽亮忽灭。实际电路要给比较器加一点迟滞。"
        } else if lampOn {
            note = "\(Self.scene(lux))（\(SIFormat.sig(lux)) lx）：光敏电阻升到 \(SIFormat.formatSI(r, unit: "Ω"))，分压输出 \(SIFormat.fixed(v, decimals: 2)) V 高过阈值，比较器输出高电平，灯亮了。"
        } else {
            note = "\(Self.scene(lux))（\(SIFormat.sig(lux)) lx）：光敏电阻只有 \(SIFormat.formatSI(r, unit: "Ω"))，分压输出 \(SIFormat.fixed(v, decimals: 2)) V 低于阈值，灯不亮。照度降到约 \(SIFormat.sig(luxSwitch, digits: 2)) lx 以下才会开灯。"
        }

        return LabCard(
            title: "天黑自动开灯",
            hint: "把光照往暗处拖，看分压输出越过阈值、灯亮起来。光敏电阻的阻值按幂律近似计算（10 lx 时 15 kΩ，γ = 0.6），真实器件个体差异很大。",
            onReset: {
                lux = 200
                vth = 1.65
            }
        ) {
            LabStage {
                VStack(spacing: 16) {
                    // Layout (340 x 216).
                    SchematicCanvas(width: 340, height: 216) {
                        SchematicElement.rail(x: 80, y: 40, label: "3.3 V")
                        SchematicElement.resistor(x: 80, y: 70, rot: .r90, label: "R", value: "10 kΩ", labelSide: .left)
                        SchematicElement.wire(points: [CGPoint(x: 80, y: 100), CGPoint(x: 80, y: 120)], current: iDivider, scale: 0.0004)
                        SchematicElement.wire(points: [CGPoint(x: 80, y: 110), CGPoint(x: 160, y: 110)])
                        SchematicElement.junction(x: 80, y: 110)
                        SchematicElement.label(x: 120, y: 102, text: "\(SIFormat.fixed(v, decimals: 2)) V", color: LabTheme.Trace.voltage)
                        SchematicElement.resistor(
                            x: 80, y: 150, rot: .r90,
                            label: "光敏电阻",
                            value: SIFormat.formatSI(r, unit: "Ω"),
                            labelSide: .left,
                            color: Self.lightColor
                        )
                        SchematicElement.arrow(from: CGPoint(x: 112, y: 132), to: CGPoint(x: 98, y: 146), color: Self.lightColor)
                        SchematicElement.arrow(from: CGPoint(x: 112, y: 148), to: CGPoint(x: 98, y: 162), color: Self.lightColor)
                        SchematicElement.ground(x: 80, y: 180)

                        SchematicElement.opAmp(x: 200, y: 124, plusOnTop: true, label: "比较器")
                        SchematicElement.wire(points: [CGPoint(x: 160, y: 138), CGPoint(x: 140, y: 138), CGPoint(x: 140, y: 166)])
                        SchematicElement.port(x: 140, y: 166, label: "阈值 \(SIFormat.fixed(vth, decimals: 2)) V", side: .bottom, color: LabTheme.Trace.good)

                        SchematicElement.wire(points: [CGPoint(x: 244, y: 124), CGPoint(x: 250, y: 124)], current: lampOn ? 0.004 : 0, scale: 0.005)
                        SchematicElement.resistor(x: 280, y: 124, value: "330 Ω")
                        SchematicElement.wire(points: [CGPoint(x: 310, y: 124), CGPoint(x: 310, y: 130)], current: lampOn ? 0.004 : 0, scale: 0.005)
                        SchematicElement.led(x: 310, y: 160, rot: .r90, glowColor: .amber, brightness: lampOn ? 1 : 0, label: "灯", labelSide: .left)
                        SchematicElement.ground(x: 310, y: 190)
                    }
                    .accessibilityLabel("光敏电阻分压接到比较器的同相端，比较器输出点亮一只 LED")

                    LabPlotView(
                        x: PlotAxis(min: Self.luxMin, max: Self.luxMax, label: "光照 (lx)", log: true),
                        y: PlotAxis(min: 0, max: Self.vcc, label: "分压输出 (V)", ticks: [0, 1, 2, 3]),
                        series: [
                            PlotSeries(fn: Self.divider, label: "分压输出：越暗越高", color: LabTheme.Trace.voltage)
                        ],
                        markers: [
                            PlotMarker(x: lux, y: v, label: "\(SIFormat.fixed(v, decimals: 2)) V", color: LabTheme.Trace.voltage)
                        ],
                        lines: [
                            PlotRefLine(y: vth, label: "阈值", color: LabTheme.Trace.good),
                            PlotRefLine(x: luxSwitch, label: "开灯点"),
                        ],
                        height: 200
                    )
                }
            }

            LabControls {
                LabSlider(label: "光照", value: $lux, min: Self.luxMin, max: Self.luxMax, format: { "\(SIFormat.sig($0)) lx" }, log: true, color: Self.lightColor)
                LabSlider(label: "比较器阈值", value: $vth, min: 0.3, max: 3, step: 0.05, format: { "\(SIFormat.fixed($0, decimals: 2)) V" }, color: LabTheme.Trace.good)
            }

            LabReadouts {
                LabReadout(label: "光敏电阻", value: SIFormat.formatSI(r, unit: "Ω"), color: Self.lightColor)
                LabReadout(label: "分压输出", value: "\(SIFormat.fixed(v, decimals: 2)) V", color: LabTheme.Trace.voltage)
                LabReadout(label: "开灯的照度", value: "约 \(SIFormat.sig(luxSwitch, digits: 2)) lx", sub: "低于它就开灯")
                LabReadout(label: "灯", value: lampOn ? "亮" : "灭", sub: lampOn ? "比较器输出高" : "比较器输出低")
            }

            LabNote(tone: tone, text: note)
        }
    }
}
