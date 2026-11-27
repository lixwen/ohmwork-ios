import Combine
import SwiftUI

/// A coil (L in series with its winding resistance R) switched on and off, with
/// and without a freewheel diode. Shown like a scope triggered on the switch:
/// the 5 ms before it moved on the left, what follows on the right, in slow motion.
/// Mirrors `ohmwork/src/widgets/components/InductorKickLab.tsx`.
struct InductorKickLab: View {
    private static let vs: Double = 12
    private static let vf: Double = 0.7
    private static let vbd: Double = 350
    private static let half: Double = 5e-3
    private static let slow: Double = 1e-3
    private static let finished: Double = 1.0

    private struct PrevPhase {
        var dur: Double
        var i0: Double
    }

    private struct Wave {
        let i: (Double) -> Double
        let v: (Double) -> Double
        let tEnd: Double
    }

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @State private var l: Double = 0.1
    @State private var r: Double = 120
    @State private var diode: Bool = false
    @State private var closed: Bool = false
    @State private var prev: PrevPhase = PrevPhase(dur: 5e-3, i0: 0)
    @State private var el: Double = 1.0
    @State private var playing: Bool = true
    @State private var lastTick: Date? = nil

    private let ticker = Timer.publish(every: 1.0 / 60.0, on: .main, in: .common).autoconnect()

    private func closedWave(i0: Double, r: Double, l: Double) -> Wave {
        let tau = l / r
        let iFinal = Self.vs / r
        return Wave(
            i: { t in iFinal + (i0 - iFinal) * exp(-t / tau) },
            v: { _ in 0 },
            tEnd: .infinity
        )
    }

    private func openWave(i0: Double, r: Double, l: Double, diode: Bool) -> Wave {
        let tau = l / r
        let vClamp = diode ? Self.vf : (Self.vbd - Self.vs)
        let tEnd = i0 > 1e-9 ? tau * log(1.0 + (i0 * r) / vClamp) : 0.0
        return Wave(
            i: { t in t < tEnd ? max(0.0, (i0 + vClamp / r) * exp(-t / tau) - vClamp / r) : 0.0 },
            v: { t in t < tEnd ? Self.vs + vClamp : Self.vs },
            tEnd: tEnd
        )
    }

    private func sampleTimes(_ w: Wave, ta: Double, tb: Double, n: Int = 60) -> [Double] {
        guard tb > ta else { return [ta] }
        var ts = (0...n).map { ta + ((tb - ta) * Double($0)) / Double(n) }
        if w.tEnd > ta && w.tEnd < tb {
            for k in 1..<8 {
                let tk = (w.tEnd * Double(k)) / 8.0
                if tk > ta { ts.append(tk) }
            }
            ts.append(w.tEnd * (1.0 - 1e-9))
            ts.append(w.tEnd)
        }
        return ts.sorted()
    }

    private func restart() {
        el = 0
        lastTick = nil
    }

    private func flip(t: Double, i0: Double) {
        prev = PrevPhase(dur: t, i0: i0)
        closed.toggle()
        el = 0
        lastTick = nil
    }

    var body: some View {
        let tau = l / r
        let prevWave = closed ? openWave(i0: prev.i0, r: r, l: l, diode: diode) : closedWave(i0: prev.i0, r: r, l: l)
        let i0 = prevWave.i(prev.dur)
        let wave = closed ? closedWave(i0: i0, r: r, l: l) : openWave(i0: i0, r: r, l: l, diode: diode)
        let limit = max(Self.half, closed ? 8 * tau : wave.tEnd * 1.02)

        let t = min(el, limit)
        let iNow = wave.i(t) < 1e-6 ? 0.0 : wave.i(t)
        let vNow = wave.v(t)
        let kicked = !closed && i0 > 1e-3
        let arcing = kicked && !diode && t < 0.3e-3
        let iBattery = (closed || !diode) ? iNow : 0.0
        let iDiode = (!closed && diode) ? iNow : 0.0

        let tShown = min(t, Self.half)
        var pts: [(x: Double, i: Double, v: Double)] = []
        if prev.dur < Self.half {
            let beforeI = prev.i0
            let beforeV = closed ? 0.0 : Self.vs
            pts.append((-Self.half * 1e3, beforeI, beforeV))
            pts.append((-prev.dur * 1e3, beforeI, beforeV))
        }
        for tp in sampleTimes(prevWave, ta: max(0.0, prev.dur - Self.half), tb: prev.dur) {
            pts.append(((tp - prev.dur) * 1e3, prevWave.i(tp), prevWave.v(tp)))
        }
        for tc in sampleTimes(wave, ta: 0.0, tb: tShown) {
            pts.append((tc * 1e3, wave.i(tc), wave.v(tc)))
        }

        let xAxis = PlotAxis(min: -Self.half * 1e3, max: Self.half * 1e3, label: "时间 (ms)")
        let eventLine = PlotRefLine(x: 0, label: closed ? "合上开关" : "断开开关")

        let schematicView = SchematicCanvas(width: 300, height: 205) {
            SchematicElement.wire(points: [CGPoint(x: 40, y: 80), CGPoint(x: 40, y: 30), CGPoint(x: 170, y: 30)], current: iBattery, scale: 0.2)
            SchematicElement.wire(points: [CGPoint(x: 170, y: 30), CGPoint(x: 230, y: 30)], current: iNow, scale: 0.2)
            SchematicElement.wire(points: [CGPoint(x: 230, y: 150), CGPoint(x: 230, y: 170), CGPoint(x: 170, y: 170)], current: iBattery, scale: 0.2)
            SchematicElement.wire(points: [CGPoint(x: 110, y: 170), CGPoint(x: 40, y: 170), CGPoint(x: 40, y: 140)], current: iBattery, scale: 0.2)

            // Freewheel diode branch (dimmed when disabled)
            let diodeWireColor: Color? = diode ? nil : LabTheme.foreground.opacity(0.3)
            SchematicElement.wire(points: [CGPoint(x: 230, y: 150), CGPoint(x: 170, y: 150), CGPoint(x: 170, y: 120)], current: iDiode, scale: 0.2, color: diodeWireColor)
            SchematicElement.wire(points: [CGPoint(x: 170, y: 60), CGPoint(x: 170, y: 30)], current: iDiode, scale: 0.2, color: diodeWireColor)
            SchematicElement.diode(x: 170, y: 90, rot: .r270, label: "续流", value: "二极管", labelSide: .left, dim: !diode)

            if diode {
                SchematicElement.junction(x: 170, y: 30)
                SchematicElement.junction(x: 230, y: 150)
            }

            SchematicElement.box(
                x: 214, y: 36, w: 82, h: 108,
                cornerRadius: 4,
                fill: nil,
                stroke: LabTheme.mutedForeground,
                lineWidth: 1.25,
                dashed: true
            )
            SchematicElement.label(x: 268, y: 26, text: "线圈", muted: true)

            SchematicElement.battery(x: 40, y: 110, rot: .r90, label: "\(Int(Self.vs)) V")
            SchematicElement.inductor(x: 230, y: 60, rot: .r90, label: "L", value: SIFormat.formatSI(l, unit: "H"))
            SchematicElement.resistor(x: 230, y: 120, rot: .r90, label: "R", value: SIFormat.formatSI(r, unit: "Ω"))
            SchematicElement.switchPart(x: 140, y: 170, closed: closed) {
                flip(t: t, i0: i0)
            }

            if arcing {
                SchematicElement.customPath(
                    path: {
                        var p = Path()
                        p.move(to: CGPoint(x: 153, y: 152)); p.addLine(to: CGPoint(x: 153, y: 156))
                        p.move(to: CGPoint(x: 153, y: 164)); p.addLine(to: CGPoint(x: 153, y: 167))
                        p.move(to: CGPoint(x: 145, y: 160)); p.addLine(to: CGPoint(x: 149, y: 160))
                        p.move(to: CGPoint(x: 157, y: 160)); p.addLine(to: CGPoint(x: 161, y: 160))
                        p.move(to: CGPoint(x: 147.5, y: 154.5)); p.addLine(to: CGPoint(x: 150, y: 157))
                        p.move(to: CGPoint(x: 158.5, y: 154.5)); p.addLine(to: CGPoint(x: 156, y: 157))
                        p.move(to: CGPoint(x: 158.5, y: 165.5)); p.addLine(to: CGPoint(x: 156, y: 163))
                        return p
                    }(),
                    stroke: LabTheme.Trace.power,
                    lineWidth: 1.75
                )
                SchematicElement.label(x: 141, y: 152, text: "电弧", anchor: .end, color: LabTheme.Trace.power)
            }

            SchematicElement.label(x: 140, y: 194, text: "开关两端 \(SIFormat.formatSI(vNow, unit: "V"))", color: LabTheme.Trace.voltage)
        }
        .accessibilityLabel("12 V 电源、开关和一个线圈（电感 L 串联线圈电阻 R）\(diode ? "，线圈两端反向并联一只续流二极管" : "")")

        let plotsView = VStack(spacing: 12) {
            LabPlotView(
                x: xAxis,
                y: PlotAxis(min: 0, max: 250, label: "线圈电流 (mA)"),
                series: [
                    PlotSeries(points: pts.map { ($0.x, $0.i * 1e3) }, label: "线圈电流", color: LabTheme.Trace.current)
                ],
                markers: (closed ? [] : [PlotMarker(x: 0, y: i0 * 1e3, label: SIFormat.formatSI(i0, unit: "A"))])
                    + [PlotMarker(x: tShown * 1e3, y: iNow * 1e3, color: LabTheme.Trace.current)],
                lines: [eventLine],
                height: 160
            )
            LabPlotView(
                x: xAxis,
                y: PlotAxis(min: 0, max: 400, label: "开关两端电压 (V)"),
                series: [
                    PlotSeries(points: pts.map { ($0.x, $0.v) }, label: "开关两端电压", color: LabTheme.Trace.voltage)
                ],
                markers: (kicked ? [PlotMarker(x: 0, y: wave.v(0), label: SIFormat.formatSI(wave.v(0), unit: "V"))] : [])
                    + [PlotMarker(x: tShown * 1e3, y: vNow, color: LabTheme.Trace.voltage)],
                lines: [eventLine, PlotRefLine(y: Self.vs, label: "电源 \(Int(Self.vs)) V")],
                height: 160
            )
        }

        let note: (tone: LabNoteTone, text: String) = {
            if closed {
                return (
                    .neutral,
                    "开关合上：电流不会一步到位，按 τ = L/R = \(SIFormat.formatSI(tau, unit: "s")) 往上爬，大约 5τ 后稳定在 V/R = \(SIFormat.formatSI(Self.vs / r, unit: "A"))。电感越大、线圈电阻越小，爬得越慢。"
                )
            } else if !kicked {
                return (.neutral, "断开的时候线圈里还没有电流，所以什么也没发生。先合上开关，等电流升上去再断开。")
            } else if diode {
                return (
                    .good,
                    "有续流二极管：\(SIFormat.formatSI(i0, unit: "A")) 的电流改道走二极管，在线圈里绕圈，用 \(SIFormat.formatSI(wave.tEnd, unit: "s")) 慢慢耗尽。开关两端只比电源高一个二极管压降：\(Int(Self.vs)) V + \(SIFormat.fixed(Self.vf, decimals: 1)) V = \(SIFormat.formatSI(Self.vs + Self.vf, unit: "V"))。"
                )
            } else {
                return (
                    .bad,
                    "没有续流二极管：\(SIFormat.formatSI(i0, unit: "A")) 的电流无路可走，约 \(SIFormat.formatSI(wave.tEnd, unit: "s", digits: 2)) 就被掐断。线圈为了不让电流突变，把开关两端推到约 \(Int(Self.vbd)) V（这里按触点间隙在这个电压被击穿、拉出电弧来算），是电源电压的 \(Int((Self.vbd / Self.vs).rounded())) 倍。换成三极管当开关，它会被击穿。"
                )
            }
        }()

        return LabCard(
            title: "线圈的断电尖峰",
            hint: "慢放 1000 倍：屏幕上的 1 秒是电路里的 1 毫秒。合上开关，等电流升上去再断开；然后加上续流二极管重做一遍。",
            onReset: {
                l = 0.1
                r = 120
                diode = false
                closed = false
                prev = PrevPhase(dur: Self.half, i0: 0)
                el = Self.finished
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
                        plotsView
                    }
                } else {
                    VStack(spacing: 14) {
                        schematicView
                        plotsView
                    }
                }
            }

            LabControls {
                LabSlider(
                    label: "电感 L",
                    value: Binding(
                        get: { l },
                        set: { newL in
                            l = newL
                            restart()
                        }
                    ),
                    min: 0.02,
                    max: 0.5,
                    unit: "H",
                    log: true
                )
                LabSlider(
                    label: "线圈电阻 R",
                    value: Binding(
                        get: { r },
                        set: { newR in
                            r = newR
                            restart()
                        }
                    ),
                    min: 60,
                    max: 480,
                    unit: "Ω",
                    log: true
                )
                LabToggle(
                    label: "合上开关",
                    isOn: Binding(
                        get: { closed },
                        set: { on in
                            if on != closed { flip(t: t, i0: i0) }
                        }
                    )
                )
                VStack(alignment: .leading, spacing: 2) {
                    LabToggle(
                        label: "加续流二极管",
                        isOn: Binding(
                            get: { diode },
                            set: { on in
                                diode = on
                                restart()
                            }
                        )
                    )
                    Text("反向并联在线圈两端")
                        .font(.caption)
                        .foregroundStyle(LabTheme.mutedForeground)
                }
            }

            LabReadouts {
                LabReadout(label: "时间常数 τ = L/R", value: SIFormat.formatSI(tau, unit: "s"))
                LabReadout(label: "稳态电流 V/R", value: SIFormat.formatSI(Self.vs / r, unit: "A"))
                LabReadout(label: "线圈电流", value: SIFormat.formatSI(iNow, unit: "A"), color: LabTheme.Trace.current)
                LabReadout(label: "开关两端电压", value: SIFormat.formatSI(vNow, unit: "V"), color: LabTheme.Trace.voltage)
                LabReadout(label: "线圈储能 ½LI²", value: SIFormat.formatSI(0.5 * l * iNow * iNow, unit: "J"))
            }

            LabNote(tone: note.tone, text: note.text)
        }
        .onReceive(ticker) { now in
            guard playing && el < limit else {
                lastTick = nil
                return
            }
            guard let prevDate = lastTick else {
                lastTick = now
                return
            }
            let dt = min(0.05, max(0, now.timeIntervalSince(prevDate)))
            lastTick = now
            el = min(limit, el + dt * Self.slow)
        }
    }
}
