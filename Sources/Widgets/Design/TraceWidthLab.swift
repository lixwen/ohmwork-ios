import SwiftUI

/// How wide a trace must be for a given current, and what it costs in resistance and voltage drop.
/// Mirrors `ohmwork/src/widgets/design/TraceWidthLab.tsx`.
struct TraceWidthLab: View {
    /*
     * IPC-2221 trace sizing:
     *   I = k · ΔT^0.44 · A^0.725      A in mil², k = 0.048 (outer layer) or 0.024 (inner layer)
     *   A = (I / (k · ΔT^0.44))^(1 / 0.725),   width = A / thickness,   1 oz copper = 1.378 mil ≈ 35 μm
     * Resistance of the trace: R = ρ · L / (w · t), ρ(copper) = 1.72e-8 Ω·m.
     */
    private static let milPerOz = 1.378
    private static let mPerOz = 35e-6
    private static let mmPerMil = 0.0254
    private static let rhoCu = 1.72e-8
    /// Narrowest trace a low-cost fab will make, in mm (order of magnitude). The resistance uses at least this width.
    private static let fabMin = 0.15
    /// The IPC-2221 charts stop around 400 mil.
    private static let chartMax: Double = 10

    private static let copper = LabTheme.catAmber
    private static let pxPerMm: CGFloat = 12
    private static let maxPx: CGFloat = 64

    private enum Oz: String, Hashable {
        case half = "0.5"
        case one = "1"
        case two = "2"

        var ounces: Double {
            switch self {
            case .half: return 0.5
            case .one: return 1.0
            case .two: return 2.0
            }
        }
    }

    private enum Layer: String, Hashable {
        case outer, inner
    }

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @State private var i: Double = 1
    @State private var dT: Double = 10
    @State private var oz: Oz = .one
    @State private var layer: Layer = .outer
    @State private var len: Double = 50

    private static func widthMm(i: Double, dT: Double, oz: Double, layer: Layer) -> Double {
        let k = layer == .inner ? 0.024 : 0.048
        let area = pow(i / (k * pow(dT, 0.44)), 1.0 / 0.725)
        return (area / (oz * milPerOz)) * mmPerMil
    }

    private static func fmtMm(_ w: Double) -> String {
        if w >= 10 { return SIFormat.sig(w, digits: 3) }
        if w >= 0.1 { return SIFormat.fixed(w, decimals: 2) }
        return SIFormat.sig(w, digits: 2)
    }

    var body: some View {
        let ounces = oz.ounces
        let need = Self.widthMm(i: i, dT: dT, oz: ounces, layer: layer)
        let needMil = need / Self.mmPerMil
        let used = max(need, Self.fabMin)
        let r = (Self.rhoCu * (len / 1000.0)) / ((used / 1000.0) * (ounces * Self.mPerOz))
        let drop = i * r
        let heat = i * i * r

        let px = CGFloat(CircuitMath.clamp(used * Double(Self.pxPerMm), min: 1.5, max: Double(Self.maxPx)))
        let tooWide = used * Double(Self.pxPerMm) > Double(Self.maxPx)

        let layerName = layer == .inner ? "内层" : "外层"
        let (tone, note) = buildNote(need: need, needMil: needMil, drop: drop, layerName: layerName)

        let schematic = SchematicCanvas(width: 300, height: 150) {
            SchematicElement.box(
                x: 10, y: 10, w: 280, h: 130,
                cornerRadius: 6,
                fill: LabTheme.catGreen.opacity(0.14),
                stroke: LabTheme.border,
                lineWidth: 1.5
            )
            // Trace rectangle (exact butt-capped width px centred on y = 66)
            SchematicElement.box(
                x: 46, y: 66 - px / 2, w: 208, h: px,
                cornerRadius: 0,
                fill: Self.copper,
                stroke: nil
            )
            SchematicElement.circleShape(x: 46, y: 66, r: 8, fill: Self.copper, stroke: nil)
            SchematicElement.circleShape(x: 254, y: 66, r: 8, fill: Self.copper, stroke: nil)
            SchematicElement.circleShape(x: 46, y: 66, r: 3, fill: LabTheme.background, stroke: nil)
            SchematicElement.circleShape(x: 254, y: 66, r: 3, fill: LabTheme.background, stroke: nil)
            SchematicElement.wire(
                points: [CGPoint(x: 46, y: 66), CGPoint(x: 254, y: 66)],
                current: i,
                scale: 10,
                color: .clear
            )
            SchematicElement.label(
                x: 150,
                y: 66 - px / 2 - 8,
                text: "线宽 \(Self.fmtMm(used)) mm\(tooWide ? "（图上画不下）" : "")"
            )
            // 0603 resistor at the same scale
            SchematicElement.box(
                x: 40, y: 112, w: 19.2, h: 9.6,
                cornerRadius: 0,
                fill: LabTheme.background,
                stroke: LabTheme.foreground,
                lineWidth: 1
            )
            SchematicElement.box(x: 40, y: 112, w: 4.5, h: 9.6, cornerRadius: 0, fill: LabTheme.mutedForeground, stroke: nil)
            SchematicElement.box(x: 54.7, y: 112, w: 4.5, h: 9.6, cornerRadius: 0, fill: LabTheme.mutedForeground, stroke: nil)
            SchematicElement.label(x: 66, y: 121, text: "0603 电阻，同一比例", anchor: .start, muted: true)

            // 5 mm scale bar
            SchematicElement.customPath(
                path: {
                    var p = Path()
                    p.move(to: CGPoint(x: 220, y: 117)); p.addLine(to: CGPoint(x: 280, y: 117))
                    p.move(to: CGPoint(x: 220, y: 113)); p.addLine(to: CGPoint(x: 220, y: 121))
                    p.move(to: CGPoint(x: 280, y: 113)); p.addLine(to: CGPoint(x: 280, y: 121))
                    return p
                }(),
                stroke: LabTheme.mutedForeground,
                lineWidth: 1.25
            )
            SchematicElement.label(x: 250, y: 134, text: "5 mm", muted: true)
        }
        .accessibilityLabel("一条 \(Self.fmtMm(used)) mm 宽的走线，旁边按同一比例画了一只 0603 电阻")

        let plot = LabPlotView(
            x: PlotAxis(min: 0, max: 10, label: "电流 (A)"),
            y: PlotAxis(min: 0, max: Self.chartMax, label: "所需线宽 (mm)"),
            series: [
                PlotSeries(
                    fn: { a in Self.widthMm(i: a, dT: dT, oz: ounces, layer: .outer) },
                    label: "外层",
                    color: LabTheme.Trace.current
                ),
                PlotSeries(
                    fn: { a in Self.widthMm(i: a, dT: dT, oz: ounces, layer: .inner) },
                    label: "内层",
                    color: LabTheme.Trace.second,
                    dashed: true
                ),
            ],
            markers: [
                PlotMarker(
                    x: i,
                    y: min(need, Self.chartMax),
                    label: "\(Self.fmtMm(need)) mm",
                    color: layer == .inner ? LabTheme.Trace.second : LabTheme.Trace.current
                )
            ],
            height: 200
        )

        return LabCard(
            title: "走线宽度计算器",
            hint: "调电流、铜厚和允许温升，看走线要画多宽；再拉长走线，看电阻和压降。",
            onReset: {
                i = 1
                dT = 10
                oz = .one
                layer = .outer
                len = 50
            }
        ) {
            LabStage {
                if horizontalSizeClass == .regular {
                    HStack(alignment: .center, spacing: 24) {
                        schematic
                            .frame(maxWidth: 320)
                        plot
                    }
                } else {
                    VStack(spacing: 16) {
                        schematic
                        plot
                    }
                }
            }

            LabControls {
                LabSlider(label: "电流", value: $i, min: 0.1, max: 10, step: 0.1, unit: "A", color: LabTheme.Trace.current)
                LabSlider(label: "允许温升", value: $dT, min: 10, max: 60, step: 5, unit: "°C")
                LabSlider(label: "走线长度", value: $len, min: 5, max: 200, step: 5, format: { "\(Int($0)) mm" })
                LabSegmented(
                    "铜厚",
                    selection: $oz,
                    options: [
                        (.half, "0.5 oz"),
                        (.one, "1 oz"),
                        (.two, "2 oz"),
                    ]
                )
                LabSegmented(
                    "走线在哪一层",
                    selection: $layer,
                    options: [
                        (.outer, "外层"),
                        (.inner, "内层"),
                    ]
                )
            }

            LabReadouts {
                LabReadout(
                    label: "所需最小线宽",
                    value: "\(Self.fmtMm(need)) mm",
                    sub: "\(SIFormat.sig(needMil, digits: 3)) mil"
                )
                LabReadout(
                    label: "走线电阻",
                    value: SIFormat.formatSI(r, unit: "Ω"),
                    sub: "按 \(Self.fmtMm(used)) mm 宽、\(Int(len)) mm 长"
                )
                LabReadout(
                    label: "压降",
                    value: SIFormat.formatSI(drop, unit: "V"),
                    color: LabTheme.Trace.voltage,
                    sub: "发热 \(SIFormat.formatSI(heat, unit: "W"))"
                )
            }

            LabNote(tone: tone, text: note)
        }
    }

    private func buildNote(need: Double, needMil: Double, drop: Double, layerName: String) -> (LabNoteTone, String) {
        if need > Self.chartMax {
            return (
                .bad,
                "算出来要 \(Self.fmtMm(need)) mm 宽，已经超出 IPC-2221 图表覆盖的范围（大约 10 mm 以内），这个数只能当参考。这么大的电流不该靠一根走线：用大面积铺铜、加厚铜箔，或者把它放到外层。"
            )
        }
        if need > 3 {
            return (
                .warn,
                "要 \(Self.fmtMm(need)) mm 宽。这么宽的线通常直接画成一块铺铜。加厚铜箔、换到外层、放宽允许的温升，都能让它窄下来。"
            )
        }
        if drop > 0.1 {
            return (
                .warn,
                "温升没问题，但这 \(Int(len)) mm 长的线上要掉 \(SIFormat.formatSI(drop, unit: "V"))。供电线不能只看温升，还要看压降：加宽，或者把线缩短。"
            )
        }
        if need < Self.fabMin {
            return (
                .neutral,
                "按温升算只要 \(Self.fmtMm(need)) mm，比工厂能做的最细的线（约 0.1–0.15 mm）还细。这种小电流的线，照常用的 0.2–0.25 mm 画就行。下面的电阻是按 \(Self.fabMin) mm 算的。"
            )
        }
        let tail = layer == .inner
            ? "内层被板材包着，散热差，同样的电流要比外层宽得多。"
            : "实际画的时候再留些余量。"
        return (
            .neutral,
            "\(SIFormat.formatSI(i, unit: "A")) 的电流、允许温升 \(Int(dT))°C，\(layerName)走线至少要 \(Self.fmtMm(need)) mm（\(SIFormat.sig(needMil, digits: 3)) mil）宽。\(tail)"
        )
    }
}
