import SwiftUI

/// Common-emitter amplifier with divider bias and an emitter resistor:
/// move the operating point, watch the output clip.
/// Mirrors `ohmwork/src/widgets/analog/CommonEmitterLab.tsx`.
struct CommonEmitterLab: View {
    private static let vcc: Double = 12
    private static let rc: Double = 4700
    private static let re: Double = 470
    private static let beta: Double = 200
    private static let alpha: Double = beta / (beta + 1)
    private static let iSat: Double = 1.4e-14 // saturation current: VBE ≈ 0.65 V at 1.2 mA
    private static let vt: Double = 0.02585   // thermal voltage at room temperature
    private static let vceSat: Double = 0.2
    private static let iCut: Double = 0.08e-3 // below this the transistor is as good as off
    private static let windowMs: Double = 2   // ms: two periods of a 1 kHz sine
    private static let samples: Int = 400

    private static let veSat: Double = (vcc - vceSat) / ((alpha * rc) / re + 1)
    private static let icSat: Double = (vcc - vceSat - veSat) / rc

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @State private var vbias: Double = 1.2
    @State private var amp: Double = 0.2

    private struct StagePoint {
        let ve: Double
        let vc: Double
        let ic: Double
        let sat: Bool
    }

    private struct WaveSummary {
        let base: [(Double, Double)]
        let collector: [(Double, Double)]
        let vcMin: Double
        let vcMax: Double
        let vceMin: Double
        let vceMax: Double
        let satHit: Bool
        let cutHit: Bool
    }

    /// Large-signal model of the stage for a given base voltage.
    /// Emitter: vb = VBE + IE·RE with IE = IS·(exp(VBE / VT) − 1), solved by bisection.
    /// Collector: VCC − α·IE·RC while active; in saturation it sits VCE_SAT above the emitter.
    private static func stage(_ vb: Double) -> StagePoint {
        if vb <= 0 {
            return StagePoint(ve: 0, vc: vcc, ic: 0, sat: false)
        }
        var lo = 0.0
        var hi = Swift.min(vb, 0.9)
        for _ in 0..<48 {
            let mid = (lo + hi) / 2.0
            if mid + iSat * (exp(mid / vt) - 1.0) * re < vb {
                lo = mid
            } else {
                hi = mid
            }
        }
        let ve = Swift.max(0.0, vb - (lo + hi) / 2.0)
        let active = vcc - alpha * (ve / re) * rc
        let floor = ve + vceSat
        let sat = active < floor
        let vc = sat ? floor : active
        return StagePoint(ve: ve, vc: vc, ic: (vcc - vc) / rc, sat: sat)
    }

    /// The load line: every (VCE, IC) pair the resistors allow.
    private static func loadLine(_ vce: Double) -> Double {
        (vcc - vce) / (rc + re / alpha)
    }

    private func volts(_ v: Double) -> String {
        "\(SIFormat.fixed(v, decimals: 2)) V"
    }

    private func computeWave() -> WaveSummary {
        var base: [(Double, Double)] = []
        var collector: [(Double, Double)] = []
        base.reserveCapacity(Self.samples + 1)
        collector.reserveCapacity(Self.samples + 1)

        var vcMin = Double.infinity
        var vcMax = -Double.infinity
        var vceMin = Double.infinity
        var vceMax = -Double.infinity
        var icMin = Double.infinity
        var satHit = false

        for k in 0...Self.samples {
            let t = (Self.windowMs * Double(k)) / Double(Self.samples)
            let vb = vbias + amp * sin(CircuitMath.tau * t)
            let s = Self.stage(vb)
            base.append((t, vb))
            collector.append((t, s.vc))
            vcMin = Swift.min(vcMin, s.vc)
            vcMax = Swift.max(vcMax, s.vc)
            vceMin = Swift.min(vceMin, s.vc - s.ve)
            vceMax = Swift.max(vceMax, s.vc - s.ve)
            icMin = Swift.min(icMin, s.ic)
            satHit = satHit || s.sat
        }

        return WaveSummary(
            base: base,
            collector: collector,
            vcMin: vcMin,
            vcMax: vcMax,
            vceMin: vceMin,
            vceMax: vceMax,
            satHit: satHit,
            cutHit: icMin < Self.iCut
        )
    }

    var body: some View {
        let q = Self.stage(vbias)
        let qVce = q.vc - q.ve
        let qCut = q.ic < Self.iCut
        let gain = (Self.stage(vbias + 0.001).vc - Self.stage(vbias - 0.001).vc) / 0.002
        let wave = computeWave()
        let vpp = wave.vcMax - wave.vcMin
        let clipped = amp > 0 && (wave.satHit || wave.cutHit)

        let tone: LabNoteTone
        let note: String
        if q.sat {
            tone = .bad
            note = "偏置太高，没有信号时三极管就已经饱和：集电极电压 \(volts(q.vc))，只比发射极高 0.2 V。输入再怎么变，输出也只是跟着基极小幅晃动，不再放大。把偏置调低。"
        } else if qCut {
            tone = .bad
            note = "偏置太低，没有信号时三极管几乎不导通（截止），集电极电压贴在电源的 12 V 上。只有输入往上摆的那一小段能把它打开，其余时间输出都是平的。把偏置调高。"
        } else if amp == 0 {
            tone = .neutral
            note = "没有输入信号：电路停在静态工作点，集电极电流 \(SIFormat.formatSI(q.ic, unit: "A"))，集电极电压 \(volts(q.vc))。"
        } else if wave.satHit && wave.cutHit {
            tone = .bad
            note = "输入太大：输出往下撞到饱和，往上撞到截止，两头都被削平了。减小输入幅度。"
        } else if wave.satHit {
            tone = .bad
            note = "工作点偏高（静态电流 \(SIFormat.formatSI(q.ic, unit: "A"))）：集电极电压往下摆到 \(volts(wave.vcMin)) 就饱和了，只比发射极高 0.2 V，再也下不去，波形底部被削平。这叫饱和失真，把偏置调低。"
        } else if wave.cutHit {
            tone = .bad
            note = "工作点偏低（静态电流 \(SIFormat.formatSI(q.ic, unit: "A"))）：电流减到 0 时三极管截止，集电极电压顶在电源的 12 V 上，波形顶部被削平。这叫截止失真，把偏置调高。"
        } else {
            tone = .good
            note = "不失真：输入峰峰值 \(SIFormat.formatSI(2 * amp, unit: "V"))，输出峰峰值 \(SIFormat.formatSI(vpp, unit: "V"))，放大约 \(SIFormat.sig(vpp / (2 * amp), digits: 2)) 倍。输入往上走时输出往下走，两者反相。"
        }

        let satEndFree = !q.sat && (Self.icSat - q.ic) * 1000.0 > 0.35
        let cutEndFree = q.ic * 1000.0 > 0.35

        let schematic = SchematicCanvas(width: 312, height: 256) {
            SchematicElement.wire(points: [CGPoint(x: 145, y: 40), CGPoint(x: 96, y: 40)])
            SchematicElement.wire(
                points: [CGPoint(x: 145, y: 40), CGPoint(x: 194, y: 40)],
                current: q.ic,
                scale: Self.icSat
            )
            SchematicElement.rail(x: 145, y: 40, label: "12 V")
            SchematicElement.resistor(x: 96, y: 70, rot: .r90, label: "R1", labelSide: .left)
            SchematicElement.wire(points: [CGPoint(x: 96, y: 100), CGPoint(x: 96, y: 150)])
            SchematicElement.resistor(x: 96, y: 180, rot: .r90, variable: true, label: "R2", labelSide: .left)
            SchematicElement.ground(x: 96, y: 210)
            SchematicElement.junction(x: 96, y: 140)
            SchematicElement.wire(points: [CGPoint(x: 96, y: 140), CGPoint(x: 150, y: 140)])
            SchematicElement.resistor(x: 194, y: 70, rot: .r90, label: "Rc", value: "4.7 kΩ", labelSide: .left)
            SchematicElement.wire(points: [CGPoint(x: 194, y: 100), CGPoint(x: 194, y: 110)])
            SchematicElement.junction(x: 194, y: 104)
            SchematicElement.bjt(x: 180, y: 140)
            SchematicElement.resistor(x: 194, y: 200, rot: .r90, label: "Re", value: "470 Ω")
            SchematicElement.ground(x: 194, y: 230)
            SchematicElement.wire(points: [CGPoint(x: 14, y: 140), CGPoint(x: 20, y: 140)])
            SchematicElement.capacitor(x: 50, y: 140, label: "C1")
            SchematicElement.wire(points: [CGPoint(x: 80, y: 140), CGPoint(x: 96, y: 140)])
            SchematicElement.port(x: 14, y: 140, label: "输入", side: .top)
            SchematicElement.wire(points: [CGPoint(x: 194, y: 104), CGPoint(x: 222, y: 104)])
            SchematicElement.capacitor(x: 252, y: 104, label: "C2", labelSide: .bottom)
            SchematicElement.wire(points: [CGPoint(x: 282, y: 104), CGPoint(x: 294, y: 104)])
            SchematicElement.port(x: 294, y: 104, label: "输出", side: .top)
            SchematicElement.label(x: 123, y: 132, text: volts(vbias), color: LabTheme.Trace.second)
            SchematicElement.label(x: 208, y: 84, text: volts(q.vc), anchor: .start, color: LabTheme.Trace.voltage)
            SchematicElement.label(x: 206, y: 176, text: volts(q.ve), anchor: .start, muted: true)
        }
        .accessibilityLabel("分压式偏置的共射放大电路")

        var loadLineMarkers: [PlotMarker] = []
        if !q.sat {
            loadLineMarkers.append(
                PlotMarker(x: Self.vceSat, y: Self.icSat * 1000.0, label: satEndFree ? "饱和" : nil, color: LabTheme.Trace.ref)
            )
        }
        loadLineMarkers.append(
            PlotMarker(x: Self.vcc, y: 0, label: cutEndFree ? "截止" : nil, color: LabTheme.Trace.ref)
        )
        loadLineMarkers.append(
            PlotMarker(
                x: qVce,
                y: q.ic * 1000.0,
                label: q.sat ? "Q（饱和）" : qCut ? "Q（截止）" : "Q",
                color: LabTheme.Trace.current
            )
        )

        let loadLinePlot = LabPlotView(
            x: PlotAxis(min: 0, max: 12, label: "VCE (V)", ticks: [0, 3, 6, 9, 12]),
            y: PlotAxis(min: 0, max: 3, label: "IC (mA)"),
            series: [
                PlotSeries(fn: { v in Self.loadLine(v) * 1000.0 }, label: "负载线", color: LabTheme.Trace.ref),
                PlotSeries(
                    points: [
                        (wave.vceMin, Self.loadLine(wave.vceMin) * 1000.0),
                        (wave.vceMax, Self.loadLine(wave.vceMax) * 1000.0),
                    ],
                    label: "信号摆动的范围",
                    color: LabTheme.Trace.voltage,
                    width: 4
                ),
            ],
            markers: loadLineMarkers,
            height: 230
        )
        .accessibilityLabel("负载线和静态工作点")

        let wavePlot = LabPlotView(
            x: PlotAxis(min: 0, max: Self.windowMs, label: "时间 (ms)"),
            y: PlotAxis(min: 0, max: 14, label: "电压 (V)", ticks: [0, 3, 6, 9, 12]),
            series: [
                PlotSeries(points: wave.collector, label: "集电极电压（输出）", color: LabTheme.Trace.voltage),
                PlotSeries(points: wave.base, label: "基极电压（偏置 + 输入）", color: LabTheme.Trace.second),
                PlotSeries(
                    points: [(0, q.vc), (Self.windowMs, q.vc)],
                    label: "静态时的集电极电压",
                    color: LabTheme.Trace.ref,
                    dashed: true,
                    width: 1.25
                ),
            ],
            lines: [PlotRefLine(y: Self.vcc, label: "电源 12 V")],
            height: 230
        )
        .accessibilityLabel("基极和集电极的电压波形")

        return LabCard(
            title: "共射放大电路实验台",
            hint: "拖动基极偏置，让工作点 Q 沿着负载线移动；再加大输入，看输出先在哪一头被削平。",
            onReset: {
                vbias = 1.2
                amp = 0.2
            }
        ) {
            LabStage {
                VStack(spacing: 16) {
                    if horizontalSizeClass == .regular {
                        HStack(alignment: .center, spacing: 20) {
                            schematic.frame(width: 312)
                            loadLinePlot
                        }
                    } else {
                        VStack(spacing: 14) {
                            schematic
                            loadLinePlot
                        }
                    }
                    wavePlot
                }
            }

            LabControls {
                LabSlider(
                    label: "基极偏置 VB（调 R2）",
                    value: $vbias,
                    min: 0.4,
                    max: 2.4,
                    step: 0.01,
                    format: volts,
                    color: LabTheme.Trace.second
                )
                LabSlider(
                    label: "输入幅度（峰值）",
                    value: $amp,
                    min: 0,
                    max: 0.8,
                    step: 0.01,
                    format: { SIFormat.formatSI($0, unit: "V") }
                )
            }

            LabReadouts {
                LabReadout(label: "静态 IC", value: SIFormat.formatSI(q.ic, unit: "A"), color: LabTheme.Trace.current)
                LabReadout(
                    label: "静态 VCE",
                    value: volts(qVce),
                    sub: q.sat ? "已饱和" : qCut ? "已截止" : "放大区"
                )
                LabReadout(
                    label: "电压增益",
                    value: (q.sat || qCut) ? "—" : "\(SIFormat.fixed(gain, decimals: 1)) 倍",
                    sub: (q.sat || qCut) ? "不再放大" : "≈ −Rc / Re = −10"
                )
                LabReadout(
                    label: "输出峰峰值",
                    value: SIFormat.formatSI(vpp, unit: "V"),
                    color: LabTheme.Trace.voltage,
                    sub: clipped ? "已削波" : nil
                )
            }

            LabNote(tone: tone, text: note)
        }
    }
}
