import Combine
import SwiftUI

/// 555 astable: C charges through RA + RB up to 2/3 VCC, discharges through RB down to 1/3 VCC, forever.
/// Mirrors `ohmwork/src/widgets/analog/Timer555Lab.tsx`.
struct Timer555Lab: View {
    private static let vcc: Double = 5
    private static let blinkLimit: Double = 10 // Hz: up to here the LED and the cursor follow the output in real time

    // 555 body (163, 130), 90 × 110, pins 30 apart:
    // DIS (104, 100), THR (104, 130), TRIG (104, 160), RST (148, 61), VCC (178, 61), OUT (222, 130), GND (163, 199)
    private static let chipSpec = ChipSpec(
        x: 163,
        y: 130,
        w: 90,
        h: 110,
        left: ["DIS", "THR", "TRIG"],
        right: ["OUT"],
        top: ["RST", "VCC"],
        bottom: ["GND"],
        pitch: 30
    )
    private static let pin = chipSpec.pins()
    private static let niceSteps: [Double] = [1, 1.5, 2, 3, 4, 5, 6, 8, 10]

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @State private var ra: Double = 10e3
    @State private var rb: Double = 68e3
    @State private var c: Double = 10e-6
    @State private var playing: Bool = true
    @State private var now: Double = 0
    @State private var lastTick: Date? = nil

    private let ticker = Timer.publish(every: 1.0 / 60.0, on: .main, in: .common).autoconnect()

    /// Frequencies below 1 Hz read better as "0.988 Hz" than "988 mHz".
    private func hertz(_ f: Double) -> String {
        f < 1 ? "\(SIFormat.sig(f)) Hz" : SIFormat.formatSI(f, unit: "Hz")
    }

    /// The next "round" number at or above v (1, 1.5, 2, 3 … × a power of ten), like a scope's time base.
    private static func niceCeil(_ v: Double) -> Double {
        let mag = pow(10.0, floor(log10(v)))
        let n = v / mag
        let mult = niceSteps.first(where: { $0 >= n - 1e-9 }) ?? 10.0
        return mult * mag
    }

    var body: some View {
        let ln2 = log(2.0)
        let tHigh = ln2 * (ra + rb) * c
        let tLow = ln2 * rb * c
        let period = tHigh + tLow
        let freq = 1.0 / period
        let duty = tHigh / period
        let slow = freq <= Self.blinkLimit

        // time axis: about three to four periods, in a unit that keeps the numbers short
        let k: Double = (3.0 * period >= 1.0) ? 1.0 : ((3.0 * period >= 1e-3) ? 1e-3 : 1e-6)
        let unit = k == 1.0 ? "s" : (k == 1e-3 ? "ms" : "μs")
        let span = Self.niceCeil((3.0 * period) / k)

        // capacitor voltage `p` seconds into a cycle that starts at 1/3 VCC
        let capAt: (Double) -> Double = { p in
            if p < tHigh {
                return Self.vcc * (1.0 - (2.0 / 3.0) * exp(-p / ((ra + rb) * c)))
            } else {
                return ((2.0 * Self.vcc) / 3.0) * exp(-(p - tHigh) / (rb * c))
            }
        }

        var capPts: [(Double, Double)] = []
        var outPts: [(Double, Double)] = []
        let cycles = Int(ceil((span * k) / period))
        capPts.reserveCapacity(cycles * 48 + 1)
        outPts.reserveCapacity(cycles * 2 + 1)
        for n in 0..<cycles {
            let t0 = Double(n) * period
            for i in 0..<24 {
                let dt = (tHigh * Double(i)) / 24.0
                capPts.append(((t0 + dt) / k, capAt(dt)))
            }
            for i in 0..<24 {
                let dt = tHigh + (tLow * Double(i)) / 24.0
                capPts.append(((t0 + dt) / k, capAt(dt)))
            }
            outPts.append((t0 / k, Self.vcc))
            outPts.append(((t0 + tHigh) / k, 0))
        }
        capPts.append(((Double(cycles) * period) / k, Self.vcc / 3.0))
        outPts.append(((Double(cycles) * period) / k, Self.vcc))

        // where "now" is on the plot, and what the circuit is doing at that instant
        let cursor = slow ? now.truncatingRemainder(dividingBy: span * k) : 0.0
        let phase = cursor.truncatingRemainder(dividingBy: period)
        let high = phase < tHigh
        let vCap = capAt(phase)
        let live = slow && playing
        let iFromRail = high ? (Self.vcc - vCap) / (ra + rb) : Self.vcc / ra
        let iIntoDis = high ? 0.0 : Self.vcc / ra + vCap / rb
        let iScale = Self.vcc / ra + (2.0 * Self.vcc) / 3.0 / rb

        let tone: LabNoteTone
        let note: String
        if slow {
            tone = .neutral
            let longTip = period > 20 ? "周期很长，把 C 或电阻调小会快一些。" : ""
            note = "LED 每 \(SIFormat.formatSI(period, unit: "s")) 闪一次：亮 \(SIFormat.formatSI(tHigh, unit: "s"))（电容经 RA + RB 充电到 2/3 电源电压），灭 \(SIFormat.formatSI(tLow, unit: "s"))（电容经 RB 放电到 1/3）。\(longTip)"
        } else if freq <= 50 {
            tone = .neutral
            note = "每秒闪 \(SIFormat.fixed(freq, decimals: 0)) 次：肉眼还能看出在抖，屏幕已经演示不出来，图上的 LED 改为显示平均亮度。"
        } else if freq <= 20e3 {
            tone = .neutral
            note = "\(hertz(freq))：闪得比眼睛快，LED 看起来一直亮着，亮度大约是占空比 \(SIFormat.percent(duty))。把输出接到喇叭上，就是一个 \(hertz(freq)) 的音调。"
        } else if freq <= 300e3 {
            tone = .neutral
            note = "\(SIFormat.formatSI(freq, unit: "Hz"))：已经超出人耳能听到的范围。红外遥控的 38 kHz 载波就可以这样产生。"
        } else {
            tone = .warn
            note = "\(SIFormat.formatSI(freq, unit: "Hz"))：接近经典 NE555 的极限（几百 kHz），实际输出的边沿会变形、频率也会偏。再快就该换别的振荡器了。"
        }

        let disPin = Self.pin["DIS"] ?? CGPoint(x: 104, y: 100)
        let thrPin = Self.pin["THR"] ?? CGPoint(x: 104, y: 130)
        let trigPin = Self.pin["TRIG"] ?? CGPoint(x: 104, y: 160)
        let rstPin = Self.pin["RST"] ?? CGPoint(x: 148, y: 61)
        let vccPin = Self.pin["VCC"] ?? CGPoint(x: 178, y: 61)

        let schematic = SchematicCanvas(width: 310, height: 244) {
            SchematicElement.wire(
                points: [CGPoint(x: 110, y: 40), CGPoint(x: 68, y: 40)],
                current: live ? iFromRail : nil,
                scale: iScale
            )
            SchematicElement.wire(points: [CGPoint(x: 110, y: 40), CGPoint(x: 178, y: 40), vccPin])
            SchematicElement.wire(points: [CGPoint(x: 148, y: 40), rstPin])
            SchematicElement.junction(x: 148, y: 40)
            SchematicElement.rail(x: 110, y: 40, label: "5 V")
            SchematicElement.resistor(x: 68, y: 70, rot: .r90, label: "RA", value: SIFormat.formatSI(ra, unit: "Ω"), labelSide: .left)
            SchematicElement.resistor(x: 68, y: 130, rot: .r90, label: "RB", value: SIFormat.formatSI(rb, unit: "Ω"), labelSide: .left)
            SchematicElement.capacitor(x: 68, y: 190, rot: .r90, label: "C", value: SIFormat.formatSI(c, unit: "F"), labelSide: .left)
            SchematicElement.ground(x: 68, y: 220)
            SchematicElement.wire(
                points: [CGPoint(x: 68, y: 100), disPin],
                current: live ? iIntoDis : nil,
                scale: iScale
            )
            SchematicElement.junction(x: 68, y: 100)
            SchematicElement.wire(points: [CGPoint(x: 68, y: 160), trigPin])
            SchematicElement.wire(points: [thrPin, CGPoint(x: 90, y: 130), CGPoint(x: 90, y: 160)])
            SchematicElement.junction(x: 68, y: 160)
            SchematicElement.junction(x: 90, y: 160)
            SchematicElement.chip(spec: Self.chipSpec)
            SchematicElement.label(x: 184, y: 160, text: "555", bold: true)
            SchematicElement.ground(x: 163, y: 199)
            SchematicElement.resistor(x: 252, y: 130, value: "330 Ω")
            SchematicElement.wire(points: [CGPoint(x: 282, y: 130), CGPoint(x: 282, y: 140)])
            SchematicElement.led(x: 282, y: 170, rot: .r90, glowColor: .red, brightness: slow ? (high ? 1 : 0) : duty)
            SchematicElement.ground(x: 282, y: 200)
            if slow {
                SchematicElement.label(
                    x: 84,
                    y: 210,
                    text: "\(SIFormat.fixed(vCap, decimals: 2)) V",
                    anchor: .start,
                    color: LabTheme.Trace.voltage
                )
            }
        }
        .accessibilityLabel("555 接成无稳态振荡器，输出驱动一颗 LED")

        var refLines: [PlotRefLine] = [
            PlotRefLine(y: (2.0 * Self.vcc) / 3.0),
            PlotRefLine(y: Self.vcc / 3.0),
        ]
        if slow {
            refLines.append(PlotRefLine(x: cursor / k, label: "现在"))
        }

        let plot = LabPlotView(
            x: PlotAxis(min: 0, max: span, label: "时间 (\(unit))"),
            y: PlotAxis(min: 0, max: 6, label: "电压 (V)", ticks: [0, Self.vcc / 3.0, (2.0 * Self.vcc) / 3.0, Self.vcc]),
            series: [
                PlotSeries(points: capPts, label: "电容电压", color: LabTheme.Trace.voltage),
                PlotSeries(points: outPts, label: "输出（3 脚）", color: LabTheme.Trace.second, step: true),
            ],
            lines: refLines,
            height: 240
        )

        return LabCard(
            title: "555 无稳态振荡器",
            hint: "调 RA、RB、C 改变频率和占空比。电容电压在 1/3 和 2/3 电源电压（两条虚线）之间来回，输出跟着翻转。",
            onReset: {
                ra = 10e3
                rb = 68e3
                c = 10e-6
            },
            isPlaying: slow ? playing : nil,
            onTogglePlay: slow ? {
                playing.toggle()
                lastTick = nil
            } : nil
        ) {
            LabStage {
                if horizontalSizeClass == .regular {
                    HStack(alignment: .center, spacing: 20) {
                        schematic.frame(width: 310)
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
                LabSlider(label: "电阻 RA", value: $ra, min: 1e3, max: 1e6, unit: "Ω", log: true, snap: .e12)
                LabSlider(label: "电阻 RB", value: $rb, min: 1e3, max: 1e6, unit: "Ω", log: true, snap: .e12)
                LabSlider(label: "电容 C", value: $c, min: 1e-9, max: 100e-6, unit: "F", log: true, snap: .e12)
            }

            LabReadouts {
                LabReadout(label: "频率", value: hertz(freq), color: LabTheme.Trace.second)
                LabReadout(label: "周期", value: SIFormat.formatSI(period, unit: "s"))
                LabReadout(
                    label: "占空比",
                    value: SIFormat.percent(duty, decimals: 1),
                    sub: "高 \(SIFormat.formatSI(tHigh, unit: "s"))，低 \(SIFormat.formatSI(tLow, unit: "s"))"
                )
            }

            LabNote(tone: tone, text: note)
        }
        .onReceive(ticker) { tickDate in
            guard playing && slow else {
                lastTick = nil
                return
            }
            guard let prev = lastTick else {
                lastTick = tickDate
                return
            }
            let dt = min(0.05, max(0, tickDate.timeIntervalSince(prev)))
            lastTick = tickDate
            now += dt
        }
    }
}
