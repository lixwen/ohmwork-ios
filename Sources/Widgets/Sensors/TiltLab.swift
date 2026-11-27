import Combine
import SwiftUI

/// A board on a pivot: gravity splits into the accelerometer's X and Z axes
/// (sin and cos of the tilt), and atan2 turns the two readings back into the
/// angle. Switch vibration on and the computed angle starts to jump.
/// Mirrors `ohmwork/src/widgets/sensors/TiltLab.tsx`.
struct TiltLab: View {
    /// Vibration added to each axis when the switch is on, in g (standard deviation).
    private static let vibration: Double = 0.15
    /// Samples per second, and how many the plot keeps (2 s).
    private static let rate: Double = 40
    private static let kept: Int = 80
    private static let noiseX: [Double] = SensorNoise.gaussianNoise(seed: 7, count: 1024)
    private static let noiseZ: [Double] = SensorNoise.gaussianNoise(seed: 1913, count: 1024)

    private static let axColor: Color = LabTheme.Trace.second
    private static let azColor: Color = LabTheme.Trace.third
    private static let estColor: Color = LabTheme.Trace.fourth

    // scene geometry: the board pivots about (cx, cy); 1 g is drawn gLen px long
    private static let cx: CGFloat = 130
    private static let cy: CGFloat = 112
    private static let gLen: Double = 72

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @State private var theta: Double = 30
    @State private var shake: Bool = false
    @State private var playing: Bool = true
    @State private var t: Double = 0
    @State private var lastTick: Date? = nil

    private let ticker = Timer.publish(every: 1.0 / 60.0, on: .main, in: .common).autoconnect()

    private static func rad(_ deg: Double) -> Double {
        (deg * .pi) / 180.0
    }

    private static func deg(_ r: Double) -> Double {
        (r * 180.0) / .pi
    }

    /// Tiny values print as 0, never as "-0.00".
    private static func tidy(_ v: Double, decimals: Int) -> String {
        SIFormat.fixed(abs(v) < 0.5 * pow(10.0, Double(-decimals)) ? 0 : v, decimals: decimals)
    }

    private func sample(at k: Int, sinTheta: Double, cosTheta: Double) -> (ax: Double, az: Double, angle: Double) {
        let count = Self.noiseX.count
        let idx = ((k % count) + count) % count
        let ax = sinTheta + (shake ? Self.vibration * Self.noiseX[idx] : 0)
        let az = cosTheta + (shake ? Self.vibration * Self.noiseZ[idx] : 0)
        return (ax, az, Self.deg(atan2(ax, az)))
    }

    private func buildHistory(kNow: Int, sinTheta: Double, cosTheta: Double) -> (history: [(Double, Double)], jitter: Double) {
        var history: [(Double, Double)] = []
        history.reserveCapacity(Self.kept + 1)
        var sumSq = 0.0
        for j in 0...Self.kept {
            let a = sample(at: kNow - Self.kept + j, sinTheta: sinTheta, cosTheta: cosTheta).angle
            history.append((Double(j - Self.kept) / Self.rate, a))
            sumSq += (a - theta) * (a - theta)
        }
        let jitter = sqrt(sumSq / Double(Self.kept + 1))
        return (history, jitter)
    }

    private func vectorElement(from: CGPoint, to: CGPoint, color: Color, width: CGFloat = 2, opacity: Double = 1) -> [SchematicElement] {
        let len = hypot(to.x - from.x, to.y - from.y)
        if len < 4 { return [] }
        let ux = (to.x - from.x) / len
        let uy = (to.y - from.y) / len
        let head = min(8.0, len * 0.6)
        let bx = to.x - ux * head
        let by = to.y - uy * head
        var p = Path()
        p.move(to: from)
        p.addLine(to: to)
        p.move(to: CGPoint(x: bx - uy * 4.0, y: by + ux * 4.0))
        p.addLine(to: to)
        p.addLine(to: CGPoint(x: bx + uy * 4.0, y: by - ux * 4.0))
        return [.customPath(path: p, stroke: color.opacity(opacity), lineWidth: width)]
    }

    var body: some View {
        let sinTheta = sin(Self.rad(theta))
        let cosTheta = cos(Self.rad(theta))
        let kNow = Int(floor(t * Self.rate))
        let cur = sample(at: kNow, sinTheta: sinTheta, cosTheta: cosTheta)
        let hist = buildHistory(kNow: kNow, sinTheta: sinTheta, cosTheta: cosTheta)

        // unit vectors of the board's axes on screen (y grows downward); positive tilt lifts the +X end
        let xHat = CGPoint(x: cosTheta, y: -sinTheta)
        let zHat = CGPoint(x: -sinTheta, y: -cosTheta)
        let at: (CGPoint, Double) -> CGPoint = { along, d in
            CGPoint(x: Self.cx + along.x * CGFloat(d), y: Self.cy + along.y * CGFloat(d))
        }
        // what each axis senses, drawn as a share of the gravity arrow
        let xTip = at(xHat, -Self.gLen * cur.ax)
        let zTip = at(zHat, -Self.gLen * cur.az)
        let sumTip = CGPoint(x: xTip.x + zTip.x - Self.cx, y: xTip.y + zTip.y - Self.cy)
        let xAxisFrom = at(xHat, 64)
        let xAxisTo = at(xHat, 90)
        let xName = at(xHat, 102)
        let zAxisFrom = at(zHat, 16)
        let zAxisTo = at(zHat, 54)
        let zName = at(zHat, 66)

        let rotTransform = CGAffineTransform(translationX: Self.cx, y: Self.cy)
            .rotated(by: CGFloat(Self.rad(-theta)))
            .translatedBy(x: -Self.cx, y: -Self.cy)
        let boardPath = Path(roundedRect: CGRect(x: Self.cx - 60, y: Self.cy - 6, width: 120, height: 12), cornerRadius: 2)
            .applying(rotTransform)
        let chipPath = Path(CGRect(x: Self.cx - 11, y: Self.cy - 14, width: 22, height: 8))
            .applying(rotTransform)
        let paraPath: Path = {
            var p = Path()
            p.move(to: xTip)
            p.addLine(to: sumTip)
            p.addLine(to: zTip)
            return p
        }()
        let horizonPath: Path = {
            var p = Path()
            p.move(to: CGPoint(x: 24, y: 112))
            p.addLine(to: CGPoint(x: 236, y: 112))
            return p
        }()

        let note: String
        if shake {
            note = "加上 \(Self.vibration) g 的振动，算出的角度就在真实值附近乱跳，抖动约 ±\(SIFormat.fixed(hist.jitter, decimals: 0))°。加速度计分不清重力和振动，所以还要陀螺仪来帮忙。"
        } else if theta == 0 {
            note = "平放：重力全压在 Z 轴上，az = 1 g，ax = 0。"
        } else if abs(theta) == 90 {
            note = "竖起来了：重力全落在 X 轴上，Z 轴读数是 0。"
        } else {
            note = "板子倾斜 \(SIFormat.fixed(theta, decimals: 0))°：X 轴分到 sin θ = \(Self.tidy(sinTheta, decimals: 2)) g，Z 轴分到 cos θ = \(Self.tidy(cosTheta, decimals: 2)) g。atan2(ax, az) 把角度原样算了回来。"
        }

        let schematic = SchematicCanvas(width: 260, height: 230) {
            SchematicElement.customPath(path: horizonPath, stroke: LabTheme.border, lineWidth: 1.5, dashed: true)
            SchematicElement.customPath(path: boardPath, fill: LabTheme.background, stroke: LabTheme.foreground, lineWidth: 1.75)
            SchematicElement.customPath(path: chipPath, fill: LabTheme.foreground, stroke: nil)
            vectorElement(from: xAxisFrom, to: xAxisTo, color: LabTheme.mutedForeground, width: 1.5)
            vectorElement(from: zAxisFrom, to: zAxisTo, color: LabTheme.mutedForeground, width: 1.5)
            SchematicElement.label(x: xName.x, y: xName.y + 4.5, text: "X", muted: true)
            SchematicElement.label(x: zName.x, y: zName.y + 4.5, text: "Z", muted: true)
            vectorElement(from: CGPoint(x: Self.cx, y: Self.cy), to: CGPoint(x: Self.cx, y: Self.cy + CGFloat(Self.gLen)), color: LabTheme.faintForeground, width: 5, opacity: 0.45)
            SchematicElement.label(x: Self.cx - 12, y: Self.cy + CGFloat(Self.gLen) + 16, text: "重力 1 g", anchor: .end, muted: true)
            SchematicElement.customPath(path: paraPath, stroke: LabTheme.faintForeground, lineWidth: 1, dashed: true)
            vectorElement(from: CGPoint(x: Self.cx, y: Self.cy), to: xTip, color: Self.axColor, width: 2.5)
            vectorElement(from: CGPoint(x: Self.cx, y: Self.cy), to: zTip, color: Self.azColor, width: 2.5)
            SchematicElement.circleShape(x: Self.cx, y: Self.cy, r: 3, fill: LabTheme.foreground, stroke: nil)
        }
        .accessibilityLabel("一块倾斜的电路板，重力被分解到板子的 X 轴和 Z 轴上")

        let plot = LabPlotView(
            x: PlotAxis(min: -Double(Self.kept) / Self.rate, max: 0, label: "时间 (s)"),
            y: PlotAxis(min: -135, max: 135, label: "角度 (°)", ticks: [-90, -45, 0, 45, 90]),
            series: [
                PlotSeries(points: hist.history, label: "加速度计算出的角度", color: Self.estColor),
                PlotSeries(fn: { _ in theta }, label: "真实倾角", color: LabTheme.Trace.ref, dashed: true),
            ],
            height: 230
        )

        return LabCard(
            title: "用重力测倾角",
            hint: "拖倾角，看重力怎么分到 X、Z 两根轴上。再打开振动，看只靠加速度计算出来的角度有多抖。",
            onReset: {
                theta = 30
                shake = false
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
                        schematic.frame(width: 260)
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
                LabSlider(label: "倾角 θ", value: $theta, min: -90, max: 90, step: 1, unit: "°")
                VStack(alignment: .leading, spacing: 2) {
                    LabToggle(label: "加振动噪声", isOn: $shake)
                    Text("像电机在转或手在抖，每根轴多出约 0.15 g")
                        .font(.caption)
                        .foregroundStyle(LabTheme.mutedForeground)
                }
            }

            LabReadouts {
                LabReadout(label: "X 轴读数 ax", value: "\(Self.tidy(cur.ax, decimals: 2)) g", color: Self.axColor, sub: "g·sin θ")
                LabReadout(label: "Z 轴读数 az", value: "\(Self.tidy(cur.az, decimals: 2)) g", color: Self.azColor, sub: "g·cos θ")
                LabReadout(label: "反算角度 atan2(ax, az)", value: "\(Self.tidy(cur.angle, decimals: 1))°", color: Self.estColor)
                LabReadout(label: "角度抖动（最近 2 秒）", value: shake ? "±\(SIFormat.fixed(hist.jitter, decimals: 1))°" : "0°")
            }

            LabNote(tone: shake ? .warn : .neutral, text: note)
        }
        .onReceive(ticker) { tickDate in
            guard shake && playing else {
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
