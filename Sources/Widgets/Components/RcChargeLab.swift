import Combine
import SwiftUI

/// A capacitor charged and discharged through a resistor, in real time.
/// Model: Vc(t) = target + (V0 − target)·e^(−t/RC), I = (target − Vc) / R.
/// Mirrors `ohmwork/src/widgets/components/RcChargeLab.tsx`.
struct RcChargeLab: View {
    private static let vs: Double = 5.0
    private static let windowSec: Double = 5.0
    private static let settledTau: Double = 8.0

    enum Mode: String, Hashable {
        case charge, discharge
    }

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @State private var r: Double = 10_000
    @State private var c: Double = 100e-6
    @State private var mode: Mode = .charge
    @State private var v0: Double = 0
    @State private var elapsed: Double = 0
    @State private var playing: Bool = true
    @State private var lastTick: Date? = nil

    private let ticker = Timer.publish(every: 1.0 / 60.0, on: .main, in: .common).autoconnect()

    private var tau: Double { r * c }
    private var charging: Bool { mode == .charge }
    private var target: Double { charging ? Self.vs : 0.0 }
    private var limit: Double { max(Self.windowSec, Self.settledTau * tau) }

    private func curve(_ t: Double) -> Double {
        target + (v0 - target) * exp(-t / tau)
    }

    private func restart() {
        elapsed = 0
        lastTick = nil
    }

    private func throwSwitch(_ next: Mode, currentVc: Double) {
        guard next != mode else { return }
        v0 = currentVc
        mode = next
        elapsed = 0
        lastTick = nil
    }

    var body: some View {
        let settled = elapsed >= Self.settledTau * tau
        let vc = settled ? target : curve(elapsed)
        let iStart = Self.vs / r
        let iRaw = (target - vc) / r
        let i = abs(iRaw) < iStart * 1e-3 ? 0.0 : iRaw
        let dotScale = iStart / CircuitMath.clamp(sqrt(10_000.0 / r), min: 0.4, max: 1.6)

        let shown = min(elapsed, Self.windowSec)
        let traced: [(Double, Double)] = shown > 0
            ? (0...120).map { k in
                let x = (shown * Double(k)) / 120.0
                return (x, curve(x))
            }
            : [(0, v0)]

        let done = elapsed >= 5.0 * tau
        let slow = tau > 1.0001
        let pace: String = {
            if slow {
                return " τ = \(SIFormat.formatSI(tau, unit: "s"))，要等 5τ ≈ \(SIFormat.formatSI(5 * tau, unit: "s", digits: 2)) 才算\(charging ? "充满" : "放完")，这张图只画前 \(Int(Self.windowSec)) 秒。"
            } else if tau < 0.05 {
                return " τ 只有 \(SIFormat.formatSI(tau, unit: "s"))，对肉眼来说就是一瞬间。"
            } else {
                return ""
            }
        }()

        let noteText: String = {
            if charging {
                return done
                    ? "过了 5τ，电容电压和电源相差不到 1%，可以当它充满了：电流几乎为 0，电容对直流相当于断开。"
                    : "正在充电。电容电压越接近电源，电阻两端的压差越小，电流也越小，所以曲线越走越平。\(pace)"
            } else {
                return done
                    ? "放完了：电容电压回到 0，电流也停了。"
                    : "正在放电。电容电压从拨开关那一刻的值往下掉，不会跳变；电压越低，放电电流越小。\(pace)"
            }
        }()

        let schematicView = ZStack {
            SchematicCanvas(width: 300, height: 190) {
                let frac = CircuitMath.clamp(vc / Self.vs, min: 0, max: 1)

                SchematicElement.wire(
                    points: [CGPoint(x: 40, y: 80), CGPoint(x: 40, y: 37), CGPoint(x: 107.5, y: 37)],
                    current: charging ? i : 0,
                    scale: dotScale
                )
                SchematicElement.wire(
                    points: [CGPoint(x: 107.5, y: 63), CGPoint(x: 90, y: 63), CGPoint(x: 90, y: 170)],
                    current: charging ? 0 : -i,
                    scale: dotScale
                )
                SchematicElement.wire(
                    points: [CGPoint(x: 152.5, y: 50), CGPoint(x: 170, y: 50)],
                    current: i,
                    scale: dotScale
                )
                SchematicElement.wire(
                    points: [CGPoint(x: 230, y: 50), CGPoint(x: 260, y: 50), CGPoint(x: 260, y: 80)],
                    current: i,
                    scale: dotScale
                )
                SchematicElement.wire(
                    points: [CGPoint(x: 260, y: 140), CGPoint(x: 260, y: 170), CGPoint(x: 90, y: 170)],
                    current: i,
                    scale: dotScale
                )
                SchematicElement.wire(
                    points: [CGPoint(x: 90, y: 170), CGPoint(x: 40, y: 170), CGPoint(x: 40, y: 140)],
                    current: charging ? i : 0,
                    scale: dotScale
                )
                SchematicElement.junction(x: 90, y: 170)

                SchematicElement.battery(x: 40, y: 110, rot: .r90, label: "\(Int(Self.vs)) V")
                SchematicElement.resistor(x: 200, y: 50, label: "R", value: SIFormat.formatSI(r, unit: "Ω"))
                SchematicElement.capacitor(x: 260, y: 110, rot: .r90, label: "C", value: SIFormat.formatSI(c, unit: "F"), labelSide: .left)
                SchematicElement.label(
                    x: 240, y: 141,
                    text: "Vc = \(SIFormat.fixed(vc, decimals: 2)) V",
                    anchor: .end,
                    color: LabTheme.Trace.voltage
                )

                // Capacitor charge level bar
                SchematicElement.box(
                    x: 279, y: 80 + 60 * (1 - frac), w: 8, h: 60 * frac,
                    cornerRadius: 0,
                    fill: LabTheme.Trace.voltage,
                    stroke: nil
                )
                SchematicElement.box(
                    x: 278, y: 80, w: 10, h: 60,
                    cornerRadius: 0,
                    fill: nil,
                    stroke: LabTheme.foreground,
                    lineWidth: 1.25
                )

                // Changeover switch blade + contacts
                SchematicElement.wire(
                    points: charging
                        ? [CGPoint(x: 112.4, y: 37.8), CGPoint(x: 147.6, y: 49.2)]
                        : [CGPoint(x: 112.4, y: 62.2), CGPoint(x: 147.6, y: 50.8)],
                    current: i,
                    scale: dotScale
                )
                SchematicElement.circleShape(x: 110, y: 37, r: 2.5, fill: nil, stroke: LabTheme.foreground, lineWidth: 1.75)
                SchematicElement.circleShape(x: 110, y: 63, r: 2.5, fill: nil, stroke: LabTheme.foreground, lineWidth: 1.75)
                SchematicElement.circleShape(x: 150, y: 50, r: 2.5, fill: nil, stroke: LabTheme.foreground, lineWidth: 1.75)
                SchematicElement.label(x: 110, y: 27, text: "充电", muted: !charging)
                SchematicElement.label(x: 118, y: 80, text: "放电", muted: charging)
            }
            .overlay {
                GeometryReader { geo in
                    let scale = min(geo.size.width / 300.0, geo.size.height / 190.0)
                    let dx = (geo.size.width - 300.0 * scale) / 2.0
                    let dy = (geo.size.height - 190.0 * scale) / 2.0
                    Color.clear
                        .contentShape(Rectangle())
                        .frame(width: 64.0 * scale, height: 44.0 * scale)
                        .position(x: dx + 130.0 * scale, y: dy + 50.0 * scale)
                        .onTapGesture {
                            throwSwitch(charging ? .discharge : .charge, currentVc: vc)
                        }
                        .accessibilityLabel(charging ? "把开关拨到放电" : "把开关拨到充电")
                }
            }
        }

        let plotView = LabPlotView(
            x: PlotAxis(min: 0, max: Self.windowSec, label: "时间 (s)"),
            y: PlotAxis(min: 0, max: 6, label: "电容电压 (V)"),
            series: [
                PlotSeries(fn: { _ in Self.vs }, label: "电源 \(Int(Self.vs)) V", color: LabTheme.Trace.ref, dashed: true, width: 1.5),
                PlotSeries(fn: curve, label: "公式算出的整条曲线", color: LabTheme.Trace.voltage, dashed: true, width: 1.5),
                PlotSeries(points: traced, label: "已经走过的部分", color: LabTheme.Trace.voltage, width: 2.5),
            ],
            markers: [
                PlotMarker(x: tau, y: curve(tau), label: "1τ：走完 63%"),
                PlotMarker(x: shown, y: curve(shown), color: LabTheme.Trace.voltage),
            ],
            lines: [PlotRefLine(x: tau, label: "τ = \(SIFormat.formatSI(tau, unit: "s"))")]
                + (tau >= 0.4 ? [PlotRefLine(x: 5 * tau, label: "5τ")] : []),
            height: 230
        )

        LabCard(
            title: "RC 充放电实验台",
            hint: "动画按真实时间播放。把开关拨到「放电」再拨回来，或者调 R 和 C，看曲线变快还是变慢。",
            onReset: {
                r = 10_000
                c = 100e-6
                mode = .charge
                v0 = 0
                elapsed = 0
                lastTick = nil
            },
            isPlaying: playing,
            onTogglePlay: {
                playing.toggle()
                lastTick = nil
            }
        ) {
            LabStage {
                if horizontalSizeClass == .regular {
                    HStack(alignment: .center, spacing: 18) {
                        schematicView
                            .frame(maxWidth: 340)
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
                    label: "电阻 R",
                    value: Binding(
                        get: { r },
                        set: { newR in
                            r = newR
                            restart()
                        }
                    ),
                    min: 1000,
                    max: 100_000,
                    unit: "Ω",
                    log: true,
                    snap: .e12
                )
                LabSlider(
                    label: "电容 C",
                    value: Binding(
                        get: { c },
                        set: { newC in
                            c = newC
                            restart()
                        }
                    ),
                    min: 10e-6,
                    max: 470e-6,
                    unit: "F",
                    log: true,
                    snap: .e12
                )
                LabSegmented(
                    "开关拨到",
                    selection: Binding(
                        get: { mode },
                        set: { throwSwitch($0, currentVc: vc) }
                    ),
                    options: [(.charge, "充电"), (.discharge, "放电")]
                )
            }

            LabReadouts {
                LabReadout(label: "时间常数 τ = RC", value: SIFormat.formatSI(tau, unit: "s"))
                LabReadout(
                    label: "已过时间",
                    value: "\(SIFormat.fixed(elapsed, decimals: 1)) s",
                    sub: "\(SIFormat.fixed(elapsed / tau, decimals: 1)) 个 τ"
                )
                LabReadout(
                    label: "电容电压",
                    value: "\(SIFormat.fixed(vc, decimals: 2)) V",
                    color: LabTheme.Trace.voltage,
                    sub: "电源的 \(SIFormat.percent(vc / Self.vs))"
                )
                LabReadout(
                    label: charging ? "充电电流" : "放电电流",
                    value: SIFormat.formatSI(abs(i), unit: "A"),
                    color: LabTheme.Trace.current
                )
            }

            LabNote(tone: done ? .good : (slow ? .warn : .neutral), text: noteText)
        }
        .onReceive(ticker) { now in
            guard playing && elapsed < limit else {
                lastTick = nil
                return
            }
            guard let prev = lastTick else {
                lastTick = now
                return
            }
            let dt = min(0.05, max(0, now.timeIntervalSince(prev)))
            lastTick = now
            elapsed = min(limit, elapsed + dt)
        }
    }
}
