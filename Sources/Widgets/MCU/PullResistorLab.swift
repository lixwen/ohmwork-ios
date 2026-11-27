import Combine
import SwiftUI

private enum PullMode: String, Hashable {
    case up, down, float
}

/// A push button on an input pin, with a pull-up, a pull-down or nothing at all.
/// Shows the pin voltage as a scrolling trace and what the MCU reads;
/// without a resistor the released pin floats and the reading jumps around.
/// Mirrors `ohmwork/src/widgets/mcu/PullResistorLab.tsx`.
struct PullResistorLab: View {
    private static let vdd: Double = 3.3
    /// CMOS input thresholds: above 0.7·VDD is surely 1, below 0.3·VDD surely 0.
    private static let vih: Double = 0.7 * vdd
    private static let vil: Double = 0.3 * vdd
    /// Interference assumed to couple into the pin node (peak). Its voltage is this current times the pull resistor.
    private static let iNoise: Double = 2e-6
    /// The scope trace shows the last second, sampled on a fixed time grid so it scrolls without shimmering.
    private static let window: Double = 1.0
    private static let dtGrid: Double = 1.0 / 150.0

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @State private var mode: PullMode = .up
    @State private var pressed: Bool = false
    @State private var r: Double = 10000
    @State private var playing: Bool = true
    @State private var t: Double = 0
    @State private var lastTick: Date? = nil

    private let ticker = Timer.publish(every: 1.0 / 60.0, on: .main, in: .common).autoconnect()

    /// Pin voltage at time `tau` (s) for the present wiring.
    private static func pinVoltage(mode: PullMode, pressed: Bool, r: Double, tau: Double) -> Double {
        if mode == .float {
            if !pressed {
                return CircuitMath.clamp(
                    vdd / 2.0 + 2.6 * (0.75 * McuShared.smoothNoise(tau * 5.0, seed: 1) + 0.25 * McuShared.smoothNoise(tau * 23.0, seed: 2)),
                    min: 0,
                    max: vdd
                )
            }
            return 0
        }
        let wobble = r * iNoise * (0.7 * McuShared.smoothNoise(tau * 6.0, seed: 3) + 0.3 * McuShared.smoothNoise(tau * 19.0, seed: 4))
        if mode == .up {
            return pressed ? 0 : CircuitMath.clamp(vdd - wobble, min: 0, max: vdd)
        }
        return pressed ? vdd : CircuitMath.clamp(wobble, min: 0, max: vdd)
    }

    private static func traceSamples(mode: PullMode, pressed: Bool, r: Double, t: Double) -> (points: [(Double, Double)], lo: Double, hi: Double, vNow: Double) {
        var points: [(Double, Double)] = []
        var lo = vdd
        var hi = 0.0
        var k = Int(ceil((t - window) / dtGrid))
        while Double(k) * dtGrid <= t {
            let tau = Double(k) * dtGrid
            let v = pinVoltage(mode: mode, pressed: pressed, r: r, tau: tau)
            points.append((tau - t, v))
            lo = min(lo, v)
            hi = max(hi, v)
            k += 1
        }
        let vNow = pinVoltage(mode: mode, pressed: pressed, r: r, tau: t)
        points.append((0, vNow))
        lo = min(lo, vNow)
        hi = max(hi, vNow)
        return (points, lo, hi, vNow)
    }

    var body: some View {
        let traceData = Self.traceSamples(mode: mode, pressed: pressed, r: r, t: t)
        let points = traceData.points
        let lo = traceData.lo
        let hi = traceData.hi
        let vNow = traceData.vNow

        let bit = vNow > Self.vdd / 2.0 ? 1 : 0
        let reliable = lo >= Self.vih || hi <= Self.vil
        let hasR = mode != .float
        let i = hasR && pressed ? Self.vdd / r : 0.0
        let wobble = r * Self.iNoise
        let name = mode == .up ? "上拉" : "下拉"

        let tone: LabNoteTone
        let note: String
        if mode == .float {
            if pressed {
                tone = .warn
                note = "按住时，按键把引脚接到地，读到确定的 0。可是一松手，引脚又没人管了。"
            } else {
                tone = .bad
                note = "引脚悬空：没有任何东西决定它的电压，周围一点点干扰就能让读数在 0 和 1 之间乱跳。程序会以为有人在乱按按键。"
            }
        } else if pressed {
            if i > 0.002 {
                tone = .warn
                note = "读数没问题，但电阻太小：只要按住，就有 \(SIFormat.formatSI(i, unit: "A")) 白白从电源流到地。"
            } else {
                tone = .neutral
                note = "按下时，按键把引脚直接接到\(mode == .up ? "地" : " 3.3 V")，读到 \(bit)。电阻上流过 \(SIFormat.formatSI(i, unit: "A"))，小到可以不管。"
            }
        } else if wobble > Self.vil {
            tone = .bad
            note = "电阻太大：假设附近的干扰往引脚上耦合约 2 μA 的电流，它在 \(SIFormat.formatSI(r, unit: "Ω")) 上就是 \(SIFormat.fixed(wobble, decimals: 2)) V 的波动，\(mode == .up ? "高" : "低")电平已经靠不住。"
        } else if wobble > 0.3 {
            tone = .warn
            note = "松开时读到 \(bit)，但 \(SIFormat.formatSI(r, unit: "Ω")) 已经偏大：同样的干扰在它上面有 \(SIFormat.fixed(wobble, decimals: 2)) V 的波动，再大就会读错。"
        } else {
            tone = .good
            note = "松开时，\(name)电阻把引脚拉到 \(mode == .up ? "3.3 V" : "0 V")，读到 \(bit)。输入引脚几乎不取电流，电阻上没有压降。"
        }

        let buttonY: CGFloat = mode == .down ? 60 : 120
        let resistorY: CGFloat = mode == .down ? 120 : 60

        let schematic = SchematicCanvas(width: 250, height: 180) {
            if hasR {
                SchematicElement.rail(x: 80, y: 30, label: "3.3 V")
            } else {
                SchematicElement.label(x: 80, y: 56, text: "什么都没接", muted: true)
            }
            if hasR {
                SchematicElement.resistor(
                    x: 80,
                    y: resistorY,
                    rot: .r90,
                    label: "\(name)电阻",
                    value: SIFormat.formatSI(r, unit: "Ω"),
                    labelSide: .left
                )
            }
            SchematicElement.switchPart(
                x: 80,
                y: buttonY,
                rot: .r90,
                closed: pressed,
                onTap: { pressed.toggle() }
            )
            SchematicElement.label(x: 64, y: buttonY + 4.5, text: "按键", anchor: .end)
            SchematicElement.ground(x: 80, y: 150)
            SchematicElement.wire(points: [CGPoint(x: 80, y: 90), CGPoint(x: 151, y: 90)])
            if hasR {
                SchematicElement.junction(x: 80, y: 90)
                SchematicElement.wire(
                    points: [CGPoint(x: 80, y: 30), CGPoint(x: 80, y: 150)],
                    current: i,
                    scale: 0.0033,
                    color: .clear
                )
            }
            SchematicElement.label(
                x: 118,
                y: 82,
                text: "\(SIFormat.fixed(vNow, decimals: 2)) V",
                color: LabTheme.Trace.voltage
            )
            SchematicElement.chip(spec: ChipSpec(x: 200, y: 90, w: 70, h: 70, left: ["GPIO"]))
            SchematicElement.label(x: 200, y: 77, text: "读到 \(bit)", bold: true)
            SchematicElement.label(x: 200, y: 114, text: "单片机", muted: true)
        }
        .accessibilityLabel("按键接在单片机输入引脚上，配上拉或下拉电阻")

        let plot = LabPlotView(
            x: PlotAxis(min: -Self.window, max: 0, label: "时间 (s)", ticks: [-1, -0.75, -0.5, -0.25, 0]),
            y: PlotAxis(min: -0.3, max: 3.7, label: "引脚电压 (V)", ticks: [0, 1, 2, 3]),
            series: [
                PlotSeries(points: points, label: "引脚电压", color: LabTheme.Trace.voltage)
            ],
            lines: [
                PlotRefLine(y: Self.vih, label: "高于 2.31 V 才算 1"),
                PlotRefLine(y: Self.vil, label: "低于 0.99 V 才算 0"),
            ],
            height: 200
        )

        return LabCard(
            title: "按键、上拉与下拉",
            hint: "换三种接法，按下按键再松开，看引脚电压和单片机读到的值。再把电阻拖到两头试试。",
            onReset: {
                mode = .up
                pressed = false
                r = 10000
            },
            isPlaying: playing,
            onTogglePlay: {
                playing.toggle()
                lastTick = nil
            }
        ) {
            LabStage {
                if horizontalSizeClass == .regular {
                    HStack(alignment: .center, spacing: 20) {
                        schematic.frame(width: 250)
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
                LabSegmented("引脚外面怎么接", selection: $mode, options: [
                    (.up, "上拉"),
                    (.down, "下拉"),
                    (.float, "悬空"),
                ])
                VStack(alignment: .leading, spacing: 2) {
                    LabToggle(label: "按住按键", isOn: $pressed)
                    Text("也可以直接点图里的按键")
                        .font(.caption)
                        .foregroundStyle(LabTheme.mutedForeground)
                }
                LabSlider(
                    label: "电阻阻值",
                    value: $r,
                    min: 100,
                    max: 1e6,
                    unit: "Ω",
                    log: true,
                    snap: .e12,
                    disabled: !hasR
                )
            }

            LabReadouts {
                LabReadout(
                    label: "引脚电压",
                    value: "\(SIFormat.fixed(vNow, decimals: 2)) V",
                    color: LabTheme.Trace.voltage
                )
                LabReadout(
                    label: "单片机读到",
                    value: "\(bit)",
                    sub: reliable ? "稳定" : "不可靠"
                )
                LabReadout(
                    label: "电阻上的电流",
                    value: SIFormat.formatSI(i, unit: "A"),
                    color: LabTheme.Trace.current,
                    sub: "只在按住时流过"
                )
            }

            LabNote(tone: tone, text: note)
        }
        .onReceive(ticker) { tickDate in
            guard playing else {
                lastTick = nil
                return
            }
            guard let prev = lastTick else {
                lastTick = tickDate
                return
            }
            let dt = min(0.05, max(0, tickDate.timeIntervalSince(prev)))
            lastTick = tickDate
            t += dt
        }
    }
}
