import Combine
import SwiftUI

/// A 50 Ω line into an adjustable load. Γ = (ZL − Z0) / (ZL + Z0) sets how much
/// of the incident wave comes back and with which sign; the source is matched,
/// so what returns is absorbed there.
/// Mirrors `ohmwork/src/widgets/rf/ReflectionLab.tsx`.
struct ReflectionLab: View {
    private enum Signal: String, Hashable {
        case pulse, cw
    }

    private static let z0: Double = 50
    private static let lead: Double = 0.2
    private static let pulseWidth: Double = 0.06
    private static let cycle: Double = 2.0 + 2.0 * lead + 0.3
    private static let speed: Double = 0.55
    private static let start: Double = lead + 0.5
    private static let beta: Double = 2.0 * CircuitMath.tau

    private static let signalOptions: [(Signal, String)] = [
        (.pulse, "单个脉冲"),
        (.cw, "连续正弦波"),
    ]

    @State private var zl: Double = 150
    @State private var signal: Signal = .pulse
    @State private var playing: Bool = true
    @State private var t: Double = 0
    @State private var lastTick: Date? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let ticker = Timer.publish(every: 1.0 / 60.0, on: .main, in: .common).autoconnect()

    private static func pulse(_ x: Double) -> Double {
        let r = x / pulseWidth
        return exp(-(r * r))
    }

    private static func formatLoad(_ z: Double) -> String {
        if z == 0 { return "0 Ω（短路）" }
        if z.isFinite { return SIFormat.formatSI(z, unit: "Ω") }
        return "∞（开路）"
    }

    private func drawCanvas(
        ctx: inout GraphicsContext,
        width w: CGFloat,
        gamma: Double,
        incidentAt: Double,
        status: String
    ) {
        let xs: CGFloat = 30
        let xl = w - 30
        let len = xl - xs
        let y0: CGFloat = 84
        let unit: CGFloat = 30
        let n = 220

        let voltage: (Double) -> Double = { u in
            if signal == .pulse {
                return Self.pulse(u - incidentAt) + gamma * Self.pulse(u - (2.0 - incidentAt))
            } else {
                return cos(CircuitMath.tau * 0.5 * t - Self.beta * u) + gamma * cos(CircuitMath.tau * 0.5 * t - Self.beta * (2.0 - u))
            }
        }
        let envelope: (Double) -> Double = { u in
            sqrt(max(0.0, 1.0 + gamma * gamma + 2.0 * gamma * cos(2.0 * Self.beta * (1.0 - u))))
        }

        RfKit.drawLabel(in: &ctx, x: xs, y: 14, text: status, anchor: .start, size: 12, color: LabTheme.mutedForeground)

        // Voltage scale guides
        var guides = Path()
        guides.move(to: CGPoint(x: xs, y: y0 - unit))
        guides.addLine(to: CGPoint(x: xl, y: y0 - unit))
        guides.move(to: CGPoint(x: xs, y: y0 + unit))
        guides.addLine(to: CGPoint(x: xl, y: y0 + unit))
        ctx.stroke(guides, with: .color(LabTheme.border), lineWidth: 1)

        var loadGuide = Path()
        loadGuide.move(to: CGPoint(x: xl, y: 24))
        loadGuide.addLine(to: CGPoint(x: xl, y: 144))
        ctx.stroke(loadGuide, with: .color(LabTheme.border), style: StrokeStyle(lineWidth: 1, dash: [3, 4]))

        var zeroLine = Path()
        zeroLine.move(to: CGPoint(x: xs, y: y0))
        zeroLine.addLine(to: CGPoint(x: xl, y: y0))
        ctx.stroke(zeroLine, with: .color(LabTheme.inputBorder), lineWidth: 1)

        RfKit.drawLabel(in: &ctx, x: xs - 6, y: y0 - unit + 4, text: "+1", anchor: .end, size: 12, color: LabTheme.faintForeground)
        RfKit.drawLabel(in: &ctx, x: xs - 6, y: y0 + 4, text: "0", anchor: .end, size: 12, color: LabTheme.faintForeground)
        RfKit.drawLabel(in: &ctx, x: xs - 6, y: y0 + unit + 4, text: "−1", anchor: .end, size: 12, color: LabTheme.faintForeground)

        var wavePath = Path()
        var topEnv = Path()
        var botEnv = Path()
        for i in 0...n {
            let u = Double(i) / Double(n)
            let x = xs + CGFloat(u) * len
            let y = y0 - unit * CGFloat(voltage(u))
            if i == 0 {
                wavePath.move(to: CGPoint(x: x, y: y))
            } else {
                wavePath.addLine(to: CGPoint(x: x, y: y))
            }
            if signal == .cw {
                let e = unit * CGFloat(envelope(u))
                if i == 0 {
                    topEnv.move(to: CGPoint(x: x, y: y0 - e))
                    botEnv.move(to: CGPoint(x: x, y: y0 + e))
                } else {
                    topEnv.addLine(to: CGPoint(x: x, y: y0 - e))
                    botEnv.addLine(to: CGPoint(x: x, y: y0 + e))
                }
            }
        }

        if signal == .cw {
            let dashStyle = StrokeStyle(lineWidth: 1.25, lineCap: .round, lineJoin: .round, dash: [4, 4])
            ctx.stroke(topEnv, with: .color(LabTheme.Trace.ref), style: dashStyle)
            ctx.stroke(botEnv, with: .color(LabTheme.Trace.ref), style: dashStyle)
        }
        ctx.stroke(wavePath, with: .color(LabTheme.Trace.voltage), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))

        // Transmission line itself
        let lx = w - 14
        let baseStroke = StrokeStyle(lineWidth: 1.75, lineCap: .round, lineJoin: .round)

        ctx.fill(Path(CGRect(x: xs, y: 162, width: len, height: 28)), with: .color(LabTheme.muted))

        let endX = lx - (zl.isFinite ? 0 : 6)
        var conductors = Path()
        conductors.move(to: CGPoint(x: 14, y: 168))
        conductors.addLine(to: CGPoint(x: 14, y: 162))
        conductors.addLine(to: CGPoint(x: endX, y: 162))
        conductors.move(to: CGPoint(x: 14, y: 184))
        conductors.addLine(to: CGPoint(x: 14, y: 190))
        conductors.addLine(to: CGPoint(x: endX, y: 190))
        ctx.stroke(conductors, with: .color(LabTheme.foreground), style: baseStroke)

        // Source symbol
        let srcCircle = Path(ellipseIn: CGRect(x: 6, y: 168, width: 16, height: 16))
        ctx.fill(srcCircle, with: .color(LabTheme.sunken))
        ctx.stroke(srcCircle, with: .color(LabTheme.foreground), style: baseStroke)

        var sine = Path()
        sine.move(to: CGPoint(x: 9, y: 176))
        sine.addCurve(to: CGPoint(x: 14, y: 176), control1: CGPoint(x: 10.5, y: 171), control2: CGPoint(x: 12.5, y: 171))
        sine.addCurve(to: CGPoint(x: 19, y: 176), control1: CGPoint(x: 15.5, y: 181), control2: CGPoint(x: 17.5, y: 181))
        ctx.stroke(sine, with: .color(LabTheme.foreground), style: StrokeStyle(lineWidth: 1.25, lineCap: .round))

        RfKit.drawLabel(in: &ctx, x: (xs + xl) / 2.0, y: 180.5, text: "传输线 Z₀ = \(Int(Self.z0)) Ω", size: 12, color: LabTheme.mutedForeground)

        // Load symbol
        if zl == 0 {
            var short = Path()
            short.move(to: CGPoint(x: lx, y: 162))
            short.addLine(to: CGPoint(x: lx, y: 190))
            ctx.stroke(short, with: .color(LabTheme.foreground), style: baseStroke)
        } else if zl.isFinite {
            var leads = Path()
            leads.move(to: CGPoint(x: lx, y: 162))
            leads.addLine(to: CGPoint(x: lx, y: 168))
            leads.move(to: CGPoint(x: lx, y: 184))
            leads.addLine(to: CGPoint(x: lx, y: 190))
            ctx.stroke(leads, with: .color(LabTheme.foreground), style: baseStroke)
            let box = Path(CGRect(x: lx - 5, y: 168, width: 10, height: 16))
            ctx.fill(box, with: .color(LabTheme.sunken))
            ctx.stroke(box, with: .color(LabTheme.foreground), style: baseStroke)
        } else {
            for py in [162.0, 190.0] {
                let term = Path(ellipseIn: CGRect(x: lx - 6 - 2.5, y: py - 2.5, width: 5, height: 5))
                ctx.fill(term, with: .color(LabTheme.sunken))
                ctx.stroke(term, with: .color(LabTheme.foreground), style: baseStroke)
            }
        }

        RfKit.drawLabel(in: &ctx, x: 4, y: 208, text: "信号源 \(Int(Self.z0)) Ω", anchor: .start, size: 12, color: LabTheme.mutedForeground)
        let loadShort = zl == 0 ? "短路" : (zl.isFinite ? SIFormat.formatSI(zl, unit: "Ω") : "开路")
        RfKit.drawLabel(in: &ctx, x: w - 4, y: 208, text: "负载 \(loadShort)", anchor: .end, size: 12, color: LabTheme.mutedForeground)
    }

    var body: some View {
        let gamma = zl == 0 ? -1.0 : (zl.isFinite ? (zl - Self.z0) / (zl + Self.z0) : 1.0)
        let mag = abs(gamma)
        let vswr = mag >= 1.0 ? Double.infinity : (1.0 + mag) / (1.0 - mag)
        let returnLoss = mag == 0 ? Double.infinity : 20.0 * log10(1.0 / mag)
        let reflected = mag * mag
        let gammaText = gamma == 0 ? "0" : "\(gamma > 0 ? "+" : "−")\(SIFormat.fixed(mag, decimals: 2))"

        let travelled = (Self.start + t * Self.speed).truncatingRemainder(dividingBy: Self.cycle)
        let incidentAt = travelled - Self.lead

        let status: String
        if signal == .cw {
            status = mag == 0
                ? "行波：包络处处一样高"
                : "包络最高 \(SIFormat.fixed(1.0 + mag, decimals: 2))，最低 \(SIFormat.fixed(1.0 - mag, decimals: 2))"
        } else if incidentAt <= 1.0 {
            status = "入射脉冲 →"
        } else if mag == 0 {
            status = "到达负载：被完全吸收"
        } else {
            status = "← 反射脉冲（入射的 \(gammaText) 倍）"
        }

        let tone: LabNoteTone
        let note: String
        if mag == 0 {
            tone = .good
            note = "负载正好等于线的特征阻抗：波走到头被完全吸收，一点也不反射。这就是「匹配」，功率全部送进负载。"
        } else if zl == 0 {
            tone = .bad
            note = "短路：负载两端的电压只能是 0，于是线上生出一个大小相等、方向相反的波往回走。功率全部退回，一点也没送出去。"
        } else if !zl.isFinite {
            tone = .bad
            note = "开路：电流走到头无处可去，电压在末端叠成两倍，再原样弹回去。功率全部退回，一点也没送出去。"
        } else {
            let side = gamma > 0 ? "负载比 \(Int(Self.z0)) Ω 大，反射波和入射波同相" : "负载比 \(Int(Self.z0)) Ω 小，反射波和入射波反相"
            let amount = "幅度是入射的 \(SIFormat.percent(mag))，\(SIFormat.percent(reflected, decimals: reflected < 0.1 ? 1 : 0)) 的功率被退回"
            if vswr <= 1.5 {
                tone = .good
                note = "\(side)，\(amount)。驻波比不超过 1.5，工程上算匹配得不错。"
            } else if vswr <= 3 {
                tone = .warn
                note = "\(side)，\(amount)。驻波比超过 1.5，天线和功放之间通常要加匹配网络了。"
            } else {
                tone = .bad
                note = "\(side)，\(amount)。严重失配：退回的功率还可能烧坏发射机的功放。"
            }
        }

        let zlBinding = Binding<Double>(
            get: { zl },
            set: { newVal in
                zl = Double(String(format: "%.2g", newVal)) ?? newVal
            }
        )

        return LabCard(
            title: "传输线上的反射",
            hint: "改变负载阻抗，看波走到线的尽头后有多少被弹回来、是正还是反。",
            onReset: {
                zl = 150
                signal = .pulse
            },
            isPlaying: playing,
            onTogglePlay: {
                playing.toggle()
                lastTick = nil
            }
        ) {
            LabStage {
                RfCanvas(
                    height: 214,
                    accessibilityLabelText: "50 Ω 传输线接 \(Self.formatLoad(zl)) 负载：线上的电压波形，反射系数 \(gammaText)"
                ) { ctx, width, _ in
                    drawCanvas(ctx: &ctx, width: width, gamma: gamma, incidentAt: incidentAt, status: status)
                }
            }

            LabControls {
                LabSlider(
                    label: "负载阻抗 ZL",
                    value: zlBinding,
                    min: 5,
                    max: 500,
                    format: Self.formatLoad,
                    log: true
                )

                VStack(alignment: .leading, spacing: 6) {
                    Text("极端情况")
                        .font(.caption)
                        .foregroundStyle(LabTheme.mutedForeground)

                    RfFlowLayout(spacing: 6) {
                        RfChipButton(title: "短路", isSelected: zl == 0) { zl = 0 }
                        RfChipButton(title: "匹配 \(Int(Self.z0)) Ω", isSelected: zl == Self.z0) { zl = Self.z0 }
                        RfChipButton(title: "开路", isSelected: !zl.isFinite) { zl = .infinity }
                    }
                }

                LabSegmented("送进去的信号", selection: $signal, options: Self.signalOptions)
            }

            LabReadouts {
                LabReadout(label: "反射系数 Γ", value: gammaText, color: LabTheme.Trace.voltage, sub: "(Z_L − Z_0)/(Z_L + Z_0)")
                LabReadout(
                    label: "驻波比 VSWR",
                    value: vswr.isFinite ? SIFormat.fixed(vswr, decimals: 2) : "∞",
                    sub: "(1 + |Γ|)/(1 − |Γ|)"
                )
                LabReadout(label: "回波损耗", value: RfKit.formatDb(returnLoss), sub: "−20 · log|Γ|")
                LabReadout(
                    label: "送到负载的功率",
                    value: SIFormat.percent(1.0 - reflected, decimals: 1),
                    sub: "反射 \(SIFormat.percent(reflected, decimals: 1))"
                )
            }

            LabNote(tone: tone, text: note)
        }
        .onReceive(ticker) { tickDate in
            guard playing, !reduceMotion else {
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
