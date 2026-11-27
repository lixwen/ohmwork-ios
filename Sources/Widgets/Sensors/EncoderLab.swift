import Combine
import SwiftUI

/// Incremental encoder: a slotted disc, two sensors a quarter pitch apart, and
/// the two square waves they make. Which one leads tells the direction; every
/// edge moves the counter by one.
/// Mirrors `ohmwork/src/widgets/sensors/EncoderLab.tsx`.
struct EncoderLab: View {
    /// Lines per revolution of this demo disc. Real ones have hundreds; 12 keeps the edges visible.
    private static let lines: Int = 12
    /// Counts per revolution when every edge of A and B is counted (×4 decoding).
    private static let counts: Int = lines * 4
    /// Width of the scope window, s.
    private static let window: Double = 1

    private static let aColor: Color = LabTheme.Trace.voltage
    private static let bColor: Color = LabTheme.Trace.second
    // rows of the scope plot, as [low, high] on its y axis
    private static let rowA: (Double, Double) = (2.1, 3.1)
    private static let rowB: (Double, Double) = (0.4, 1.4)

    // disc geometry: centre (100, 108), windows between r = 44 and r = 60, one every 30°
    private static let cx: CGFloat = 100
    private static let cy: CGFloat = 108

    private static func polarPoint(r: CGFloat, degFromTop: Double) -> CGPoint {
        let a = degFromTop * .pi / 180.0
        return CGPoint(x: cx + r * CGFloat(sin(a)), y: cy - r * CGFloat(cos(a)))
    }

    /// Combined path of all 12 windows on the unrotated disc.
    private static let windowsPath: Path = {
        var p = Path()
        let center = CGPoint(x: cx, y: cy)
        for j in 0..<lines {
            let a0 = Double(30 * j - 15)
            let a1 = Double(30 * j)
            p.move(to: polarPoint(r: 60, degFromTop: a0))
            p.addArc(center: center, radius: 60, startAngle: .degrees(a0 - 90), endAngle: .degrees(a1 - 90), clockwise: false)
            p.addLine(to: polarPoint(r: 44, degFromTop: a1))
            p.addArc(center: center, radius: 44, startAngle: .degrees(a1 - 90), endAngle: .degrees(a0 - 90), clockwise: true)
            p.closeSubpath()
        }
        return p
    }()

    private static let indexDotBasePath = Path(ellipseIn: CGRect(x: cx - 3.5, y: cy - 28.0 - 3.5, width: 7, height: 7))

    /// Sensor A looks at the top of the track; B sits a quarter of a line pitch further on (37.5° = 30° + 7.5°).
    private static let sensorA = CGPoint(x: cx, y: cy - 52)
    private static let sensorB = CGPoint(
        x: cx + 52.0 * CGFloat(sin(37.5 * .pi / 180.0)),
        y: cy - 52.0 * CGFloat(cos(37.5 * .pi / 180.0))
    )

    /// Quarter-cycle 0...3 for a position in counts: 0 -> A1 B0, 1 -> A1 B1, 2 -> A0 B1, 3 -> A0 B0.
    private static func quadrant(_ countsVal: Double) -> Int {
        let f = Int(floor(countsVal))
        return ((f % 4) + 4) % 4
    }

    private static func levelA(_ q: Int) -> Int { q < 2 ? 1 : 0 }
    private static func levelB(_ q: Int) -> Int { (q == 1 || q == 2) ? 1 : 0 }

    /// What a scope shows on A and B over the last `window` seconds, assuming the
    /// shaft has been turning steadily at `revPerSec` and is now at `now` counts.
    /// Edges are placed exactly, not sampled.
    private static func scope(now: Double, revPerSec: Double) -> (a: [(Double, Double)], b: [(Double, Double)], lastRise: Double?) {
        let then = now - revPerSec * Double(counts) * window
        var a: [(Double, Double)] = []
        var b: [(Double, Double)] = []
        var lastRise: Double? = nil

        func push(time: Double, q: Int) {
            a.append((time, levelA(q) != 0 ? rowA.1 : rowA.0))
            b.append((time, levelB(q) != 0 ? rowB.1 : rowB.0))
        }

        push(time: -window, q: quadrant(then))
        let span = now - then
        if abs(span) > 1e-9 {
            let timeOf: (Double) -> Double = { k in -window + ((k - then) / span) * window }
            if span > 0 {
                // forward: crossing integer k upward enters quarter-cycle k mod 4
                let kStart = Int(floor(then)) + 1
                let kEnd = Int(floor(now))
                if kStart <= kEnd {
                    for k in kStart...kEnd {
                        let q = ((k % 4) + 4) % 4
                        let tk = timeOf(Double(k))
                        push(time: tk, q: q)
                        if q == 0 { lastRise = tk }
                    }
                }
            } else {
                // reverse: crossing integer k downward enters quarter-cycle (k - 1) mod 4
                var k = Int(floor(then))
                while Double(k) > now {
                    let q = (((k - 1) % 4) + 4) % 4
                    let tk = timeOf(Double(k))
                    push(time: tk, q: q)
                    if q == 1 { lastRise = tk }
                    k -= 1
                }
            }
        }
        push(time: 0, q: quadrant(now))
        return (a, b, lastRise)
    }

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @State private var rpm: Double = 20
    @State private var pos: Double = 0
    @State private var playing: Bool = true
    @State private var lastTick: Date? = nil

    private let ticker = Timer.publish(every: 1.0 / 60.0, on: .main, in: .common).autoconnect()

    var body: some View {
        let revPerSec = rpm / 60.0
        // position in counts; the nudge keeps a value that should be a whole number from landing just below it
        let u = pos * Double(Self.counts) + 1e-9
        let count = Int(floor(u))
        let q = Self.quadrant(u)
        let aHigh = Self.levelA(q) == 1
        let bHigh = Self.levelB(q) == 1
        let angle = (Double(count) * 360.0) / Double(Self.counts)
        let rawDeg = (pos * 360.0).truncatingRemainder(dividingBy: 360.0)
        let discDeg = ((rawDeg + 360.0).truncatingRemainder(dividingBy: 360.0) * 100.0).rounded() / 100.0
        let sc = Self.scope(now: u, revPerSec: revPerSec)
        let forward = rpm > 0

        let note: String
        if rpm == 0 {
            note = "停住了：A、B 都不再跳变，计数停在 \(count)。这个数只存在计数器里，一断电就没了，所以增量式编码器上电后要先找零点。"
        } else if forward {
            note = "正转：A 先跳变，B 晚四分之一个周期跟上。每次 A 上升时 B 还是低电平，于是计数往上加。"
        } else {
            note = "反转：现在是 B 先跳变。每次 A 上升时 B 已经是高电平，于是计数往下减。"
        }

        let discTransform = CGAffineTransform(translationX: Self.cx, y: Self.cy)
            .rotated(by: CGFloat(discDeg * .pi / 180.0))
            .translatedBy(x: -Self.cx, y: -Self.cy)
        let rotatedWindows = Self.windowsPath.applying(discTransform)
        let rotatedDot = Self.indexDotBasePath.applying(discTransform)

        let schematic = SchematicCanvas(width: 200, height: 190) {
            SchematicElement.circleShape(
                x: Self.cx, y: Self.cy, r: 64,
                fill: LabTheme.inputBorder,
                stroke: LabTheme.foreground,
                lineWidth: 1.75
            )
            SchematicElement.customPath(path: rotatedWindows, fill: LabTheme.sunken, stroke: nil)
            SchematicElement.customPath(path: rotatedDot, fill: LabTheme.foreground, stroke: nil)
            SchematicElement.circleShape(
                x: Self.cx, y: Self.cy, r: 7,
                fill: LabTheme.background,
                stroke: LabTheme.foreground,
                lineWidth: 1.75
            )
            SchematicElement.circleShape(
                x: Self.sensorA.x, y: Self.sensorA.y, r: 6,
                fill: aHigh ? Self.aColor : LabTheme.background,
                stroke: LabTheme.foreground,
                lineWidth: 1.75
            )
            SchematicElement.circleShape(
                x: Self.sensorB.x, y: Self.sensorB.y, r: 6,
                fill: bHigh ? Self.bColor : LabTheme.background,
                stroke: LabTheme.foreground,
                lineWidth: 1.75
            )
            SchematicElement.label(x: 100, y: 34, text: "A", color: Self.aColor, bold: true)
            SchematicElement.label(x: 152, y: 48, text: "B", color: Self.bColor, bold: true)
        }
        .accessibilityLabel("带 12 个透光窗口的码盘，上方有 A、B 两个探头")

        let refLines: [PlotRefLine] = sc.lastRise.map { rise in
            [PlotRefLine(x: rise, label: forward ? "A 上升，B 是低" : "A 上升，B 是高")]
        } ?? []

        let plot = LabPlotView(
            x: PlotAxis(min: -Self.window, max: 0, label: "时间 (s)"),
            y: PlotAxis(
                min: 0,
                max: 4,
                ticks: [Self.rowB.0, Self.rowA.0],
                format: { v in v > 1.5 ? "A" : "B" }
            ),
            series: [
                PlotSeries(points: sc.a, label: "A 相", color: Self.aColor, step: true),
                PlotSeries(points: sc.b, label: "B 相", color: Self.bColor, step: true),
            ],
            lines: refLines,
            height: 190,
            hoverEnabled: false
        )
        .accessibilityLabel("A、B 两相方波随时间的变化")

        return LabCard(
            title: "正交编码器实验台",
            hint: "码盘每圈 12 线，A、B 两个探头错开四分之一格。拖转速，把它拖到负数让码盘反转，看哪一路先跳变。",
            onReset: {
                rpm = 20
                pos = 0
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
                        schematic.frame(width: 200)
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
                LabSlider(
                    label: "转速（正数顺时针，负数逆时针）",
                    value: $rpm,
                    min: -60,
                    max: 60,
                    step: 5,
                    format: { "\(SIFormat.fixed($0, decimals: 0)) 圈/分" }
                )
            }

            LabReadouts {
                LabReadout(
                    label: "方向",
                    value: rpm == 0 ? "停止" : (forward ? "正转" : "反转"),
                    sub: rpm == 0 ? "没有跳变" : (forward ? "A 领先 B" : "B 领先 A")
                )
                LabReadout(
                    label: "计数（4 倍频）",
                    value: SIFormat.fixed(Double(count), decimals: 0),
                    sub: "每圈 \(Self.counts) 个计数"
                )
                LabReadout(
                    label: "转过的角度",
                    value: "\(SIFormat.fixed(angle, decimals: 1))°",
                    sub: "1 个计数 = \(360 / Self.counts)°"
                )
                LabReadout(
                    label: "A 相频率",
                    value: SIFormat.formatSI(abs(revPerSec) * Double(Self.lines), unit: "Hz"),
                    color: Self.aColor
                )
            }

            LabNote(text: note)
        }
        .onReceive(ticker) { tickDate in
            guard playing && rpm != 0 else {
                lastTick = nil
                return
            }
            guard let prev = lastTick else {
                lastTick = tickDate
                return
            }
            let dt = min(0.05, max(0, tickDate.timeIntervalSince(prev)))
            lastTick = tickDate
            pos += (rpm / 60.0) * dt
        }
    }
}
