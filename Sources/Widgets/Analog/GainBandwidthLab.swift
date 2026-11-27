import SwiftUI

/// Gain–bandwidth trade-off of a non-inverting amplifier built on a one-pole op-amp:
/// A(f) = A0 / (1 + j·f/fp), fp = GBW / A0, closed loop = A / (1 + A/G).
/// Mirrors `ohmwork/src/widgets/analog/GainBandwidthLab.tsx`.
struct GainBandwidthLab: View {
    private static let a0: Double = 1e5 // open-loop gain at DC: 100 dB, typical for all three parts

    private enum Part: String, Hashable {
        case lm358 = "LM358"
        case tl072 = "TL072"
        case ne5532 = "NE5532"

        var gbw: Double {
            switch self {
            case .lm358: return 1e6
            case .tl072: return 3e6
            case .ne5532: return 10e6
            }
        }
    }

    @State private var gain: Double = 100
    @State private var part: Part = .lm358

    var body: some View {
        let gbw = part.gbw
        let fp = gbw / Self.a0
        let dc = Self.a0 / (1.0 + Self.a0 / gain) // a hair under the set gain, because A0 is finite
        let fc = fp * (1.0 + Self.a0 / gain)      // −3 dB point ≈ GBW / gain
        let openLoop: (Double) -> Double = { f in CircuitMath.dbV(Self.a0 / hypot(1.0, f / fp)) }
        let closedLoop: (Double) -> Double = { f in CircuitMath.dbV(dc / hypot(1.0, f / fc)) }
        let at20k = dc / hypot(1.0, 20e3 / fc)
        let audioOk = fc >= 20e3

        let note: String = audioOk
            ? "\(SIFormat.sig(gain)) × \(SIFormat.formatSI(fc, unit: "Hz")) ≈ \(SIFormat.formatSI(gbw, unit: "Hz"))：增益和带宽的乘积基本不变。带宽内增益是平的，过了带宽就沿着开环增益那条线往下掉。"
            : "带宽只剩 \(SIFormat.formatSI(fc, unit: "Hz"))，够不到 20 kHz：音频的高音到这里只被放大 \(SIFormat.sig(at20k)) 倍，而不是 \(SIFormat.sig(gain)) 倍。换一只 GBW 更高的运放，或者分成两级放大。"

        LabCard(
            title: "增益越高，带宽越窄",
            hint: "把增益往上拖，看平坦的那一段怎么变短；再换一只更快的运放。",
            onReset: {
                gain = 100
                part = .lm358
            }
        ) {
            LabStage {
                LabPlotView(
                    x: PlotAxis(min: 10, max: 1e8, label: "频率 (Hz)", log: true),
                    y: PlotAxis(min: -20, max: 120, label: "增益 (dB)", ticks: [-20, 0, 20, 40, 60, 80, 100, 120]),
                    series: [
                        PlotSeries(fn: openLoop, label: "运放自己的开环增益", color: LabTheme.Trace.ref, dashed: true),
                        PlotSeries(fn: closedLoop, label: "接成放大器后的增益", color: LabTheme.Trace.voltage),
                    ],
                    // the dot is the −3 dB point; its value is in the readout
                    markers: [PlotMarker(x: fc, y: CircuitMath.dbV(dc) - 3.0, color: LabTheme.Trace.voltage)],
                    lines: [PlotRefLine(x: 20e3, label: "20 kHz")],
                    height: 250
                )
            }

            LabControls {
                LabSlider(
                    label: "设定的增益",
                    value: $gain,
                    min: 1,
                    max: 1000,
                    format: { "\(SIFormat.sig($0)) 倍" },
                    log: true,
                    color: LabTheme.Trace.voltage
                )
                LabSegmented(
                    "运放型号",
                    selection: $part,
                    options: [
                        (.lm358, "LM358"),
                        (.tl072, "TL072"),
                        (.ne5532, "NE5532"),
                    ]
                )
            }

            LabReadouts {
                LabReadout(label: "增益带宽积 GBW", value: SIFormat.formatSI(gbw, unit: "Hz"), sub: part.rawValue)
                LabReadout(
                    label: "设定的增益",
                    value: "\(SIFormat.sig(gain)) 倍",
                    sub: "\(SIFormat.fixed(CircuitMath.dbV(gain), decimals: 1)) dB"
                )
                LabReadout(
                    label: "带宽（−3 dB）",
                    value: SIFormat.formatSI(fc, unit: "Hz"),
                    color: LabTheme.Trace.voltage,
                    sub: "≈ GBW ÷ 增益"
                )
                LabReadout(label: "20 kHz 处的实际增益", value: "\(SIFormat.sig(at20k)) 倍")
            }

            LabNote(tone: audioOk ? .neutral : .warn, text: note)
        }
    }
}
