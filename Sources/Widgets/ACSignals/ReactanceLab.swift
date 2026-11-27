import SwiftUI

/// Reactance of one capacitor and one inductor across frequency, on log-log axes, next to a resistor that doesn't care.
struct ReactanceLab: View {
    @State private var freq: Double = 1000
    @State private var cap: Double = 100e-9
    @State private var ind: Double = 10e-3

    private let rRef: Double = 1000
    private let yMin: Double = 0.1
    private let yMax: Double = 1e7

    private func ohms(_ v: Double) -> String {
        SIFormat.formatSI(v, unit: "Ω")
    }

    private func many(_ x: Double) -> String {
        if x >= 1e8 {
            return "\(SIFormat.sig(x / 1e8, digits: 2)) 亿倍"
        } else if x >= 1e4 {
            return "\(SIFormat.sig(x / 1e4, digits: 2)) 万倍"
        } else {
            return "\(SIFormat.sig(x, digits: 2)) 倍"
        }
    }

    var body: some View {
        let xcFn: (Double) -> Double = { f in 1.0 / (CircuitMath.tau * f * cap) }
        let xlFn: (Double) -> Double = { f in CircuitMath.tau * f * ind }
        let xcNow = xcFn(freq)
        let xlNow = xlFn(freq)
        let ratio = xcNow / xlNow

        let hz = SIFormat.formatSI(freq, unit: "Hz")
        let note: String
        if ratio >= 100 {
            note = "\(hz) 对这两只元件算低频：容抗 \(ohms(xcNow))，是感抗 \(ohms(xlNow)) 的 \(many(ratio))。这个频率的信号容易穿过电感，难以穿过电容。"
        } else if ratio <= 0.01 {
            note = "\(hz) 对这两只元件算高频：感抗 \(ohms(xlNow))，是容抗 \(ohms(xcNow)) 的 \(many(1.0 / ratio))。这个频率的信号容易穿过电容，难以穿过电感。"
        } else {
            note = "\(hz) 时两者的电抗相差不到 100 倍（容抗 \(ohms(xcNow))，感抗 \(ohms(xlNow))）。两条线相交的那个频率，是第 4 课要讲的谐振频率。"
        }

        return LabCard(
            title: "容抗和感抗随频率怎么变",
            hint: "拖动频率，看圆点沿两条线移动；再换电容和电感的大小，看整条线上下平移。两个坐标轴都是对数刻度。",
            onReset: {
                freq = 1000
                cap = 100e-9
                ind = 10e-3
            }
        ) {
            LabStage {
                LabPlotView(
                    x: PlotAxis(min: 10, max: 1e6, label: "频率 (Hz)", log: true),
                    y: PlotAxis(min: yMin, max: yMax, label: "电抗 (Ω)", log: true),
                    series: [
                        PlotSeries(fn: xcFn, label: "容抗 Xc", color: LabTheme.Trace.second),
                        PlotSeries(fn: xlFn, label: "感抗 XL", color: LabTheme.Trace.third),
                        PlotSeries(fn: { _ in rRef }, label: "1 kΩ 电阻（对比）", color: LabTheme.Trace.ref, dashed: true, width: 1.5)
                    ],
                    markers: [
                        PlotMarker(x: freq, y: CircuitMath.clamp(xcNow, min: yMin, max: yMax), color: LabTheme.Trace.second),
                        PlotMarker(x: freq, y: CircuitMath.clamp(xlNow, min: yMin, max: yMax), color: LabTheme.Trace.third)
                    ],
                    lines: [
                        PlotRefLine(x: freq, label: hz)
                    ],
                    height: 270
                )
            }
            LabControls {
                LabSlider(label: "频率 f", value: $freq, min: 10, max: 1e6, unit: "Hz", log: true)
                LabSlider(label: "电容 C", value: $cap, min: 1e-9, max: 10e-6, unit: "F", log: true, snap: .e12, color: LabTheme.Trace.second)
                LabSlider(label: "电感 L", value: $ind, min: 100e-6, max: 100e-3, unit: "H", log: true, snap: .e12, color: LabTheme.Trace.third)
            }
            LabReadouts {
                LabReadout(label: "容抗 Xc", value: ohms(xcNow), color: LabTheme.Trace.second, sub: "1/(2πfC)")
                LabReadout(label: "感抗 XL", value: ohms(xlNow), color: LabTheme.Trace.third, sub: "2πfL")
                LabReadout(label: "对比：电阻", value: ohms(rRef), color: LabTheme.Trace.ref, sub: "和频率无关")
            }
            LabNote(text: note)
        }
    }
}
