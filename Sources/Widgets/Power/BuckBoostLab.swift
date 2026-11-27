import Combine
import SwiftUI

/// Buck and boost converters: the two switch states, the switch-node square wave and the inductor's triangle current.
/// Mirrors `ohmwork/src/widgets/power/BuckBoostLab.tsx`.
struct BuckBoostLab: View {
    enum Mode: String, Hashable {
        case buck
        case boost
    }

    private enum Phase {
        case on, off, idle
    }

    private struct Preset {
        let vin: Double
        let d: Double
        let l: Double
        let f: Double
        let i: Double
    }

    private struct Operating {
        /// Continuous conduction: the inductor current never reaches zero.
        let ccm: Bool
        let vout: Double
        /// What the ideal (continuous-mode) formula gives.
        let ideal: Double
        let iMin: Double
        let iPeak: Double
        /// Average inductor current.
        let iAvg: Double
        /// Fraction of the period during which the inductor current falls.
        let d2: Double
    }

    /// Everyday designs: 12 V → 5 V at 1 A, and one lithium cell → 5 V at 0.5 A.
    private static let presets: [Mode: Preset] = [
        .buck: Preset(vin: 12, d: 0.42, l: 22e-6, f: 500e3, i: 1),
        .boost: Preset(vin: 3.7, d: 0.26, l: 10e-6, f: 500e3, i: 0.5),
    ]

    /// The boost duty cycle stops at 0.85: 1 / (1 − D) runs away beyond that.
    private static let ranges: [Mode: (vin: ClosedRange<Double>, d: ClosedRange<Double>)] = [
        .buck: (5...24, 0.1...0.9),
        .boost: (2.5...12, 0.1...0.85),
    ]

    /// Switching periods per real second in the slow-motion replay.
    private static let replaySpeed: Double = 0.4
    /// Current that makes the dots on the wires look fast.
    private static let iScale: Double = 3

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @State private var mode: Mode = .buck
    @State private var vinRaw: Double = presets[.buck]!.vin
    @State private var dRaw: Double = presets[.buck]!.d
    @State private var l: Double = presets[.buck]!.l
    @State private var f: Double = presets[.buck]!.f
    @State private var iOut: Double = presets[.buck]!.i
    @State private var playing: Bool = true
    @State private var time: Double = 0
    @State private var lastTick: Date? = nil

    private let ticker = Timer.publish(every: 1.0 / 60.0, on: .main, in: .common).autoconnect()

    private func load(_ m: Mode) {
        let p = Self.presets[m]!
        mode = m
        vinRaw = p.vin
        dRaw = p.d
        l = p.l
        f = p.f
        iOut = p.i
    }

    /// Lossless converter with a fixed duty cycle (no feedback loop) feeding a
    /// constant load current. In continuous mode the textbook formulas hold. When
    /// half the ripple exceeds the average inductor current the converter is in
    /// discontinuous mode, and the output follows from charge balance instead.
    private static func solve(mode: Mode, vin: Double, d: Double, l: Double, f: Double, iOut: Double) -> Operating {
        if mode == .buck {
            let ideal = d * vin
            let ripple = ((vin - ideal) * d) / (l * f)
            if iOut >= ripple / 2.0 {
                return Operating(
                    ccm: true,
                    vout: ideal,
                    ideal: ideal,
                    iMin: iOut - ripple / 2.0,
                    iPeak: iOut + ripple / 2.0,
                    iAvg: iOut,
                    d2: 1.0 - d
                )
            }
            let vout = vin / (1.0 + (2.0 * l * f * iOut) / (d * d * vin))
            let iPeak = ((vin - vout) * d) / (l * f)
            let d2 = min(1.0 - d, ((vin - vout) * d) / vout)
            return Operating(ccm: false, vout: vout, ideal: ideal, iMin: 0, iPeak: iPeak, iAvg: iOut, d2: d2)
        }
        let ideal = vin / (1.0 - d)
        let ripple = (vin * d) / (l * f)
        let iAvg = iOut / (1.0 - d)
        if iAvg >= ripple / 2.0 {
            return Operating(
                ccm: true,
                vout: ideal,
                ideal: ideal,
                iMin: iAvg - ripple / 2.0,
                iPeak: iAvg + ripple / 2.0,
                iAvg: iAvg,
                d2: 1.0 - d
            )
        }
        let vout = vin * (1.0 + (vin * d * d) / (2.0 * l * f * iOut))
        let d2 = min(1.0 - d, (vin * d) / (vout - vin))
        return Operating(ccm: false, vout: vout, ideal: ideal, iMin: 0, iPeak: ripple, iAvg: (ripple * (d + d2)) / 2.0, d2: d2)
    }

    /// Round up to 1, 2 or 5 times a power of ten: an axis limit that only moves in big steps.
    private static func niceCeil(_ v: Double) -> Double {
        guard v > 0 else { return 1 }
        let mag = pow(10.0, floor(log10(v)))
        let n = v / mag
        let mult: Double = n <= 1 ? 1 : (n <= 2 ? 2 : (n <= 5 ? 5 : 10))
        return mult * mag
    }

    var body: some View {
        let range = Self.ranges[mode]!
        let vin = CircuitMath.clamp(vinRaw, min: range.vin.lowerBound, max: range.vin.upperBound)
        let d = CircuitMath.clamp(dRaw, min: range.d.lowerBound, max: range.d.upperBound)
        let buck = mode == .buck
        let op = Self.solve(mode: mode, vin: vin, d: d, l: l, f: f, iOut: iOut)
        let ripple = op.iPeak - op.iMin
        let rippleRatio = ripple / op.iAvg
        let hasIdle = op.d2 < 1.0 - d - 1e-9

        // two switching periods, time in μs
        let period = 1e6 / f
        var current: [(Double, Double)] = []
        var node: [(Double, Double)] = []
        for n in 0..<2 {
            let t0 = Double(n) * period
            current.append((t0, op.iMin))
            current.append((t0 + d * period, op.iPeak))
            node.append((t0, buck ? vin : 0.0))
            node.append((t0 + d * period, buck ? 0.0 : op.vout))
            if hasIdle {
                current.append((t0 + (d + op.d2) * period, 0.0))
                node.append((t0 + (d + op.d2) * period, buck ? op.vout : vin))
            }
        }
        current.append((2.0 * period, op.iMin))
        node.append((2.0 * period, node.last!.1))

        // where the slow-motion replay is right now
        let cycles = (time * Self.replaySpeed).truncatingRemainder(dividingBy: 2.0)
        let frac = cycles.truncatingRemainder(dividingBy: 1.0)
        let phase: Phase = frac < d ? .on : (frac < d + op.d2 ? .off : .idle)
        let iL: Double = {
            switch phase {
            case .on: return op.iMin + (ripple * frac) / d
            case .off: return op.iPeak - (ripple * (frac - d)) / max(op.d2, 1e-9)
            case .idle: return 0
            }
        }()
        let iSwitch = phase == .on ? iL : 0.0
        let iDiode = phase == .off ? iL : 0.0
        // what the inductor (buck) or the diode (boost) delivers, minus what the load takes
        let iCap = (buck ? iL : iDiode) - iOut
        let cursor = cycles * period

        let vMax = buck ? 25.0 : Self.niceCeil(op.vout * 1.1)
        let iMax = Self.niceCeil(op.iPeak * 1.1)
        let ticks = [0.0, 0.5, 1.0, 1.5, 2.0].map { $0 * period }

        let caption: String = {
            switch phase {
            case .on:
                return buck ? "开关导通：输入给电感充能，电流上升" : "开关导通：电感接在输入两端，储存能量"
            case .off:
                return buck ? "开关关断：电感经二极管续流，电流下降" : "开关关断：电感把能量推向输出"
            case .idle:
                return "电感电流已经降到 0：只剩电容给负载供电"
            }
        }()

        let tone: LabNoteTone
        let note: String
        if !op.ccm {
            let runaway = !buck && op.vout > 4.0 * op.ideal
            tone = runaway ? .bad : .warn
            let formula = buck ? "D × Vin" : "Vin / (1 − D)"
            let tail = runaway
                ? "没有反馈的 Boost 在轻载时输出会一路飙升，直到击穿开关管和电容。"
                : "真实芯片靠反馈自动把占空比调小，输出才稳得住。"
            note = "负载电流太小，电感电流每个周期都掉到 0，进入断续模式。输出不再是 \(formula) = \(SIFormat.formatSI(op.ideal, unit: "V"))，而是升到 \(SIFormat.formatSI(op.vout, unit: "V"))。\(tail)"
        } else if !buck && d > 0.75 {
            tone = .warn
            note = "升压 \(SIFormat.sig(1.0 / (1.0 - d), digits: 2)) 倍。公式里没算损耗：实际电路升到 4 倍以上效率就明显下降，而且电感电流 \(SIFormat.formatSI(op.iAvg, unit: "A")) 远大于输出电流 \(SIFormat.formatSI(iOut, unit: "A"))。"
        } else if rippleRatio > 0.6 {
            tone = .warn
            note = "纹波电流是平均电流的 \(SIFormat.percent(rippleRatio))，偏大：峰值电流高，输出纹波也大。加大电感，或者提高开关频率。"
        } else if rippleRatio < 0.1 {
            tone = .neutral
            note = "纹波只有平均电流的 \(SIFormat.percent(rippleRatio))，很平，但电感选大了：体积、成本和响应速度都吃亏。"
        } else {
            tone = .good
            note = "纹波电流是平均电流的 \(SIFormat.percent(rippleRatio))，在常用的 20%–40% 附近。选电感时，饱和电流要大于峰值 \(SIFormat.formatSI(op.iPeak, unit: "A"))。"
        }

        let schematic = SchematicCanvas(width: 340, height: 212) {
            if buck {
                SchematicElement.wire(points: [CGPoint(x: 30, y: 80), CGPoint(x: 30, y: 50), CGPoint(x: 60, y: 50)], current: iSwitch, scale: Self.iScale)
                SchematicElement.wire(points: [CGPoint(x: 120, y: 50), CGPoint(x: 140, y: 50)], current: iSwitch, scale: Self.iScale)
                SchematicElement.wire(points: [CGPoint(x: 140, y: 50), CGPoint(x: 160, y: 50)], current: iL, scale: Self.iScale)
                SchematicElement.wire(points: [CGPoint(x: 220, y: 50), CGPoint(x: 250, y: 50)], current: iL, scale: Self.iScale)
                SchematicElement.wire(points: [CGPoint(x: 250, y: 170), CGPoint(x: 140, y: 170)], current: iL, scale: Self.iScale)
                SchematicElement.wire(points: [CGPoint(x: 140, y: 170), CGPoint(x: 30, y: 170), CGPoint(x: 30, y: 140)], current: iSwitch, scale: Self.iScale)
                SchematicElement.wire(points: [CGPoint(x: 140, y: 170), CGPoint(x: 140, y: 140)], current: iDiode, scale: Self.iScale)
                SchematicElement.wire(points: [CGPoint(x: 140, y: 80), CGPoint(x: 140, y: 50)], current: iDiode, scale: Self.iScale)

                SchematicElement.switchPart(x: 90, y: 50, closed: phase == .on)
                SchematicElement.label(x: 90, y: 26, text: "开关")
                SchematicElement.inductor(x: 190, y: 50, label: "电感", value: SIFormat.formatSI(l, unit: "H"))
                SchematicElement.diode(x: 140, y: 110, rot: .r270, label: "二极管", dim: phase != .off)
            } else {
                SchematicElement.wire(points: [CGPoint(x: 30, y: 80), CGPoint(x: 30, y: 50), CGPoint(x: 60, y: 50)], current: iL, scale: Self.iScale)
                SchematicElement.wire(points: [CGPoint(x: 120, y: 50), CGPoint(x: 140, y: 50)], current: iL, scale: Self.iScale)
                SchematicElement.wire(points: [CGPoint(x: 140, y: 50), CGPoint(x: 140, y: 80)], current: iSwitch, scale: Self.iScale)
                SchematicElement.wire(points: [CGPoint(x: 140, y: 140), CGPoint(x: 140, y: 170)], current: iSwitch, scale: Self.iScale)
                SchematicElement.wire(points: [CGPoint(x: 140, y: 50), CGPoint(x: 160, y: 50)], current: iDiode, scale: Self.iScale)
                SchematicElement.wire(points: [CGPoint(x: 220, y: 50), CGPoint(x: 250, y: 50)], current: iDiode, scale: Self.iScale)
                SchematicElement.wire(points: [CGPoint(x: 250, y: 170), CGPoint(x: 140, y: 170)], current: iDiode, scale: Self.iScale)
                SchematicElement.wire(points: [CGPoint(x: 140, y: 170), CGPoint(x: 30, y: 170), CGPoint(x: 30, y: 140)], current: iL, scale: Self.iScale)

                SchematicElement.inductor(x: 90, y: 50, label: "电感", value: SIFormat.formatSI(l, unit: "H"))
                SchematicElement.switchPart(x: 140, y: 110, rot: .r90, closed: phase == .on)
                SchematicElement.label(x: 126, y: 114, text: "开关", anchor: .end)
                SchematicElement.diode(x: 190, y: 50, label: "二极管", dim: phase != .off)
            }

            SchematicElement.wire(points: [CGPoint(x: 250, y: 50), CGPoint(x: 320, y: 50), CGPoint(x: 320, y: 80)], current: iOut, scale: Self.iScale)
            SchematicElement.wire(points: [CGPoint(x: 320, y: 140), CGPoint(x: 320, y: 170), CGPoint(x: 250, y: 170)], current: iOut, scale: Self.iScale)
            SchematicElement.wire(points: [CGPoint(x: 250, y: 50), CGPoint(x: 250, y: 80)], current: iCap, scale: Self.iScale)
            SchematicElement.wire(points: [CGPoint(x: 250, y: 140), CGPoint(x: 250, y: 170)], current: iCap, scale: Self.iScale)

            SchematicElement.source(x: 30, y: 110, rot: .r90, kind: .dc, label: "输入", value: SIFormat.formatSI(vin, unit: "V"))
            SchematicElement.capacitor(x: 250, y: 110, rot: .r90, label: "电容", labelSide: .left)
            SchematicElement.resistor(x: 320, y: 110, rot: .r90)
            // placed by hand, lower than the default, so the value clears the capacitor's plates
            SchematicElement.label(x: 304, y: 118, text: "负载", anchor: .end)
            SchematicElement.label(x: 304, y: 134, text: SIFormat.formatSI(iOut, unit: "A"), anchor: .end, muted: true)

            SchematicElement.junction(x: 140, y: 50)
            SchematicElement.junction(x: 250, y: 50)
            SchematicElement.junction(x: 140, y: 170)
            SchematicElement.junction(x: 250, y: 170)

            SchematicElement.label(x: 140, y: 40, text: "SW", muted: true)
            SchematicElement.label(x: 285, y: 40, text: SIFormat.formatSI(op.vout, unit: "V"), color: LabTheme.Trace.voltage)
            SchematicElement.label(x: 170, y: 200, text: caption, muted: true)
        }
        .accessibilityLabel(buck ? "Buck 降压电路：开关、续流二极管、电感、输出电容和负载" : "Boost 升压电路：电感、接地的开关、二极管、输出电容和负载")

        let plots = VStack(spacing: 8) {
            LabPlotView(
                x: PlotAxis(min: 0, max: 2.0 * period, ticks: ticks, format: { SIFormat.sig($0, digits: 3) }),
                y: PlotAxis(min: 0, max: vMax, label: "电压 (V)"),
                series: [
                    PlotSeries(points: node, label: "开关节点 SW", color: LabTheme.Trace.voltage, step: true),
                    PlotSeries(points: [(0, op.vout), (2.0 * period, op.vout)], label: "输出", color: LabTheme.Trace.second, dashed: true, width: 1.5),
                    PlotSeries(points: [(0, vin), (2.0 * period, vin)], label: "输入", color: LabTheme.Trace.ref, dashed: true, width: 1.5),
                ],
                lines: [
                    PlotRefLine(x: cursor)
                ],
                height: 150
            )
            LabPlotView(
                x: PlotAxis(min: 0, max: 2.0 * period, label: "时间 (μs)", ticks: ticks, format: { SIFormat.sig($0, digits: 3) }),
                y: PlotAxis(min: 0, max: iMax, label: "电感电流 (A)"),
                series: [
                    PlotSeries(points: current, label: "电感电流", color: LabTheme.Trace.current),
                    PlotSeries(points: [(0, op.iAvg), (2.0 * period, op.iAvg)], label: "平均值", color: LabTheme.Trace.ref, dashed: true, width: 1.5),
                ],
                markers: [
                    PlotMarker(x: cursor, y: iL, color: LabTheme.Trace.current)
                ],
                lines: [
                    PlotRefLine(x: cursor)
                ],
                height: 170
            )
        }

        return LabCard(
            title: "Buck / Boost 实验台",
            hint: "电路图用慢动作重放开关的两个状态。调占空比看输出电压，调电感和频率看电流纹波，再把负载电流拖到很小。",
            onReset: {
                load(.buck)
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
                        plots
                    }
                } else {
                    VStack(spacing: 14) {
                        schematic
                        plots
                    }
                }
            }

            LabControls {
                LabSegmented(
                    "电路",
                    selection: Binding(
                        get: { mode },
                        set: { load($0) }
                    ),
                    options: [
                        (.buck, "Buck 降压"),
                        (.boost, "Boost 升压"),
                    ]
                )
                LabSlider(
                    label: "占空比 D",
                    value: Binding(get: { d }, set: { dRaw = $0 }),
                    min: range.d.lowerBound,
                    max: range.d.upperBound,
                    step: 0.01,
                    format: { SIFormat.percent($0) }
                )
                LabSlider(
                    label: "输入电压",
                    value: Binding(get: { vin }, set: { vinRaw = $0 }),
                    min: range.vin.lowerBound,
                    max: range.vin.upperBound,
                    step: 0.1,
                    unit: "V"
                )
                LabSlider(
                    label: "电感 L",
                    value: $l,
                    min: 2.2e-6,
                    max: 100e-6,
                    unit: "H",
                    log: true,
                    snap: .e12
                )
                LabSlider(
                    label: "开关频率 f",
                    value: $f,
                    min: 100e3,
                    max: 2e6,
                    unit: "Hz",
                    log: true
                )
                LabSlider(
                    label: "负载电流",
                    value: $iOut,
                    min: 0.05,
                    max: 3,
                    step: 0.05,
                    unit: "A",
                    color: LabTheme.Trace.current
                )
            }

            LabReadouts {
                LabReadout(
                    label: "输出电压",
                    value: SIFormat.formatSI(op.vout, unit: "V"),
                    color: LabTheme.Trace.voltage,
                    sub: !op.ccm
                        ? "理想公式给出 \(SIFormat.formatSI(op.ideal, unit: "V"))"
                        : (buck
                            ? "D × Vin = \(SIFormat.percent(d)) × \(SIFormat.formatSI(vin, unit: "V"))"
                            : "Vin / (1 − D) = \(SIFormat.formatSI(vin, unit: "V")) / \(SIFormat.fixed(1.0 - d, decimals: 2))")
                )
                LabReadout(
                    label: "电感纹波电流 ΔI",
                    value: SIFormat.formatSI(ripple, unit: "A"),
                    color: LabTheme.Trace.current,
                    sub: "平均电流 \(SIFormat.formatSI(op.iAvg, unit: "A"))"
                )
                LabReadout(label: "电感峰值电流", value: SIFormat.formatSI(op.iPeak, unit: "A"))
                LabReadout(
                    label: "导通模式",
                    value: op.ccm ? "连续" : "断续",
                    sub: op.ccm ? "电感电流始终大于 0" : "每个周期都掉到 0"
                )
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
