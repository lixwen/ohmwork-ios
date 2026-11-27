import SwiftUI

/// One click of the button: the instants (ms) at which the contact toggles while closing, then while opening.
private struct Bounce {
    let press: [Double]
    let release: [Double]
}

/// One press of a real push button: the raw pin signal bounces for a few
/// milliseconds, and the MCU counts every falling edge unless the firmware
/// waits for the level to settle. Drag the debounce time to see the count.
/// Mirrors `ohmwork/src/widgets/mcu/DebounceLab.tsx`.
struct DebounceLab: View {
    private static let vdd: Double = 3.3
    private static let tMax: Double = 80
    private static let ticks: [Double] = [0, 20, 40, 60, 80]

    /// What the lab shows before the first click: 4 falling edges on the way down, 1 more on the way up.
    private static let firstBounce = Bounce(
        press: [5, 5.9, 7.2, 8.1, 9.6, 10.5, 12],
        release: [33, 34.1, 35.4]
    )

    @State private var bounce: Bounce = firstBounce
    @State private var hold: Double = 10

    /// A fresh, random bounce pattern. Only called from the button action.
    private static func randomBounce() -> Bounce {
        func burst(start: Double, pairs: Int) -> [Double] {
            var out: [Double] = []
            var t = start
            for _ in 0..<(2 * pairs + 1) {
                out.append((t * 10.0).rounded() / 10.0)
                t += 0.8 + Double.random(in: 0..<1) * 1.2
            }
            return out
        }
        return Bounce(
            press: burst(start: 5, pairs: 1 + Int.random(in: 0..<3)),
            release: burst(start: 32 + Double.random(in: 0..<2), pairs: Int.random(in: 0..<3))
        )
    }

    /// Software debouncing: a new level only counts once the raw signal has held
    /// it for `hold` ms. Returns the instants at which the accepted state toggles
    /// (it starts high, so even entries are presses).
    private static func debounce(edges: [Double], hold: Double) -> [Double] {
        var out: [Double] = []
        var raw = 1
        var state = 1
        for (k, e) in edges.enumerated() {
            raw = 1 - raw
            let next = (k + 1 < edges.count) ? edges[k + 1] : Double.infinity
            if raw != state && next - e >= hold {
                state = raw
                out.append(e + hold)
            }
        }
        return out
    }

    /// Staircase points for a signal that starts high and toggles at each edge.
    private static func staircase(edges: [Double], high: Double) -> [(Double, Double)] {
        var pts: [(Double, Double)] = [(0, high)]
        var level = 1
        for e in edges {
            if e > tMax { break }
            level = 1 - level
            pts.append((e, Double(level) * high))
        }
        pts.append((tMax, Double(level) * high))
        return pts
    }

    var body: some View {
        let edges = bounce.press + bounce.release
        let clean = Self.debounce(edges: edges, hold: hold)
        let rawFalls = edges.count / 2
        let count = Int(ceil(Double(clean.count) / 2.0))
        let held = (bounce.release.first ?? 0) - (bounce.press.last ?? 0)
        let falls = clean.enumerated().compactMap { $0.offset % 2 == 0 ? $0.element : nil }

        let tone: LabNoteTone
        let note: String
        if count == 0 {
            tone = .bad
            note = "消抖时间 \(SIFormat.sig(hold)) ms 比这次按住的时间（约 \(SIFormat.fixed(held, decimals: 1)) ms）还长，这次按下没被认出来。真人按键通常按住 100 ms 以上，10–20 ms 的消抖不会漏。"
        } else if count == 1 {
            tone = .good
            note = "电平要保持 \(SIFormat.sig(hold)) ms 不变才算数。每一段弹跳都比这短，全被忽略，只数到 1 次按下。代价是晚 \(SIFormat.sig(hold)) ms 才反应，人感觉不出来。"
        } else if hold == 0 {
            tone = .warn
            note = "没有消抖：每个下降沿都被当成一次按下。你只按了一下，单片机数到 \(count) 次。"
        } else {
            tone = .warn
            note = "\(SIFormat.sig(hold)) ms 还不够：有的弹跳比它长，被当成了新的按下，数到 \(count) 次。"
        }

        let rawPts = Self.staircase(edges: edges, high: Self.vdd)
        let cleanPts = Self.staircase(edges: clean, high: 1)
        let markers = falls.filter { $0 <= Self.tMax }.map { x in
            PlotMarker(x: x, y: 0.5, color: LabTheme.Trace.power)
        }

        return LabCard(
            title: "按键抖动与消抖",
            hint: "按键接了上拉：松开是高电平，按下是低电平。按一下，再拖动消抖时间。",
            onReset: {
                bounce = Self.firstBounce
                hold = 10
            }
        ) {
            LabStage {
                VStack(alignment: .leading, spacing: 12) {
                    LabPlotView(
                        x: PlotAxis(min: 0, max: Self.tMax, ticks: Self.ticks),
                        y: PlotAxis(min: -0.5, max: 4, label: "引脚电压 (V)", ticks: [0, Self.vdd]),
                        series: [
                            PlotSeries(
                                points: rawPts,
                                label: "原始信号：触点在弹跳",
                                color: LabTheme.Trace.voltage,
                                step: true
                            )
                        ],
                        height: 150
                    )
                    .accessibilityLabel("按键引脚上的原始电压")

                    LabPlotView(
                        x: PlotAxis(min: 0, max: Self.tMax, label: "时间 (ms)", ticks: Self.ticks),
                        y: PlotAxis(min: -0.25, max: 1.5, label: "程序认定的电平 (0 / 1)", ticks: [0, 1]),
                        series: [
                            PlotSeries(
                                points: cleanPts,
                                label: "消抖之后",
                                color: LabTheme.Trace.second,
                                step: true
                            )
                        ],
                        markers: markers,
                        height: 170
                    )
                    .accessibilityLabel("消抖之后程序认定的电平")

                    Text("圆点：单片机在这里记下一次「按下」。为了看清弹跳，这次只按住了不到 30 ms。")
                        .font(.caption)
                        .foregroundStyle(LabTheme.mutedForeground)
                }
            }

            LabControls {
                VStack(alignment: .leading, spacing: 6) {
                    Text("按键")
                        .font(.caption)
                        .foregroundStyle(LabTheme.mutedForeground)
                    Button {
                        bounce = Self.randomBounce()
                    } label: {
                        Text("按下按键")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(LabTheme.foreground)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(LabTheme.background)
                            .clipShape(RoundedRectangle(cornerRadius: LabTheme.innerRadius))
                            .overlay(
                                RoundedRectangle(cornerRadius: LabTheme.innerRadius)
                                    .stroke(LabTheme.inputBorder, lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)
                }

                LabSlider(
                    label: "消抖时间",
                    value: $hold,
                    min: 0,
                    max: 30,
                    step: 0.5,
                    unit: "ms",
                    color: LabTheme.Trace.second
                )
            }

            LabReadouts {
                LabReadout(
                    label: "原始信号的下降沿",
                    value: "\(rawFalls) 个",
                    color: LabTheme.Trace.voltage
                )
                LabReadout(
                    label: "触点稳定闭合了",
                    value: "\(SIFormat.fixed(held, decimals: 1)) ms"
                )
                LabReadout(
                    label: "单片机数到",
                    value: "\(count) 次按下",
                    color: LabTheme.Trace.power
                )
            }

            LabNote(tone: tone, text: note)
        }
    }
}
