import SwiftUI

private enum ElementKind: String, Hashable {
    case r, c, l, rc
}

/// One element across an AC source: who peaks first, the voltage or the current, and by how much.
struct ImpedancePhaseLab: View {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var kind: ElementKind = .c
    @State private var freq: Double = 1000

    private let rVal: Double = 1000
    private let cVal: Double = 100e-9
    private let lVal: Double = 10e-3
    private let vp: Double = 1
    /// The current trace is drawn at 3/4 height so it stays visible when it lies on top of the voltage.
    private let iDrawn: Double = 0.75
    private let samplesCount: Int = 400

    private func ohms(_ v: Double) -> String {
        SIFormat.formatSI(v, unit: "Ω")
    }

    var body: some View {
        let xc = 1.0 / (CircuitMath.tau * freq * cVal)
        let xl = CircuitMath.tau * freq * lVal
        // |Z| and how far the current runs ahead of the voltage (degrees; negative = behind)
        let z: Double = {
            switch kind {
            case .r: return rVal
            case .c: return xc
            case .l: return xl
            case .rc: return hypot(rVal, xc)
            }
        }()
        let lead: Double = {
            switch kind {
            case .r: return 0
            case .c: return 90
            case .l: return -90
            case .rc: return atan2(xc, rVal) * 180.0 / .pi
            }
        }()
        let ip = vp / z

        let rad = lead * .pi / 180.0
        var vPts: [(Double, Double)] = []
        var iPts: [(Double, Double)] = []
        vPts.reserveCapacity(samplesCount + 1)
        iPts.reserveCapacity(samplesCount + 1)
        for k in 0...samplesCount {
            let x = (2.0 * Double(k)) / Double(samplesCount)
            vPts.append((x, sin(CircuitMath.tau * x)))
            iPts.append((x, iDrawn * sin(CircuitMath.tau * x + rad)))
        }

        let hz = SIFormat.formatSI(freq, unit: "Hz")
        let amps = SIFormat.formatSI(ip, unit: "A")
        let phaseText = lead == 0
            ? "同相"
            : "电流\(lead > 0 ? "超前" : "滞后") \(SIFormat.fixed(abs(lead), decimals: kind == .rc ? 1 : 0))°"
        let nearShort = z < 5

        let note: String = {
            switch kind {
            case .r:
                return "电阻：电流和电压同时到达波峰。不管频率怎么变，阻抗都是 \(ohms(rVal))，电流峰值都是 \(amps)。"
            case .c:
                if nearShort {
                    return "电容：\(hz) 时容抗只剩 \(ohms(xc))，对这么高的频率它近乎短路，1 V 就推出 \(amps) 的电流。相位关系不变，电流仍然超前 90°。"
                } else {
                    return "电容：电流比电压早四分之一个周期到达波峰（超前 90°）。\(hz) 时容抗 \(ohms(xc))，电流峰值 \(amps)。"
                }
            case .l:
                if nearShort {
                    return "电感：\(hz) 时感抗只剩 \(ohms(xl))，对这么低的频率它近乎一根导线，1 V 就推出 \(amps) 的电流。相位关系不变，电流仍然滞后 90°。"
                } else {
                    return "电感：电流比电压晚四分之一个周期到达波峰（滞后 90°）。\(hz) 时感抗 \(ohms(xl))，电流峰值 \(amps)。"
                }
            case .rc:
                if xc > 3 * rVal {
                    return "容抗 \(ohms(xc)) 比电阻大得多，总阻抗 \(ohms(z)) 主要由电容决定。电流超前 \(SIFormat.fixed(lead, decimals: 1))°，整体更像一只电容。"
                } else if xc < rVal / 3.0 {
                    return "容抗只有 \(ohms(xc))，比电阻小得多，总阻抗 \(ohms(z)) 几乎就是电阻。电流只超前 \(SIFormat.fixed(lead, decimals: 1))°，整体更像一只电阻。"
                } else {
                    return "串联后的阻抗是 √(R² + Xc²) = \(ohms(z))，不是直接相加的 \(ohms(rVal + xc))。电流超前 \(SIFormat.fixed(lead, decimals: 1))°，落在电阻的 0° 和电容的 90° 之间。"
                }
            }
        }()

        let schematic = SchematicCanvas(width: 250, height: 185) {
            if kind == .rc {
                SchematicElement.wire(points: [CGPoint(x: 40, y: 80), CGPoint(x: 40, y: 50), CGPoint(x: 80, y: 50)])
                SchematicElement.wire(points: [CGPoint(x: 140, y: 50), CGPoint(x: 180, y: 50), CGPoint(x: 180, y: 80)])
                SchematicElement.resistor(x: 110, y: 50, label: "R", value: ohms(rVal))
            } else {
                SchematicElement.wire(points: [CGPoint(x: 40, y: 80), CGPoint(x: 40, y: 50), CGPoint(x: 180, y: 50), CGPoint(x: 180, y: 80)])
            }
            SchematicElement.wire(points: [CGPoint(x: 180, y: 140), CGPoint(x: 180, y: 170), CGPoint(x: 40, y: 170), CGPoint(x: 40, y: 140)])
            SchematicElement.source(x: 40, y: 110, rot: .r90, kind: .ac, label: "信号源", value: "峰值 1 V")
            if kind == .l {
                SchematicElement.inductor(x: 180, y: 110, rot: .r90, label: "L", value: SIFormat.formatSI(lVal, unit: "H"))
            } else if kind == .r {
                SchematicElement.resistor(x: 180, y: 110, rot: .r90, label: "R", value: ohms(rVal))
            } else {
                SchematicElement.capacitor(x: 180, y: 110, rot: .r90, label: "C", value: SIFormat.formatSI(cVal, unit: "F"))
            }
        }
        .accessibilityLabel("交流信号源接着被测元件的回路")

        let plot = LabPlotView(
            x: PlotAxis(min: 0, max: 2, label: "时间 (周期)", ticks: [0, 0.5, 1, 1.5, 2]),
            y: PlotAxis(min: -1.25, max: 1.25, label: "电压和电流（各按自身峰值缩放）", ticks: [-1, 0, 1]),
            series: [
                PlotSeries(points: vPts, label: "电压，峰值 \(SIFormat.formatSI(vp, unit: "V"))", color: LabTheme.Trace.voltage),
                PlotSeries(points: iPts, label: "电流，峰值 \(amps)", color: LabTheme.Trace.current, dashed: true)
            ],
            markers: [
                PlotMarker(x: 1.25, y: 1, color: LabTheme.Trace.voltage),
                PlotMarker(x: 1.25 - lead / 360.0, y: iDrawn, color: LabTheme.Trace.current)
            ],
            height: 220
        )

        return LabCard(
            title: "电压和电流，谁先到波峰",
            hint: "换一种元件接到交流信号源上，对比两条曲线的波峰（圆点）谁在前。再拖频率，看电流大小和相位各自怎么变。",
            onReset: {
                kind = .c
                freq = 1000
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
                LabSegmented("接在信号源上的元件", selection: $kind, options: [
                    (.r, "电阻"),
                    (.c, "电容"),
                    (.l, "电感"),
                    (.rc, "RC 串联")
                ])
                LabSlider(label: "频率 f", value: $freq, min: 10, max: 1e6, unit: "Hz", log: true)
            }
            LabReadouts {
                LabReadout(
                    label: "阻抗大小 |Z|",
                    value: ohms(z),
                    sub: kind == .rc ? "√(R² + Xc²)" : (kind == .c ? "容抗 Xc" : (kind == .l ? "感抗 XL" : "电阻 R"))
                )
                LabReadout(
                    label: "电流峰值",
                    value: amps,
                    color: LabTheme.Trace.current,
                    sub: "1 V / |Z|"
                )
                LabReadout(
                    label: "相位",
                    value: phaseText,
                    sub: lead == 0 ? "波峰同时到" : (lead > 0 ? "电流的波峰先到" : "电流的波峰后到")
                )
            }
            LabNote(tone: nearShort ? .warn : .neutral, text: note)
        }
    }
}
