import SwiftUI

/// Sampling and quantising a sine: the sample rate sets how wide the steps are,
/// the resolution how tall. Push the input past half the sample rate and the
/// samples trace out a slower sine that was never there.
/// Mirrors `ohmwork/src/widgets/digital/AdcLab.tsx`.
struct AdcLab: View {
    private static let vref: Double = 3.3
    /// The input: a sine centred in the ADC's range, 0.15 V ... 3.15 V.
    private static let offset: Double = 1.65
    private static let amplitude: Double = 1.5
    /// Time on screen, seconds. Fixed, so a faster signal simply shows more cycles.
    private static let span: Double = 0.01

    @State private var bits: Double = 4
    @State private var fs: Double = 4000
    @State private var fin: Double = 300

    private func vin(_ t: Double) -> Double {
        Self.offset + Self.amplitude * sin(CircuitMath.tau * fin * t)
    }

    private func buildModel(levels: Int, lsb: Double, fAlias: Double) -> (
        input: [(Double, Double)],
        held: [(Double, Double)],
        dots: [PlotMarker],
        alias: [(Double, Double)],
        rungs: [PlotRefLine]
    ) {
        let ms: (Double) -> Double = { $0 * 1000.0 }
        let quantise: (Double) -> Double = { v in
            CircuitMath.clamp((v / lsb).rounded(), min: 0, max: Double(levels - 1)) * lsb
        }

        let input: [(Double, Double)] = (0...800).map { i in
            let t = (Self.span * Double(i)) / 800.0
            return (ms(t), vin(t))
        }

        let count = Int(floor(Self.span * fs + 1e-9))
        let instants = (0...count).map { Double($0) / fs }
        var held: [(Double, Double)] = instants.map { t in (ms(t), quantise(vin(t))) }
        if let last = held.last {
            held.append((ms(Self.span), last.1))
        }

        let dots: [PlotMarker] = instants.count <= 21
            ? instants.map { t in PlotMarker(x: ms(t), y: vin(t), color: LabTheme.Trace.second) }
            : []

        let alias: [(Double, Double)] = (0...200).map { i in
            let t = (Self.span * Double(i)) / 200.0
            return (ms(t), Self.offset + Self.amplitude * sin(CircuitMath.tau * fAlias * t))
        }

        let bitCount = Int(bits.rounded())
        let rungs: [PlotRefLine] = bitCount <= 4
            ? (1..<levels).map { k in PlotRefLine(y: Double(k) * lsb, color: LabTheme.border) }
            : []

        return (input, held, dots, alias, rungs)
    }

    var body: some View {
        let bitCount = Int(bits.rounded())
        let levels = 1 << bitCount
        let lsb = Self.vref / Double(levels)
        let lsbText = "\(SIFormat.sig(lsb * 1000.0, digits: 3)) mV"
        let nyquist = fs / 2.0
        let perCycle = fs / fin
        let aliasing = fin >= nyquist
        let fAlias = fin - (fin / fs).rounded() * fs

        let model = buildModel(levels: levels, lsb: lsb, fAlias: fAlias)

        var series: [PlotSeries] = [
            PlotSeries(points: model.input, label: "模拟输入", color: LabTheme.Trace.voltage, width: 1.25),
            PlotSeries(points: model.held, label: "ADC 读数（\(bitCount) 位）", color: LabTheme.Trace.second, step: true),
        ]
        if aliasing {
            series.append(PlotSeries(points: model.alias, label: "采样点连起来像这样（混叠）", color: LabTheme.Trace.third, dashed: true))
        }

        let noteTone: LabNoteTone = aliasing ? .bad : (perCycle < 5 ? .warn : .neutral)
        let noteText: String
        if aliasing {
            if abs(fAlias) < 1e-9 {
                noteText = "输入 \(SIFormat.formatSI(fin, unit: "Hz")) 正好是采样率的整数倍：每次都采在波形的同一个位置，读数连成一条直线，看起来像直流。这是混叠最极端的样子。"
            } else {
                noteText = "输入 \(SIFormat.formatSI(fin, unit: "Hz")) 不低于奈奎斯特频率 \(SIFormat.formatSI(nyquist, unit: "Hz"))：采样点连起来像一个 \(SIFormat.formatSI(abs(fAlias), unit: "Hz")) 的信号（虚线）。这就是混叠，采完之后再也分不出真假。"
            }
        } else if perCycle < 5 {
            noteText = "每个周期只采到 \(SIFormat.sig(perCycle, digits: 2)) 个点：频率还认得出，波形已经走样。实际设计里，采样率通常取信号最高频率的 5–10 倍。"
        } else {
            noteText = "每个周期采 \(SIFormat.sig(perCycle, digits: 3)) 个点，每级台阶 \(lsbText)。采样率决定台阶有多窄，位数决定台阶有多矮。"
        }

        return LabCard(
            title: "采样与量化",
            hint: "细线是真实的模拟输入，阶梯是 ADC 读到的数。减少位数、降低采样率，再把输入频率推过采样率的一半。",
            onReset: {
                bits = 4
                fs = 4000
                fin = 300
            }
        ) {
            LabStage {
                LabPlotView(
                    x: PlotAxis(min: 0, max: Self.span * 1000.0, label: "时间 (ms)"),
                    y: PlotAxis(min: 0, max: Self.vref, label: "电压 (V)", ticks: [0, 1, 2, 3]),
                    series: series,
                    markers: model.dots,
                    lines: model.rungs,
                    height: 260
                )
                .accessibilityLabel("模拟输入的正弦波，和 ADC 采样保持、量化之后的阶梯波")
            }

            LabControls {
                LabSlider(
                    label: "分辨率",
                    value: $bits,
                    min: 2,
                    max: 12,
                    step: 1,
                    format: { "\(Int($0.rounded())) 位" }
                )
                LabSlider(
                    label: "采样率",
                    value: $fs,
                    min: 500,
                    max: 20000,
                    unit: "Hz",
                    log: true,
                    color: LabTheme.Trace.second
                )
                LabSlider(
                    label: "输入信号频率",
                    value: $fin,
                    min: 100,
                    max: 3000,
                    unit: "Hz",
                    log: true,
                    color: LabTheme.Trace.voltage
                )
            }

            LabReadouts {
                LabReadout(label: "台阶数", value: "\(levels)", sub: "2 的 \(bitCount) 次方")
                LabReadout(label: "每级台阶（LSB）", value: lsbText, sub: "\(SIFormat.sig(Self.vref)) V / \(levels)")
                LabReadout(label: "奈奎斯特频率", value: SIFormat.formatSI(nyquist, unit: "Hz"), sub: "采样率的一半")
                LabReadout(label: "每个周期采样", value: "\(SIFormat.sig(perCycle, digits: 3)) 点")
            }

            LabNote(tone: noteTone, text: noteText)
        }
    }
}
