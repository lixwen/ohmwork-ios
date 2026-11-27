import SwiftUI

/// Two or three resistors on a 6 V battery, wired in series or in parallel.
struct SeriesParallelLab: View {
    private enum Mode: String, Hashable {
        case series, parallel
    }

    private struct PartSpec {
        let name: String
        let r: Double
        let v: Double
        let i: Double
    }

    private static let sourceV: Double = 6
    private static let flowScale: Double = 0.006
    private static let names = ["R1", "R2", "R3"]

    @State private var mode: Mode = .series
    @State private var three: Bool = true
    @State private var r1: Double = 1000
    @State private var r2: Double = 2000
    @State private var r3: Double = 3000

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    var body: some View {
        let isSeries = mode == .series
        let rs = three ? [r1, r2, r3] : [r1, r2]
        let req = isSeries ? rs.reduce(0, +) : CircuitMath.parallel(rs)
        let total = Self.sourceV / req
        let parts = rs.enumerated().map { k, rVal in
            PartSpec(
                name: Self.names[k],
                r: rVal,
                v: isSeries ? total * rVal : Self.sourceV,
                i: isSeries ? total : Self.sourceV / rVal
            )
        }
        let p1 = parts[0]
        let p2 = parts[1]
        let i3 = parts.count > 2 ? parts[2].i : 0

        let count = three ? "三" : "两"
        let note = buildNote(isSeries: isSeries, count: count, parts: parts, req: req, total: total)

        LabCard(
            title: "串联与并联实验台",
            hint: "切换接法，再拖动阻值。蓝点越快电流越大，橙色数字是每只电阻两端的电压。",
            onReset: {
                mode = .series
                three = true
                r1 = 1000
                r2 = 2000
                r3 = 3000
            }
        ) {
            LabStage {
                let schematic = Group {
                    if isSeries {
                        seriesSchematic(parts: parts, total: total, count: count)
                    } else {
                        parallelSchematic(parts: parts, p1: p1, p2: p2, i3: i3, total: total, count: count)
                    }
                }
                let bars = shareBarsView(isSeries: isSeries, parts: parts, total: total)

                if horizontalSizeClass == .regular {
                    HStack(alignment: .center, spacing: 20) {
                        schematic
                            .frame(width: 340)
                        bars
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                } else {
                    VStack(alignment: .leading, spacing: 14) {
                        schematic
                        bars
                    }
                }
            }

            LabControls {
                LabSegmented(
                    "接法",
                    selection: $mode,
                    options: [
                        (.series, "串联"),
                        (.parallel, "并联"),
                    ]
                )
                LabToggle(label: "接入第三只电阻 R3", isOn: $three)
                LabSlider(label: "电阻 R1", value: $r1, min: 100, max: 10000, unit: "Ω", log: true, snap: .e24)
                LabSlider(label: "电阻 R2", value: $r2, min: 100, max: 10000, unit: "Ω", log: true, snap: .e24)
                LabSlider(label: "电阻 R3", value: $r3, min: 100, max: 10000, unit: "Ω", log: true, snap: .e24, disabled: !three)
            }

            LabReadouts {
                LabReadout(label: "电源电压", value: SIFormat.formatSI(Self.sourceV, unit: "V"), color: LabTheme.Trace.voltage)
                LabReadout(
                    label: isSeries ? "等效电阻 = 各电阻相加" : "等效电阻 = 倒数相加再取倒数",
                    value: SIFormat.formatSI(req, unit: "Ω")
                )
                LabReadout(label: "总电流 = 电压 ÷ 等效电阻", value: SIFormat.formatSI(total, unit: "A"), color: LabTheme.Trace.current)
            }

            LabNote(text: note)
        }
    }

    private func seriesSchematic(parts: [PartSpec], total: Double, count: String) -> some View {
        SchematicCanvas(width: 340, height: 190) {
            SchematicElement.wire(
                points: [CGPoint(x: 30, y: 80), CGPoint(x: 30, y: 50), CGPoint(x: 70, y: 50)],
                current: total,
                scale: Self.flowScale
            )
            SchematicElement.wire(
                points: [CGPoint(x: 130, y: 50), CGPoint(x: 160, y: 50)],
                current: total,
                scale: Self.flowScale
            )
            if three {
                SchematicElement.wire(
                    points: [CGPoint(x: 220, y: 50), CGPoint(x: 250, y: 50)],
                    current: total,
                    scale: Self.flowScale
                )
                SchematicElement.wire(
                    points: [CGPoint(x: 310, y: 50), CGPoint(x: 320, y: 50), CGPoint(x: 320, y: 170), CGPoint(x: 30, y: 170), CGPoint(x: 30, y: 140)],
                    current: total,
                    scale: Self.flowScale
                )
            } else {
                SchematicElement.wire(
                    points: [CGPoint(x: 220, y: 50), CGPoint(x: 320, y: 50), CGPoint(x: 320, y: 170), CGPoint(x: 30, y: 170), CGPoint(x: 30, y: 140)],
                    current: total,
                    scale: Self.flowScale
                )
            }
            SchematicElement.battery(x: 30, y: 110, rot: .r90, value: "6 V")
            for (k, p) in parts.enumerated() {
                let cx = 100.0 + CGFloat(k) * 90.0
                SchematicElement.resistor(x: cx, y: 50, label: p.name, value: SIFormat.formatSI(p.r, unit: "Ω"))
                SchematicElement.label(x: cx, y: 75, text: SIFormat.formatSI(p.v, unit: "V"), color: LabTheme.Trace.voltage)
                SchematicElement.label(x: cx, y: 90, text: SIFormat.formatSI(p.i, unit: "A"), color: LabTheme.Trace.current)
            }
            SchematicElement.label(x: 175, y: 157, text: "回路电流 I = \(SIFormat.formatSI(total, unit: "A"))", color: LabTheme.Trace.current)
        }
        .accessibilityLabel("\(count)只电阻串联后接在 6 V 电池上")
    }

    private func parallelSchematic(parts: [PartSpec], p1: PartSpec, p2: PartSpec, i3: Double, total: Double, count: String) -> some View {
        SchematicCanvas(width: 340, height: 190) {
            SchematicElement.label(x: 65, y: 38, text: "I = \(SIFormat.formatSI(total, unit: "A"))", color: LabTheme.Trace.current)
            SchematicElement.wire(
                points: [CGPoint(x: 30, y: 80), CGPoint(x: 30, y: 50), CGPoint(x: 100, y: 50)],
                current: total,
                scale: Self.flowScale
            )
            SchematicElement.wire(
                points: [CGPoint(x: 100, y: 50), CGPoint(x: 100, y: 80)],
                current: p1.i,
                scale: Self.flowScale
            )
            SchematicElement.wire(
                points: [CGPoint(x: 100, y: 140), CGPoint(x: 100, y: 170)],
                current: p1.i,
                scale: Self.flowScale
            )
            if three {
                SchematicElement.wire(
                    points: [CGPoint(x: 100, y: 50), CGPoint(x: 180, y: 50)],
                    current: p2.i + i3,
                    scale: Self.flowScale
                )
                SchematicElement.wire(
                    points: [CGPoint(x: 180, y: 50), CGPoint(x: 180, y: 80)],
                    current: p2.i,
                    scale: Self.flowScale
                )
                SchematicElement.wire(
                    points: [CGPoint(x: 180, y: 140), CGPoint(x: 180, y: 170)],
                    current: p2.i,
                    scale: Self.flowScale
                )
                SchematicElement.wire(
                    points: [CGPoint(x: 180, y: 50), CGPoint(x: 260, y: 50), CGPoint(x: 260, y: 80)],
                    current: i3,
                    scale: Self.flowScale
                )
                SchematicElement.wire(
                    points: [CGPoint(x: 260, y: 140), CGPoint(x: 260, y: 170), CGPoint(x: 180, y: 170)],
                    current: i3,
                    scale: Self.flowScale
                )
                SchematicElement.wire(
                    points: [CGPoint(x: 180, y: 170), CGPoint(x: 100, y: 170)],
                    current: p2.i + i3,
                    scale: Self.flowScale
                )
                SchematicElement.junction(x: 180, y: 50)
                SchematicElement.junction(x: 180, y: 170)
            } else {
                SchematicElement.wire(
                    points: [CGPoint(x: 100, y: 50), CGPoint(x: 180, y: 50), CGPoint(x: 180, y: 80)],
                    current: p2.i,
                    scale: Self.flowScale
                )
                SchematicElement.wire(
                    points: [CGPoint(x: 180, y: 140), CGPoint(x: 180, y: 170), CGPoint(x: 100, y: 170)],
                    current: p2.i,
                    scale: Self.flowScale
                )
            }
            SchematicElement.wire(
                points: [CGPoint(x: 100, y: 170), CGPoint(x: 30, y: 170), CGPoint(x: 30, y: 140)],
                current: total,
                scale: Self.flowScale
            )
            SchematicElement.junction(x: 100, y: 50)
            SchematicElement.junction(x: 100, y: 170)
            SchematicElement.battery(x: 30, y: 110, rot: .r90, value: "6 V")
            for (k, p) in parts.enumerated() {
                let bx = 100.0 + CGFloat(k) * 80.0
                let lx = 114.0 + CGFloat(k) * 80.0
                SchematicElement.resistor(x: bx, y: 110, rot: .r90)
                SchematicElement.label(x: lx, y: 92, text: p.name, anchor: .start)
                SchematicElement.label(x: lx, y: 107, text: SIFormat.formatSI(p.r, unit: "Ω"), anchor: .start, muted: true)
                SchematicElement.label(x: lx, y: 122, text: SIFormat.formatSI(p.v, unit: "V"), anchor: .start, color: LabTheme.Trace.voltage)
                SchematicElement.label(x: lx, y: 137, text: SIFormat.formatSI(p.i, unit: "A"), anchor: .start, color: LabTheme.Trace.current)
            }
        }
        .accessibilityLabel("\(count)只电阻并联后接在 6 V 电池上")
    }

    private func shareBarsView(isSeries: Bool, parts: [PartSpec], total: Double) -> some View {
        let barColor = isSeries ? LabTheme.Trace.voltage : LabTheme.Trace.current
        return VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(isSeries ? "电源的 6 V 怎么分" : "总电流 \(SIFormat.formatSI(total, unit: "A")) 怎么分")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(LabTheme.foreground)
                Text(isSeries ? "阻值越大，分到的电压越多。" : "阻值越小，分到的电流越多。")
                    .font(.caption)
                    .foregroundStyle(LabTheme.mutedForeground)
            }

            VStack(spacing: 10) {
                ForEach(parts, id: \.name) { p in
                    let share = isSeries ? p.v / Self.sourceV : p.i / total
                    let valueText = isSeries ? SIFormat.formatSI(p.v, unit: "V") : SIFormat.formatSI(p.i, unit: "A")
                    HStack(spacing: 8) {
                        Text(p.name)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(LabTheme.foreground)
                            .frame(width: 26, alignment: .leading)

                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule()
                                    .fill(LabTheme.muted)
                                Capsule()
                                    .fill(barColor)
                                    .frame(width: max(0, geo.size.width * CGFloat(CircuitMath.clamp(share, min: 0, max: 1))))
                            }
                        }
                        .frame(height: 8)

                        Text("\(valueText) · \(SIFormat.percent(share))")
                            .font(.subheadline.monospacedDigit())
                            .foregroundStyle(LabTheme.mutedForeground)
                            .frame(minWidth: 100, alignment: .trailing)
                    }
                }
            }
        }
    }

    private func buildNote(isSeries: Bool, count: String, parts: [PartSpec], req: Double, total: Double) -> String {
        let biggest = parts.max(by: { $0.r < $1.r }) ?? parts[0]
        let smallest = parts.min(by: { $0.r < $1.r }) ?? parts[0]
        let allEqual = biggest.r == smallest.r
        let sumText = "\(parts.map { SIFormat.formatSI($0.r, unit: "Ω") }.joined(separator: " + ")) = \(SIFormat.formatSI(req, unit: "Ω"))"

        if isSeries {
            if allEqual {
                return "串联：同一股 \(SIFormat.formatSI(total, unit: "A")) 的电流依次流过每只电阻。\(count)只电阻一样大，6 V 被平分，每只 \(SIFormat.formatSI(parts[0].v, unit: "V"))。等效电阻 \(sumText)。"
            }
            return "串联：同一股 \(SIFormat.formatSI(total, unit: "A")) 的电流依次流过每只电阻。\(biggest.name) 最大，分到的电压最多（\(SIFormat.formatSI(biggest.v, unit: "V"))）。等效电阻 \(sumText)。"
        } else {
            if allEqual {
                return "并联：每只电阻两端都是 6 V。\(count)只相同的电阻并联，电流平分，等效电阻 \(SIFormat.formatSI(req, unit: "Ω")) 正好是单只的\(three ? "三分之一" : "一半")。"
            }
            return "并联：每只电阻两端都是 6 V。\(smallest.name) 最小，流过的电流最大（\(SIFormat.formatSI(smallest.i, unit: "A"))）。等效电阻 \(SIFormat.formatSI(req, unit: "Ω"))，比最小的 \(smallest.name)（\(SIFormat.formatSI(smallest.r, unit: "Ω"))）还小。"
        }
    }
}
