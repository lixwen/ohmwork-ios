import Combine
import SwiftUI

/// Transformer secondary → rectifier → reservoir capacitor → load, with the waveform it produces.
/// Mirrors `ohmwork/src/widgets/power/RectifierLab.tsx`.
struct RectifierLab: View {
    enum Mode: String, Hashable {
        case half
        case bridge
    }

    private static let mainsHz: Double = 50
    /// Transformer secondary: 9 V RMS.
    private static let vPeak: Double = 9.0 * sqrt(2.0)
    /// Forward drop of one silicon rectifier diode.
    private static let vDiode: Double = 0.7
    /// Two mains cycles on screen (seconds).
    private static let window: Double = 0.04
    private static let steps: Int = 800
    private static let dt: Double = window / Double(steps)
    /// Real electrolytic values in μF; index 0 means "no capacitor".
    private static let capsUf: [Double] = [0, 4.7, 10, 22, 47, 100, 220, 470, 1000, 2200, 4700]
    /// What a 5 V regulator of the 7805 kind needs at its input.
    private static let regulatorMin: Double = 7
    /// Simulated seconds per real second: one sweep of the window takes 10 s.
    private static let slowMotion: Double = 0.004
    /// Current that makes the dots on the wires look fast.
    private static let iScale: Double = 0.5

    private struct Sim {
        /// [time in ms, volts]
        let input: [(Double, Double)]
        let output: [(Double, Double)]
        /// Current through the rectifier at each sample (0 while the diodes are off).
        let diode: [Double]
        let avg: Double
        let min: Double
        let max: Double
        /// Fraction of a cycle during which the diodes conduct.
        let conduction: Double
    }

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @State private var mode: Mode = .bridge
    @State private var capIndex: Double = 7
    @State private var r: Double = 100
    @State private var playing: Bool = true
    @State private var time: Double = 0
    @State private var lastTick: Date? = nil

    private let ticker = Timer.publish(every: 1.0 / 60.0, on: .main, in: .common).autoconnect()

    /// Ideal transformer, diodes with a fixed drop, capacitor C across load R.
    /// While |vin| − drop is above the capacitor voltage the diodes conduct and
    /// the capacitor follows it; otherwise the capacitor discharges into the load
    /// (exact exponential per step). One mains cycle runs before the window so the
    /// picture starts in steady state.
    private static func simulate(mode: Mode, c: Double, r: Double) -> Sim {
        let drop = mode == .bridge ? 2.0 * vDiode : vDiode
        var input: [(Double, Double)] = []
        var output: [(Double, Double)] = []
        var diode: [Double] = []
        input.reserveCapacity(steps + 1)
        output.reserveCapacity(steps + 1)
        diode.reserveCapacity(steps + 1)

        var vc = 0.0
        for k in (-steps / 2)...steps {
            let t = Double(k) * dt
            let vin = vPeak * sin(CircuitMath.tau * mainsHz * t)
            let rectified = max(0.0, (mode == .bridge ? abs(vin) : vin) - drop)
            var id = 0.0
            if c <= 0 {
                vc = rectified
                id = rectified / r
            } else {
                let decayed = vc * exp(-dt / (r * c))
                if rectified > 0 && rectified >= decayed {
                    // load current plus what it takes to charge the capacitor this fast
                    id = max(0.0, rectified / r + (c * (rectified - vc)) / dt)
                    vc = rectified
                } else {
                    vc = decayed
                }
            }
            if k >= 0 {
                input.append((t * 1000.0, vin))
                output.append((t * 1000.0, vc))
                diode.append(id)
            }
        }

        // statistics over the last full mains cycle
        var vMin = Double.infinity
        var vMax = -Double.infinity
        var sum = 0.0
        var on = 0
        let from = steps / 2
        for k in from..<steps {
            let v = output[k].1
            vMin = Swift.min(vMin, v)
            vMax = Swift.max(vMax, v)
            sum += v
            if diode[k] > 0 { on += 1 }
        }
        return Sim(
            input: input,
            output: output,
            diode: diode,
            avg: sum / Double(from),
            min: vMin,
            max: vMax,
            conduction: Double(on) / Double(from)
        )
    }

    var body: some View {
        let idx = min(Self.capsUf.count - 1, max(0, Int(capIndex.rounded())))
        let capUf = Self.capsUf[idx]
        let c = capUf * 1e-6
        let hasCap = c > 0
        let sim = Self.simulate(mode: mode, c: c, r: r)

        // the instant under the cursor
        let phaseSec = (time * Self.slowMotion).truncatingRemainder(dividingBy: Self.window)
        let k = min(Self.steps, max(0, Int(floor(phaseSec / Self.dt))))
        let tMs = sim.input[k].0
        let vIn = sim.input[k].1
        let vOut = sim.output[k].1
        let iDiode = sim.diode[k]
        let iLoad = vOut / r
        let iCap = hasCap ? iDiode - iLoad : 0.0
        let positive = vIn >= 0
        let iPos = positive ? iDiode : 0.0
        let iNeg = positive ? 0.0 : iDiode

        let ripple = sim.max - sim.min
        let iAvg = sim.avg / r
        let rippleHz = mode == .bridge ? 2.0 * Self.mainsHz : Self.mainsHz
        let estimate = hasCap ? iAvg / (rippleHz * c) : 0.0

        let tone: LabNoteTone
        let note: String
        if !hasCap {
            tone = .warn
            note = "没接滤波电容：输出是一串「馒头波」，每个周期都掉到 0 V，平均只有 \(SIFormat.formatSI(sim.avg, unit: "V"))。\(mode == .half ? "半波整流还把整个负半周浪费掉了。" : "这样的电没法直接给芯片用。")"
        } else if sim.min < Self.regulatorMin {
            tone = .bad
            note = "纹波 \(SIFormat.formatSI(ripple, unit: "V"))，谷底只剩 \(SIFormat.formatSI(sim.min, unit: "V"))。后面如果接 5 V 稳压器（输入至少要 \(Int(Self.regulatorMin)) V），谷底那一段它就稳不住了。换大电容，或者减小负载电流。"
        } else {
            tone = .good
            note = "纹波 \(SIFormat.formatSI(ripple, unit: "V"))，谷底 \(SIFormat.formatSI(sim.min, unit: "V"))，比 5 V 稳压器需要的 \(Int(Self.regulatorMin)) V 高，够用。二极管只在 \(SIFormat.percent(sim.conduction)) 的时间里导通，给电容补电；其余时间负载全靠电容供电。"
        }

        let capDimColor: Color? = hasCap ? nil : LabTheme.foreground.opacity(0.3)

        let schematic = SchematicCanvas(width: 340, height: 200) {
            SchematicElement.label(x: 260, y: 30, text: SIFormat.formatSI(vOut, unit: "V"), color: LabTheme.Trace.voltage)
            if mode == .bridge {
                SchematicElement.wire(points: [CGPoint(x: 60, y: 110), CGPoint(x: 40, y: 110)], current: iPos - iNeg, scale: Self.iScale)
                SchematicElement.wire(points: [CGPoint(x: 40, y: 110), CGPoint(x: 40, y: 100)], current: iPos, scale: Self.iScale)
                SchematicElement.wire(points: [CGPoint(x: 40, y: 120), CGPoint(x: 40, y: 110)], current: iNeg, scale: Self.iScale)
                SchematicElement.wire(points: [CGPoint(x: 140, y: 110), CGPoint(x: 120, y: 110)], current: iPos - iNeg, scale: Self.iScale)
                SchematicElement.wire(points: [CGPoint(x: 140, y: 120), CGPoint(x: 140, y: 110)], current: iPos, scale: Self.iScale)
                SchematicElement.wire(points: [CGPoint(x: 140, y: 110), CGPoint(x: 140, y: 100)], current: iNeg, scale: Self.iScale)
                SchematicElement.wire(points: [CGPoint(x: 40, y: 40), CGPoint(x: 140, y: 40)], current: iPos, scale: Self.iScale)
                SchematicElement.wire(points: [CGPoint(x: 140, y: 40), CGPoint(x: 220, y: 40)], current: iDiode, scale: Self.iScale)
                SchematicElement.wire(points: [CGPoint(x: 220, y: 180), CGPoint(x: 140, y: 180)], current: iDiode, scale: Self.iScale)
                SchematicElement.wire(points: [CGPoint(x: 140, y: 180), CGPoint(x: 40, y: 180)], current: iNeg, scale: Self.iScale)

                SchematicElement.diode(x: 40, y: 70, rot: .r270, label: "D1", labelSide: .left, dim: iPos <= 0)
                SchematicElement.diode(x: 140, y: 70, rot: .r270, label: "D2", dim: iNeg <= 0)
                SchematicElement.diode(x: 40, y: 150, rot: .r270, label: "D3", labelSide: .left, dim: iNeg <= 0)
                SchematicElement.diode(x: 140, y: 150, rot: .r270, label: "D4", dim: iPos <= 0)

                SchematicElement.source(x: 90, y: 110, kind: .ac, label: "变压器次级", value: "9 V 交流")
                SchematicElement.label(x: 68, y: 127, text: positive ? "+" : "−", muted: true)
                SchematicElement.label(x: 112, y: 127, text: positive ? "−" : "+", muted: true)
                SchematicElement.junction(x: 40, y: 110)
                SchematicElement.junction(x: 140, y: 110)
                SchematicElement.junction(x: 140, y: 40)
                SchematicElement.junction(x: 140, y: 180)
            } else {
                SchematicElement.wire(points: [CGPoint(x: 40, y: 80), CGPoint(x: 40, y: 40), CGPoint(x: 60, y: 40)], current: iDiode, scale: Self.iScale)
                SchematicElement.wire(points: [CGPoint(x: 120, y: 40), CGPoint(x: 220, y: 40)], current: iDiode, scale: Self.iScale)
                SchematicElement.wire(points: [CGPoint(x: 220, y: 180), CGPoint(x: 40, y: 180), CGPoint(x: 40, y: 140)], current: iDiode, scale: Self.iScale)
                SchematicElement.diode(x: 90, y: 40, label: "D1", dim: iDiode <= 0)
                SchematicElement.source(x: 40, y: 110, rot: .r90, kind: .ac, label: "变压器次级", value: "9 V 交流")
                SchematicElement.label(x: 26, y: 89, text: positive ? "+" : "−", muted: true)
                SchematicElement.label(x: 26, y: 141, text: positive ? "−" : "+", muted: true)
            }

            SchematicElement.wire(points: [CGPoint(x: 220, y: 40), CGPoint(x: 300, y: 40), CGPoint(x: 300, y: 80)], current: iLoad, scale: Self.iScale)
            SchematicElement.wire(points: [CGPoint(x: 300, y: 140), CGPoint(x: 300, y: 180), CGPoint(x: 220, y: 180)], current: iLoad, scale: Self.iScale)

            SchematicElement.wire(points: [CGPoint(x: 220, y: 40), CGPoint(x: 220, y: 80)], current: iCap, scale: Self.iScale, color: capDimColor)
            SchematicElement.wire(points: [CGPoint(x: 220, y: 140), CGPoint(x: 220, y: 180)], current: iCap, scale: Self.iScale, color: capDimColor)
            SchematicElement.capacitor(
                x: 220, y: 110, rot: .r90,
                polarized: true,
                label: "电容",
                value: hasCap ? SIFormat.formatSI(c, unit: "F") : "不接",
                labelSide: .left,
                dim: !hasCap
            )
            SchematicElement.junction(x: 220, y: 40, color: capDimColor)
            SchematicElement.junction(x: 220, y: 180, color: capDimColor)

            SchematicElement.resistor(x: 300, y: 110, rot: .r90, label: "负载", value: SIFormat.formatSI(r, unit: "Ω"), labelSide: .left)
        }
        .accessibilityLabel(mode == .bridge ? "变压器次级经四只二极管组成的整流桥，接滤波电容和负载" : "变压器次级经一只二极管半波整流，接滤波电容和负载")

        let plot = LabPlotView(
            x: PlotAxis(min: 0, max: 40, label: "时间 (ms)"),
            y: PlotAxis(min: -14, max: 14, label: "电压 (V)"),
            series: [
                PlotSeries(points: sim.input, label: "变压器次级", color: LabTheme.Trace.ref, dashed: true, width: 1.5),
                PlotSeries(points: sim.output, label: hasCap ? "整流滤波后的输出" : "整流后的输出", color: LabTheme.Trace.voltage),
            ],
            markers: [
                PlotMarker(x: tMs, y: vOut, color: LabTheme.Trace.voltage)
            ],
            lines: [
                PlotRefLine(x: tMs)
            ],
            height: 230
        )

        return LabCard(
            title: "整流滤波实验台",
            hint: "切换整流方式，调滤波电容和负载，看输出波形。电路图里亮着的二极管是此刻正在导通的。",
            onReset: {
                mode = .bridge
                capIndex = 7
                r = 100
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
                        schematic
                            .frame(maxWidth: 340)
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
                LabSegmented(
                    "整流方式",
                    selection: $mode,
                    options: [
                        (.half, "半波"),
                        (.bridge, "桥式全波"),
                    ]
                )
                LabSlider(
                    label: "滤波电容",
                    value: $capIndex,
                    min: 0,
                    max: Double(Self.capsUf.count - 1),
                    step: 1,
                    format: { i in
                        let uf = Self.capsUf[min(Self.capsUf.count - 1, max(0, Int(i.rounded())))]
                        return uf > 0 ? SIFormat.formatSI(uf * 1e-6, unit: "F") : "不接"
                    }
                )
                LabSlider(
                    label: "负载电阻",
                    value: $r,
                    min: 10,
                    max: 1000,
                    unit: "Ω",
                    log: true,
                    snap: .e12
                )
            }

            LabReadouts {
                LabReadout(label: "平均直流电压", value: SIFormat.formatSI(sim.avg, unit: "V"), color: LabTheme.Trace.voltage)
                LabReadout(
                    label: "纹波峰峰值",
                    value: SIFormat.formatSI(ripple, unit: "V"),
                    sub: !hasCap
                        ? "没有电容，全幅波动"
                        : (estimate < sim.max
                            ? "估算 I/(fC) ≈ \(SIFormat.formatSI(estimate, unit: "V"))"
                            : "电容太小，估算公式不适用")
                )
                LabReadout(label: "谷底电压", value: SIFormat.formatSI(sim.min, unit: "V"))
                LabReadout(label: "平均负载电流", value: SIFormat.formatSI(iAvg, unit: "A"), color: LabTheme.Trace.current)
            }

            LabNote(tone: tone, text: note)
        }
        .onReceive(ticker) { now in
            guard playing else {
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
