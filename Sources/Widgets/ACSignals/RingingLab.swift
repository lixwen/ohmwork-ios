import SwiftUI

/// A fast logic edge into stray L and C: overshoot and ringing, and the series resistor that tames them.
struct RingingLab: View {
    @State private var r: Double = 22

    /// About 5 cm of wire, and a pin plus a scope probe at the far end.
    private let lVal: Double = 50e-9
    private let cVal: Double = 20e-12
    /// The logic swing, and what a 3.3 V pin usually tolerates (supply + 0.3 V).
    private let vdd: Double = 3.3
    private let vLimit: Double = 3.6
    /// Time axis in ns; the edge leaves the driver at edgeNs.
    private let windowNs: Double = 60
    private let edgeNs: Double = 5
    private let dtNs: Double = 0.05

    private var w0: Double { 1.0 / sqrt(lVal * cVal) }
    private var z0: Double { sqrt(lVal / cVal) }
    private var f0: Double { w0 / CircuitMath.tau }

    /// Voltage across C, t seconds after a 0 → 1 step into the series R-L-C. Closed form for every damping ratio.
    private func stepResponse(t: Double, zeta: Double) -> Double {
        if t <= 0 { return 0 }
        let a = zeta * w0
        if abs(zeta - 1.0) < 1e-3 {
            return 1.0 - exp(-a * t) * (1.0 + a * t)
        }
        if zeta < 1.0 {
            let wd = w0 * sqrt(1.0 - zeta * zeta)
            return 1.0 - exp(-a * t) * (cos(wd * t) + (a / wd) * sin(wd * t))
        }
        let s = w0 * sqrt(zeta * zeta - 1.0)
        let s1 = -a + s
        let s2 = -a - s
        return 1.0 - (s2 * exp(s1 * t) - s1 * exp(s2 * t)) / (s2 - s1)
    }

    var body: some View {
        let zeta = r / (2.0 * z0)
        let q = z0 / r

        var points: [(Double, Double)] = []
        var t10 = Double.nan
        var t90 = Double.nan
        var prev = 0.0
        var k = 0
        while Double(k) * dtNs <= windowNs + 1e-9 {
            let ns = Double(k) * dtNs
            let y = stepResponse(t: (ns - edgeNs) * 1e-9, zeta: zeta)
            let dy = y - prev
            let denom = dy != 0 ? dy : 1.0
            if t10.isNaN && y >= 0.1 {
                t10 = ns - (dtNs * (y - 0.1)) / denom
            }
            if t90.isNaN && y >= 0.9 {
                t90 = ns - (dtNs * (y - 0.9)) / denom
            }
            prev = y
            points.append((ns, vdd * y))
            k += 1
        }
        let rise = (t90 - t10) * 1e-9

        let overshoot = zeta < 1.0 ? exp((-.pi * zeta) / sqrt(1.0 - zeta * zeta)) : 0.0
        let peak = vdd * (1.0 + overshoot)
        let ringing = zeta < 1.0
        let riseText = rise.isFinite ? SIFormat.formatSI(rise, unit: "s") : "超过 \(Int(windowNs)) ns"
        let rText = SIFormat.formatSI(r, unit: "Ω")

        let tone: LabNoteTone
        let note: String
        if overshoot > 0.3 {
            tone = .bad
            note = "R = \(rText)，Q = \(SIFormat.sig(q, digits: 2))：电压一路冲到 \(SIFormat.formatSI(peak, unit: "V")) 才回头，又来回振荡了好几个周期。3.3 V 芯片的引脚一般只允许到 \(vLimit) V，超出的部分会灌进引脚的保护二极管。"
        } else if peak > vLimit {
            tone = .warn
            note = "R = \(rText)：还有 \(SIFormat.percent(overshoot, decimals: 1)) 的过冲，峰值 \(SIFormat.formatSI(peak, unit: "V"))，仍然高于 \(vLimit) V。再加大一点电阻就能压住。"
        } else if zeta <= 1.2 {
            tone = .good
            let overText = overshoot < 0.0005 ? "没有过冲" : "过冲只有 \(SIFormat.percent(overshoot, decimals: 1))"
            note = "R = \(rText)：\(overText)，边沿干净，上升时间 \(riseText)。电阻到 2√(L/C) = \(SIFormat.formatSI(2.0 * z0, unit: "Ω")) 时，刚好不再振荡。"
        } else {
            tone = .warn
            note = "R = \(rText)：振铃没有了，但边沿被拖慢到 \(riseText)。电阻再大，高速信号的电平还没到位，下一位数据就来了。"
        }

        return LabCard(
            title: "边沿上的振铃",
            hint: "驱动端输出一个 0 → 3.3 V 的理想跳变。拖动回路里的电阻，看接收端的波形从剧烈振荡变得干净，再变得迟缓。",
            onReset: {
                r = 22
            }
        ) {
            LabStage {
                VStack(spacing: 16) {
                    SchematicCanvas(width: 290, height: 170) {
                        SchematicElement.wire(points: [CGPoint(x: 30, y: 60), CGPoint(x: 60, y: 60)])
                        SchematicElement.wire(points: [CGPoint(x: 120, y: 60), CGPoint(x: 140, y: 60)])
                        SchematicElement.wire(points: [CGPoint(x: 200, y: 60), CGPoint(x: 260, y: 60)])
                        SchematicElement.wire(points: [CGPoint(x: 230, y: 60), CGPoint(x: 230, y: 80)])
                        SchematicElement.resistor(x: 90, y: 60, label: "回路电阻", value: rText)
                        SchematicElement.inductor(x: 170, y: 60, label: "走线电感", value: SIFormat.formatSI(lVal, unit: "H"))
                        SchematicElement.capacitor(x: 230, y: 110, rot: .r90, label: "负载电容", value: SIFormat.formatSI(cVal, unit: "F"), labelSide: .left)
                        SchematicElement.junction(x: 230, y: 60)
                        SchematicElement.ground(x: 230, y: 140)
                        SchematicElement.port(x: 30, y: 60, label: "驱动端", side: .top)
                        SchematicElement.port(x: 260, y: 60, label: "接收端", side: .top, color: LabTheme.Trace.voltage)
                    }
                    .accessibilityLabel("驱动端经过串联电阻和走线电感，接到带有对地电容的接收端")

                    LabPlotView(
                        x: PlotAxis(min: 0, max: windowNs, label: "时间 (ns)"),
                        y: PlotAxis(min: -0.5, max: 7, label: "电压 (V)", ticks: [0, 2, 4, 6]),
                        series: [
                            PlotSeries(
                                points: [(0, 0), (edgeNs, 0), (edgeNs, vdd), (windowNs, vdd)],
                                label: "驱动端（理想跳变）",
                                color: LabTheme.Trace.ref,
                                dashed: true
                            ),
                            PlotSeries(
                                points: points,
                                label: "接收端实际看到的",
                                color: LabTheme.Trace.voltage
                            )
                        ],
                        lines: [
                            PlotRefLine(y: vLimit, label: "引脚上限 \(vLimit) V", color: LabTheme.Trace.power)
                        ],
                        height: 250
                    )
                }
            }
            LabControls {
                LabSlider(label: "回路电阻 R（驱动脚内阻 + 外加的串联电阻）", value: $r, min: 4.7, max: 330, unit: "Ω", log: true, snap: .e12)
            }
            LabReadouts {
                LabReadout(
                    label: "峰值电压",
                    value: SIFormat.formatSI(peak, unit: "V"),
                    color: LabTheme.Trace.voltage,
                    sub: "过冲 \(SIFormat.percent(overshoot, decimals: 1))"
                )
                LabReadout(label: "Q 值", value: SIFormat.sig(q, digits: 2), sub: "√(L/C)/R")
                LabReadout(
                    label: "振铃频率",
                    value: ringing ? SIFormat.formatSI(f0 * sqrt(1.0 - zeta * zeta), unit: "Hz") : "不振荡",
                    sub: ringing ? "LC 的谐振频率 \(SIFormat.formatSI(f0, unit: "Hz"))" : "阻尼足够大"
                )
                LabReadout(label: "上升时间", value: riseText, sub: "从 10% 到 90%")
            }
            LabNote(tone: tone, text: note)
        }
    }
}
