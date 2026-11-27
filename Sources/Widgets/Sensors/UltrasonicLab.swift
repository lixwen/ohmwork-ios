import Combine
import SwiftUI

/// HC-SR04 in slow motion: a burst flies to the obstacle and back, and the Echo
/// pin stays high for exactly that round trip. Distance = speed of sound × time ÷ 2.
/// Mirrors `ohmwork/src/widgets/sensors/UltrasonicLab.tsx`.
struct UltrasonicLab: View {
    /// Right edge of the scene, in cm. The module is rated for 2...400 cm.
    private static let maxCm: Double = 450
    private static let rangeMin: Double = 2
    private static let rangeMax: Double = 400
    /// Speed of sound the firmware assumes (20 °C).
    private static let vAssumed: Double = 343
    /// Time axis of the timing plot, ms.
    private static let axisMs: Double = 40
    /// When the trigger fires on that axis, ms.
    private static let tFire: Double = 1
    /// The burst: 8 cycles of 40 kHz = 0.2 ms.
    private static let burst: Double = 0.2
    /// With no echo the module holds Echo high for about this long, ms.
    private static let timeout: Double = 38
    /// Slow motion: this many real milliseconds pass per second on screen.
    private static let msPerSecond: Double = 5

    // rows of the timing plot, as [low, high] on its y axis
    private static let trigRow: (Double, Double) = (3.7, 4.7)
    private static let soundRow: (Double, Double) = (2.0, 3.0)
    private static let echoRow: (Double, Double) = (0.3, 1.3)

    private static let soundColor: Color = LabTheme.Trace.third
    private static let echoColor: Color = LabTheme.Trace.second

    private enum SoundPhase {
        case idle, out, back
    }

    @State private var dist: Double = 100
    @State private var airTemp: Double = 20
    @State private var playing: Bool = true
    @State private var t: Double = 0
    @State private var lastTick: Date? = nil

    private let ticker = Timer.publish(every: 1.0 / 60.0, on: .main, in: .common).autoconnect()

    private func buildRulerElements(x0: CGFloat, x1: CGFloat, px: (Double) -> CGFloat) -> [SchematicElement] {
        var out: [SchematicElement] = []
        var base = Path()
        base.move(to: CGPoint(x: x0, y: 86))
        base.addLine(to: CGPoint(x: x1, y: 86))
        out.append(.customPath(path: base, stroke: LabTheme.inputBorder, lineWidth: 1))

        for cm in [0, 100, 200, 300, 400] {
            let xPos = px(Double(cm))
            var tick = Path()
            tick.move(to: CGPoint(x: xPos, y: 83))
            tick.addLine(to: CGPoint(x: xPos, y: 89))
            out.append(.customPath(path: tick, stroke: LabTheme.inputBorder, lineWidth: 1))
            out.append(.label(x: xPos, y: 101, text: cm == 0 ? "0" : "\(cm / 100) m", size: 12, muted: true))
        }
        return out
    }

    private func buildArcElements(
        phase: SoundPhase,
        soundAt: Double,
        tooFar: Bool,
        x0: CGFloat,
        cy: CGFloat,
        wallX: CGFloat,
        px: (Double) -> CGFloat
    ) -> [SchematicElement] {
        guard phase != .idle else { return [] }
        let dir: CGFloat = phase == .out ? 1 : -1
        let strength: Double = phase == .out ? 1.0 : (tooFar ? 0.25 : 0.7)
        var out: [SchematicElement] = []
        for j in 0..<3 {
            let xa = px(soundAt) - dir * CGFloat(j) * 7.0
            if xa < x0 + 4.0 || xa > wallX - 2.0 { continue }
            let h = CGFloat(16 - j * 4)
            var p = Path()
            p.move(to: CGPoint(x: xa - dir * 3.0, y: cy - h))
            p.addQuadCurve(
                to: CGPoint(x: xa - dir * 3.0, y: cy + h),
                control: CGPoint(x: xa + dir * 6.0, y: cy)
            )
            let alpha = (1.0 - Double(j) * 0.28) * strength
            out.append(.customPath(path: p, stroke: Self.soundColor.opacity(alpha), lineWidth: 2))
        }
        return out
    }

    var body: some View {
        // physics
        let vSound = 331.0 + 0.6 * airTemp // m/s
        let tEcho = ((2.0 * dist) / 100.0 / vSound) * 1000.0 // round trip, ms
        let blind = dist < Self.rangeMin
        let tooFar = dist > Self.rangeMax
        let echoHigh = tooFar ? Self.timeout : tEcho
        let computed = ((echoHigh / 1000.0) * Self.vAssumed * 100.0) / 2.0 // cm
        let error = computed - dist

        // animation clock on the plot's time axis
        let period = CircuitMath.clamp(Self.tFire + Self.burst + echoHigh + 4.0, min: 10.0, max: Self.axisMs)
        let now = (t * Self.msPerSecond).truncatingRemainder(dividingBy: period)
        let travelled = vSound * 0.1 * (now - Self.tFire) // cm since the burst left
        let phase: SoundPhase = travelled < 0 ? .idle : (travelled <= dist ? .out : (travelled <= 2.0 * dist ? .back : .idle))
        let soundAt = phase == .out ? travelled : 2.0 * dist - travelled

        let sending = now >= Self.tFire && now < Self.tFire + 1.5
        let hearing = !blind && !tooFar && now >= Self.tFire + tEcho && now < Self.tFire + tEcho + 1.5

        // timing plot
        let echoStrength = tooFar ? 0.06 : 0.25 + 0.65 * (50.0 / (dist + 50.0))
        let tReturn = Self.tFire + tEcho
        let soundPts: [(Double, Double)]
        if tEcho < Self.burst {
            soundPts = [
                (0, Self.soundRow.0),
                (Self.tFire, Self.soundRow.1),
                (tReturn + Self.burst, Self.soundRow.0),
                (Self.axisMs, Self.soundRow.0),
            ]
        } else {
            soundPts = [
                (0, Self.soundRow.0),
                (Self.tFire, Self.soundRow.1),
                (Self.tFire + Self.burst, Self.soundRow.0),
                (tReturn, Self.soundRow.0 + echoStrength),
                (tReturn + Self.burst, Self.soundRow.0),
                (Self.axisMs, Self.soundRow.0),
            ]
        }
        let echoPts: [(Double, Double)] = [
            (0, Self.echoRow.0),
            (Self.tFire + Self.burst, Self.echoRow.1),
            (Self.tFire + Self.burst + echoHigh, Self.echoRow.0),
            (Self.axisMs, Self.echoRow.0),
        ]
        let trigPts: [(Double, Double)] = [
            (0, Self.trigRow.0),
            (Self.tFire, Self.trigRow.1),
            (Self.tFire + 0.01, Self.trigRow.0),
            (Self.axisMs, Self.trigRow.0),
        ]

        let tempOff = abs(error) / dist > 0.015
        let tone: LabNoteTone = (blind || tooFar) ? .bad : (tempOff ? .warn : .neutral)
        let note: String
        if blind {
            note = "不到 2 cm：回波 \(SIFormat.fixed(tEcho * 1000.0, decimals: 0)) μs 就回来了，可发射头的 8 个脉冲要响 200 μs，余振还没停，接收头分不出哪一段是回波。这就是盲区。"
        } else if tooFar {
            note = "超过 4 m：回波太弱，模块收不到，Echo 一直高到约 38 ms 才超时。程序要把这么长的脉冲当成「没测到」，不能算成 6.5 m。"
        } else if tempOff {
            note = "气温 \(SIFormat.fixed(airTemp, decimals: 0)) °C 时声速是 \(SIFormat.fixed(vSound, decimals: 0)) m/s，程序却按 343 m/s 算，结果\(error > 0 ? "偏大" : "偏小")了 \(SIFormat.fixed(abs(error), decimals: 1)) cm。要测得准，就量一下气温再修正声速。"
        } else {
            note = "声音走了一个来回，共 \(2 * Int(dist)) cm，用时 \(SIFormat.fixed(tEcho, decimals: 2)) ms。距离 = (343 m/s × \(SIFormat.fixed(tEcho, decimals: 2)) ms) / 2 = \(SIFormat.fixed(computed, decimals: 1)) cm。"
        }

        return LabCard(
            title: "超声波测距实验台",
            hint: "拖距离，看 Echo 脉冲跟着变宽。动画放慢了 200 倍；再试试把障碍物贴到 2 cm 以内或推到 4 m 以外。",
            onReset: {
                dist = 100
                airTemp = 20
            },
            isPlaying: playing,
            onTogglePlay: {
                playing.toggle()
                lastTick = nil
            }
        ) {
            LabStage {
                VStack(spacing: 12) {
                    GeometryReader { geo in
                        let w = max(260.0, geo.size.width)
                        let h: CGFloat = 104
                        let x0: CGFloat = 40
                        let x1: CGFloat = w - 14
                        let cy: CGFloat = 50
                        let px: (Double) -> CGFloat = { cm in
                            x0 + CGFloat(cm / Self.maxCm) * (x1 - x0)
                        }
                        let wallX = px(dist)
                        let labelLeft = wallX > w - 120
                        let guidePath: Path = {
                            var p = Path()
                            p.move(to: CGPoint(x: x0, y: cy))
                            p.addLine(to: CGPoint(x: wallX, y: cy))
                            return p
                        }()
                        let rulerElements = buildRulerElements(x0: x0, x1: x1, px: px)
                        let arcElements = buildArcElements(
                            phase: phase,
                            soundAt: soundAt,
                            tooFar: tooFar,
                            x0: x0,
                            cy: cy,
                            wallX: wallX,
                            px: px
                        )

                        SchematicCanvas(width: w, height: h) {
                            SchematicElement.customPath(path: guidePath, stroke: LabTheme.border, lineWidth: 1.5, dashed: true)
                            rulerElements
                            // module
                            SchematicElement.box(
                                x: 10, y: 22, w: 30, h: 56,
                                cornerRadius: 3,
                                fill: LabTheme.background,
                                stroke: LabTheme.foreground,
                                lineWidth: 1.75
                            )
                            SchematicElement.circleShape(
                                x: 25, y: 36, r: 9,
                                fill: sending ? Self.soundColor.opacity(0.35) : LabTheme.background,
                                stroke: LabTheme.foreground,
                                lineWidth: 1.75
                            )
                            SchematicElement.circleShape(
                                x: 25, y: 64, r: 9,
                                fill: hearing ? Self.soundColor.opacity(0.35) : LabTheme.background,
                                stroke: LabTheme.foreground,
                                lineWidth: 1.75
                            )
                            SchematicElement.label(x: 25, y: 40.5, text: "发", size: 12)
                            SchematicElement.label(x: 25, y: 68.5, text: "收", size: 12)
                            arcElements
                            // obstacle
                            SchematicElement.box(x: wallX, y: 14, w: 5, h: 66, cornerRadius: 0, fill: LabTheme.foreground, stroke: nil)
                            SchematicElement.label(
                                x: labelLeft ? wallX - 8 : wallX + 12,
                                y: 26,
                                text: "障碍物 \(Int(dist)) cm",
                                anchor: labelLeft ? .end : .start
                            )
                        }
                        .accessibilityLabel("超声波模块向障碍物发出一串脉冲，再接收反射回来的回波")
                    }
                    .frame(height: 104)

                    LabPlotView(
                        x: PlotAxis(min: 0, max: Self.axisMs, label: "时间 (ms)"),
                        y: PlotAxis(
                            min: 0,
                            max: 5,
                            ticks: [Self.echoRow.0, Self.soundRow.0, Self.trigRow.0],
                            format: { v in v > 3 ? "Trig" : (v > 1.5 ? "超声" : "Echo") }
                        ),
                        series: [
                            PlotSeries(points: trigPts, label: "Trig：10 μs 触发脉冲", color: LabTheme.Trace.voltage, step: true),
                            PlotSeries(points: soundPts, label: "超声：发射和回波", color: Self.soundColor, step: true),
                            PlotSeries(points: echoPts, label: "Echo：高电平 \(tooFar ? "约 38" : SIFormat.fixed(tEcho, decimals: 2)) ms", color: Self.echoColor, step: true),
                        ],
                        lines: [
                            PlotRefLine(x: now, color: LabTheme.foreground)
                        ],
                        height: 200,
                        hoverEnabled: false
                    )
                    .accessibilityLabel("Trig、超声和 Echo 三路信号随时间的变化")
                }
            }

            LabControls {
                LabSlider(label: "障碍物距离", value: $dist, min: 1, max: Self.maxCm, step: 1, format: { "\(Int($0)) cm" })
                LabSlider(label: "气温", value: $airTemp, min: -10, max: 40, step: 1, format: { "\(SIFormat.fixed($0, decimals: 0)) °C" })
            }

            LabReadouts {
                LabReadout(
                    label: "Echo 高电平宽度",
                    value: tooFar ? "约 38 ms" : "\(SIFormat.fixed(tEcho, decimals: 2)) ms",
                    color: Self.echoColor,
                    sub: tooFar ? "超时" : "声音来回的时间"
                )
                LabReadout(
                    label: "程序算出的距离",
                    value: blind ? "不可靠" : (tooFar ? "没测到" : "\(SIFormat.fixed(computed, decimals: 1)) cm"),
                    sub: "按 343 m/s 计算"
                )
                LabReadout(label: "此刻的声速", value: "\(SIFormat.fixed(vSound, decimals: 0)) m/s", color: Self.soundColor)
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
