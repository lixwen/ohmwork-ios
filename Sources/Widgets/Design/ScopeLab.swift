import Combine
import SwiftUI

/// Time base, vertical scale and trigger on a 1 kHz signal: why a waveform stands still or runs away.
/// Mirrors `ohmwork/src/widgets/design/ScopeLab.tsx`.
struct ScopeLab: View {
    /*
     * A simulated oscilloscope. The signal is 1 kHz (square, sine or PWM); the
     * screen is 10 × 8 divisions with 0 V two divisions above the bottom edge.
     */
    private static let period: Double = 1e-3
    private static let timeDivs: [Double] = [50e-6, 100e-6, 200e-6, 500e-6, 1e-3, 2e-3, 5e-3]
    private static let voltDivs: [Double] = [0.2, 0.5, 1, 2, 5]
    private static let divUp: CGFloat = 6
    private static let divDown: CGFloat = 2

    private enum Kind: String, Hashable {
        case square, sine, pwm

        var name: String {
            switch self {
            case .square: return "方波"
            case .sine: return "正弦波"
            case .pwm: return "PWM"
            }
        }

        var lo: Double {
            switch self {
            case .square: return 0
            case .sine: return -1.5
            case .pwm: return 0
            }
        }

        var hi: Double {
            switch self {
            case .square: return 3.3
            case .sine: return 1.5
            case .pwm: return 5
            }
        }

        var duty: Double {
            switch self {
            case .square: return 0.5
            case .sine: return 0
            case .pwm: return 0.25
            }
        }
    }

    @State private var kind: Kind = .square
    @State private var ti: Double = 2
    @State private var vi: Double = 2
    @State private var level: Double = 1
    @State private var trig: Bool = false
    @State private var playing: Bool = true
    @State private var time: Double = 0
    @State private var lastTick: Date? = nil

    private let ticker = Timer.publish(every: 1.0 / 60.0, on: .main, in: .common).autoconnect()

    private static func pick(_ list: [Double], index: Double) -> Double {
        let idx = min(list.count - 1, max(0, Int(index.rounded())))
        return list[idx]
    }

    private static func tracePath(
        kind: Kind,
        t0: Double,
        span: Double,
        xOf: (Double) -> CGFloat,
        yOf: (Double) -> CGFloat
    ) -> Path {
        var path = Path()
        if kind == .sine {
            let n = 1200
            for i in 0...n {
                let t = t0 + (span * Double(i)) / Double(n)
                let pt = CGPoint(x: xOf(t), y: yOf(kind.hi * sin((CircuitMath.tau * t) / period)))
                if i == 0 {
                    path.move(to: pt)
                } else {
                    path.addLine(to: pt)
                }
            }
            return path
        }

        // square and PWM: exact edges, rising at k·T and falling at (k + duty)·T
        let first = Int(floor(t0 / period))
        let phase = t0 / period - Double(first)
        var currentY = yOf(phase < kind.duty ? kind.hi : kind.lo)
        path.move(to: CGPoint(x: xOf(t0), y: currentY))

        var k = first
        while Double(k) * period <= t0 + span {
            let edges: [(Double, Double)] = [
                (Double(k) * period, kind.hi),
                ((Double(k) + kind.duty) * period, kind.lo),
            ]
            for (t, v) in edges {
                if t > t0 && t < t0 + span {
                    let px = xOf(t)
                    let py = yOf(v)
                    path.addLine(to: CGPoint(x: px, y: currentY))
                    path.addLine(to: CGPoint(x: px, y: py))
                    currentY = py
                }
            }
            k += 1
        }
        path.addLine(to: CGPoint(x: xOf(t0 + span), y: currentY))
        return path
    }

    var body: some View {
        let tdiv = Self.pick(Self.timeDivs, index: ti)
        let vdiv = Self.pick(Self.voltDivs, index: vi)
        let inRange = level > kind.lo && level < kind.hi
        let stable = trig && inRange

        // the instant the signal rises through the trigger level, within one period
        let tTrig = kind == .sine
            ? (asin(CircuitMath.clamp(level / kind.hi, min: -1, max: 1)) / CircuitMath.tau) * Self.period
            : 0
        // free-running: the picture starts at an arbitrary phase and slides at 1.7 divisions per second
        let tCentre = stable ? tTrig : (1.3 + time * 1.7) * tdiv
        let span = 10 * tdiv
        let t0 = tCentre - span / 2

        let levelColor = stable ? LabTheme.Trace.good : LabTheme.warning
        let vpp = kind.hi - kind.lo
        let cycles = span / Self.period
        let clipped = kind.hi / vdiv > Double(Self.divUp) || -kind.lo / vdiv > Double(Self.divDown)

        let scale: String = {
            if clipped { return "波形超出了屏幕，被边缘削掉了一截：把垂直档位调大。" }
            if vpp / vdiv < 1 { return "波形还占不到 1 格，读不准：把垂直档位调小。" }
            if cycles > 20 { return "一屏挤了 \(SIFormat.sig(cycles, digits: 2)) 个周期，看不清细节：把时基调小。" }
            if cycles < 1 { return "一屏装不下一个完整的周期：把时基调大。" }
            return ""
        }()

        let note: String
        if !trig {
            note = "触发关着。示波器每扫一屏，都从随便哪个时刻开始画，每一屏的起点都不一样，看上去波形就在屏幕上跑。"
        } else if !inRange {
            note = "触发电平 \(SIFormat.formatSI(level, unit: "V")) 在信号的范围（\(SIFormat.formatSI(kind.lo, unit: "V")) 到 \(SIFormat.formatSI(kind.hi, unit: "V"))）之外。信号永远碰不到这条线，示波器等不来触发，只好自己随便扫，波形照样跑。"
        } else {
            note = "每一屏都从「信号上升着穿过 \(SIFormat.formatSI(level, unit: "V"))」的那一刻对齐，画的总是同一段，所以波形站住了。"
        }

        let fullNote = scale.isEmpty ? note : "\(note) \(scale)"

        // Virtual screen geometry matching the web SVG at 420 px wide.
        let vw: CGFloat = 420
        let gx: CGFloat = 34
        let gy: CGFloat = 14
        let div = (vw - gx - 14) / 10
        let gw = div * 10
        let gh = div * 8
        let vh = gy + gh + 26

        return LabCard(
            title: "示波器",
            hint: "先打开触发，把触发电平拖进、拖出信号的范围；再调时基和垂直档位，把波形摆到合适的大小。",
            onReset: {
                kind = .square
                ti = 2
                vi = 2
                level = 1
                trig = false
            },
            isPlaying: playing,
            onTogglePlay: {
                playing.toggle()
                lastTick = nil
            }
        ) {
            LabStage {
                Canvas { ctx, size in
                    let s = min(size.width / vw, size.height / vh)
                    let ox = (size.width - vw * s) / 2
                    let oy = (size.height - vh * s) / 2
                    ctx.translateBy(x: ox, y: oy)
                    ctx.scaleBy(x: s, y: s)

                    let yZero = gy + Self.divUp * div
                    let xOf: (Double) -> CGFloat = { t in gx + CGFloat((t - t0) / span) * gw }
                    let yOf: (Double) -> CGFloat = { v in
                        CGFloat(CircuitMath.clamp(Double(yZero) - (v / vdiv) * Double(div), min: Double(gy), max: Double(gy + gh)))
                    }

                    // Screen background
                    ctx.fill(Path(CGRect(x: gx, y: gy, width: gw, height: gh)), with: .color(LabTheme.background))

                    // Grid lines
                    var grid = Path()
                    for i in 0...10 {
                        let x = gx + CGFloat(i) * div
                        grid.move(to: CGPoint(x: x, y: gy))
                        grid.addLine(to: CGPoint(x: x, y: gy + gh))
                    }
                    for i in 0...8 {
                        let y = gy + CGFloat(i) * div
                        grid.move(to: CGPoint(x: gx, y: y))
                        grid.addLine(to: CGPoint(x: gx + gw, y: y))
                    }
                    ctx.stroke(grid, with: .color(LabTheme.border), lineWidth: 1)

                    // Centre cross-hair & screen border
                    var cross = Path()
                    cross.move(to: CGPoint(x: gx + 5 * div, y: gy))
                    cross.addLine(to: CGPoint(x: gx + 5 * div, y: gy + gh))
                    cross.move(to: CGPoint(x: gx, y: gy + 4 * div))
                    cross.addLine(to: CGPoint(x: gx + gw, y: gy + 4 * div))
                    ctx.stroke(cross, with: .color(LabTheme.inputBorder), lineWidth: 1)
                    ctx.stroke(Path(CGRect(x: gx, y: gy, width: gw, height: gh)), with: .color(LabTheme.inputBorder), lineWidth: 1)

                    // 0 V reference marker
                    var zeroTri = Path()
                    zeroTri.move(to: CGPoint(x: gx - 7, y: yZero - 4))
                    zeroTri.addLine(to: CGPoint(x: gx - 1, y: yZero))
                    zeroTri.addLine(to: CGPoint(x: gx - 7, y: yZero + 4))
                    zeroTri.closeSubpath()
                    ctx.fill(zeroTri, with: .color(LabTheme.Trace.voltage))
                    ctx.draw(
                        Text("0 V").font(.system(size: 11).monospacedDigit()).foregroundColor(LabTheme.mutedForeground),
                        at: CGPoint(x: gx - 10, y: yZero),
                        anchor: .trailing
                    )

                    // Trigger level & trigger position
                    let yLevel = yZero - CGFloat(level / vdiv) * div
                    let levelOnScreen = yLevel >= gy && yLevel <= gy + gh
                    if trig && levelOnScreen {
                        var trigLine = Path()
                        trigLine.move(to: CGPoint(x: gx, y: yLevel))
                        trigLine.addLine(to: CGPoint(x: gx + gw, y: yLevel))
                        ctx.stroke(trigLine, with: .color(levelColor), style: StrokeStyle(lineWidth: 1.25, dash: [4, 4]))

                        var rightTri = Path()
                        rightTri.move(to: CGPoint(x: gx + gw + 9, y: yLevel - 4.5))
                        rightTri.addLine(to: CGPoint(x: gx + gw + 2, y: yLevel))
                        rightTri.addLine(to: CGPoint(x: gx + gw + 9, y: yLevel + 4.5))
                        rightTri.closeSubpath()
                        ctx.fill(rightTri, with: .color(levelColor))
                    }
                    if trig {
                        var topTri = Path()
                        topTri.move(to: CGPoint(x: gx + 5 * div - 4.5, y: gy - 9))
                        topTri.addLine(to: CGPoint(x: gx + 5 * div, y: gy - 2))
                        topTri.addLine(to: CGPoint(x: gx + 5 * div + 4.5, y: gy - 9))
                        topTri.closeSubpath()
                        ctx.fill(topTri, with: .color(levelColor))
                    }

                    // Waveform trace
                    let wave = Self.tracePath(kind: kind, t0: t0, span: span, xOf: xOf, yOf: yOf)
                    ctx.stroke(
                        wave,
                        with: .color(LabTheme.Trace.voltage),
                        style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round)
                    )

                    // Bottom scale strip
                    let stripY = gy + gh + 14
                    ctx.draw(
                        Text("\(SIFormat.formatSI(vdiv, unit: "V"))/格")
                            .font(.system(size: 11).monospacedDigit())
                            .foregroundColor(LabTheme.mutedForeground),
                        at: CGPoint(x: gx, y: stripY),
                        anchor: .leading
                    )
                    ctx.draw(
                        Text("\(SIFormat.formatSI(tdiv, unit: "s"))/格")
                            .font(.system(size: 11).monospacedDigit())
                            .foregroundColor(LabTheme.mutedForeground),
                        at: CGPoint(x: gx + gw / 2, y: stripY),
                        anchor: .center
                    )
                    ctx.draw(
                        Text(stable ? "已触发" : "未触发")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(levelColor),
                        at: CGPoint(x: gx + gw, y: stripY),
                        anchor: .trailing
                    )
                }
                .aspectRatio(vw / vh, contentMode: .fit)
                .frame(maxWidth: 448)
                .frame(maxWidth: .infinity)
                .accessibilityLabel("示波器屏幕：1 kHz \(kind.name)，\(stable ? "已触发，波形稳定" : "未触发，波形在滚动")")
            }

            LabControls {
                LabSegmented(
                    "被测信号（都是 1 kHz）",
                    selection: $kind,
                    options: [
                        (.square, "方波"),
                        (.sine, "正弦波"),
                        (.pwm, "PWM"),
                    ]
                )
                VStack(alignment: .leading, spacing: 2) {
                    LabToggle(label: "触发（上升沿）", isOn: $trig)
                    Text("对齐每一屏的起点")
                        .font(.caption)
                        .foregroundStyle(LabTheme.mutedForeground)
                }
                LabSlider(
                    label: "时基（横向每格）",
                    value: $ti,
                    min: 0,
                    max: Double(Self.timeDivs.count - 1),
                    step: 1,
                    format: { "\(SIFormat.formatSI(Self.pick(Self.timeDivs, index: $0), unit: "s"))/格" }
                )
                LabSlider(
                    label: "垂直档位（纵向每格）",
                    value: $vi,
                    min: 0,
                    max: Double(Self.voltDivs.count - 1),
                    step: 1,
                    format: { "\(SIFormat.formatSI(Self.pick(Self.voltDivs, index: $0), unit: "V"))/格" },
                    color: LabTheme.Trace.voltage
                )
                LabSlider(
                    label: "触发电平",
                    value: $level,
                    min: -3,
                    max: 6,
                    step: 0.1,
                    unit: "V",
                    disabled: !trig
                )
            }

            LabReadouts {
                LabReadout(
                    label: "频率",
                    value: "1 kHz",
                    sub: "一个周期 \(SIFormat.sig(Self.period / tdiv, digits: 3)) 格 × \(SIFormat.formatSI(tdiv, unit: "s"))"
                )
                LabReadout(
                    label: "峰峰值",
                    value: SIFormat.formatSI(vpp, unit: "V"),
                    color: LabTheme.Trace.voltage,
                    sub: "\(SIFormat.sig(vpp / vdiv, digits: 3)) 格 × \(SIFormat.formatSI(vdiv, unit: "V"))"
                )
                LabReadout(
                    label: "触发",
                    value: stable ? "已触发" : "未触发",
                    sub: stable ? "波形稳定" : "自由运行"
                )
            }

            LabNote(tone: (!stable || !scale.isEmpty) ? .warn : .good, text: fullNote)
        }
        .onReceive(ticker) { now in
            guard playing && !stable else {
                lastTick = nil
                return
            }
            guard let prev = lastTick else {
                lastTick = now
                return
            }
            let delta = min(0.05, max(0.0, now.timeIntervalSince(prev)))
            lastTick = now
            time += delta
        }
    }
}
