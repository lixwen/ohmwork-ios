import SwiftUI

/// Static figure: how much heat the teaching LDO (OW1117-3.3, θJA = 90 °C/W) may dissipate
/// at each ambient temperature, P = (TJ − TA) / θJA, for TJ = 125 °C (recommended) and 150 °C (absolute maximum).
/// Mirrors `ohmwork/src/widgets/schematics/DeratingFigure.tsx`.
struct DeratingFigure: View {
    private static let theta: Double = 90

    private static func allowed(tjMax: Double) -> (Double) -> Double {
        { ta in max(0.0, (tjMax - ta) / theta) }
    }

    var body: some View {
        LabPlotView(
            x: PlotAxis(min: -40, max: 150, label: "环境温度 TA (°C)"),
            y: PlotAxis(min: 0, max: 2.2, label: "允许的发热 (W)"),
            series: [
                PlotSeries(fn: Self.allowed(tjMax: 125), label: "结温不超过 125 °C（推荐）", color: LabTheme.Trace.power),
                PlotSeries(fn: Self.allowed(tjMax: 150), label: "结温不超过 150 °C（极限）", color: LabTheme.Trace.ref, dashed: true),
            ],
            markers: [
                PlotMarker(x: 40, y: Self.allowed(tjMax: 125)(40), label: "40 °C 时约 0.94 W", color: LabTheme.Trace.power)
            ],
            height: 220
        )
        .padding(12)
        .background(LabTheme.sunken)
        .clipShape(RoundedRectangle(cornerRadius: LabTheme.cornerRadius))
        .overlay(
            RoundedRectangle(cornerRadius: LabTheme.cornerRadius)
                .stroke(LabTheme.border, lineWidth: 1)
        )
        .accessibilityLabel("降额曲线：环境温度越高，稳压器允许的发热越小，按推荐结温 125 °C 计，25 °C 时约 1.1 W，125 °C 时降到 0")
    }
}
