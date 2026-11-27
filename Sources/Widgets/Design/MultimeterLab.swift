import SwiftUI

/// The three basic multimeter measurements, each with its correct hook-up and the meter's own loading.
/// Mirrors `ohmwork/src/widgets/design/MultimeterLab.tsx`.
struct MultimeterLab: View {
    private static let vb: Double = 9
    private static let rVoltmeter: Double = 10e6
    private static let rAmmeter: Double = 10
    private static let red = LabTheme.catRed
    private static let black = LabTheme.foreground

    private enum Mode: String, Hashable {
        case v, a, ohm
    }

    @State private var mode: Mode = .v
    @State private var on: Bool = true
    @State private var r1: Double = 1000

    private static func errorText(_ err: Double) -> String {
        abs(err) < 0.0005 ? "不到 0.1%" : "\(SIFormat.fixed(err * 100, decimals: 1))%"
    }

    var body: some View {
        let r2 = 2 * r1
        let r2Loaded = CircuitMath.parallel(r2, Self.rVoltmeter)
        // loop current with the meter connected
        let i: Double = {
            guard on else { return 0 }
            switch mode {
            case .v: return Self.vb / (r1 + r2Loaded)
            case .a: return Self.vb / (r1 + r2 + Self.rAmmeter)
            case .ohm: return Self.vb / (r1 + r2)
            }
        }()
        let ideal = on ? Self.vb / (r1 + r2) : 0
        let reading: Double = {
            switch mode {
            case .v: return i * r2Loaded
            case .a: return i
            case .ohm: return r2
            }
        }()
        let truth: Double = {
            switch mode {
            case .v: return ideal * r2
            case .a: return ideal
            case .ohm: return r2
            }
        }()
        let invalid = mode == .ohm && on
        let err = truth > 0 ? (reading - truth) / truth : 0
        let unit = mode == .v ? "V" : (mode == .a ? "A" : "Ω")
        let shown = invalid ? "无效" : SIFormat.formatSI(reading, unit: unit)
        let modeName = mode == .v ? "直流电压档" : (mode == .a ? "直流电流档" : "电阻档")
        // currents span five decades as R1 moves: map them to a visible dot speed on a log scale
        let flow = i > 0 ? CircuitMath.clamp((log10(i) + 7) / 5.5, min: 0.05, max: 1.2) : 0

        let (tone, note) = buildNote(r2: r2, r2Loaded: r2Loaded, truth: truth, err: err)

        return LabCard(
            title: "万用表的三种接法",
            hint: "切换测电压、电流、电阻，看表笔该接在哪儿。再把 R1 调到兆欧级，看表自己对读数的影响。",
            onReset: {
                mode = .v
                on = true
                r1 = 1000
            }
        ) {
            LabStage {
                SchematicCanvas(width: 340, height: 196) {
                    SchematicElement.wire(points: [CGPoint(x: 36, y: 85), CGPoint(x: 36, y: 50), CGPoint(x: 50, y: 50)], current: flow, scale: 1)
                    SchematicElement.wire(points: [CGPoint(x: 110, y: 50), CGPoint(x: 120, y: 50)], current: flow, scale: 1)

                    if mode == .a {
                        SchematicElement.wire(points: [CGPoint(x: 180, y: 50), CGPoint(x: 190, y: 50)], current: flow, scale: 1)
                        SchematicElement.wire(points: [CGPoint(x: 210, y: 70), CGPoint(x: 210, y: 85)], current: flow, scale: 1)
                        SchematicElement.wire(
                            points: [CGPoint(x: 190, y: 50), CGPoint(x: 250, y: 50), CGPoint(x: 250, y: 128), CGPoint(x: 262, y: 128)],
                            current: flow, scale: 1, color: Self.red, width: 2
                        )
                        SchematicElement.wire(
                            points: [CGPoint(x: 262, y: 146), CGPoint(x: 232, y: 146), CGPoint(x: 232, y: 70), CGPoint(x: 210, y: 70)],
                            current: flow, scale: 1, color: Self.black, width: 2
                        )
                        SchematicElement.junction(x: 190, y: 50, color: Self.red)
                        SchematicElement.junction(x: 210, y: 70, color: Self.black)
                        SchematicElement.label(x: 186, y: 40, text: "回路在这里断开", anchor: .start, muted: true)
                    } else {
                        SchematicElement.wire(points: [CGPoint(x: 180, y: 50), CGPoint(x: 210, y: 50), CGPoint(x: 210, y: 85)], current: flow, scale: 1)
                        SchematicElement.wire(
                            points: [CGPoint(x: 262, y: 128), CGPoint(x: 244, y: 128), CGPoint(x: 244, y: 66), CGPoint(x: 210, y: 66)],
                            color: Self.red, width: 2
                        )
                        SchematicElement.wire(
                            points: [CGPoint(x: 262, y: 146), CGPoint(x: 236, y: 146), CGPoint(x: 236, y: 164), CGPoint(x: 210, y: 164)],
                            color: Self.black, width: 2
                        )
                        SchematicElement.junction(x: 210, y: 66, color: Self.red)
                        SchematicElement.junction(x: 210, y: 164, color: Self.black)
                    }

                    SchematicElement.wire(points: [CGPoint(x: 210, y: 145), CGPoint(x: 210, y: 180), CGPoint(x: 36, y: 180), CGPoint(x: 36, y: 145)], current: flow, scale: 1)
                    SchematicElement.battery(x: 36, y: 115, rot: .r90, label: "电池", value: "9 V")
                    SchematicElement.switchPart(x: 80, y: 50, closed: on, label: "电源开关") {
                        on.toggle()
                    }
                    SchematicElement.resistor(x: 150, y: 50, label: "R1", value: SIFormat.formatSI(r1, unit: "Ω"))
                    SchematicElement.resistor(x: 210, y: 115, rot: .r90, label: "R2", value: SIFormat.formatSI(r2, unit: "Ω"), labelSide: .left)

                    // the multimeter: display, range, and the two jacks the leads plug into
                    SchematicElement.label(x: 297, y: 64, text: "万用表", muted: true)
                    SchematicElement.box(x: 262, y: 72, w: 70, h: 86, cornerRadius: 5, fill: LabTheme.background, stroke: LabTheme.foreground, lineWidth: 1.5)
                    SchematicElement.box(x: 266, y: 80, w: 62, h: 24, cornerRadius: 2, fill: LabTheme.sunken, stroke: LabTheme.inputBorder, lineWidth: 1)
                    SchematicElement.label(x: 297, y: 97, text: shown, color: invalid ? LabTheme.destructive : nil, bold: true)
                    SchematicElement.label(x: 297, y: 119, text: modeName, size: 12, muted: true)
                    SchematicElement.circleShape(x: 262, y: 128, r: 4, fill: Self.red, stroke: nil)
                    SchematicElement.circleShape(x: 262, y: 146, r: 4, fill: Self.black, stroke: nil)
                    SchematicElement.label(x: 272, y: 132.5, text: "红表笔", anchor: .start, size: 12, color: Self.red)
                    SchematicElement.label(x: 272, y: 150.5, text: "黑表笔", anchor: .start, size: 12)
                }
                .accessibilityLabel(
                    mode == .a
                        ? "电池、开关和两只串联电阻；回路在 R1 和 R2 之间断开，万用表串在中间测电流"
                        : "电池、开关和两只串联电阻；万用表并联在 R2 两端测\(mode == .v ? "电压" : "电阻")"
                )
            }

            LabControls {
                LabSegmented(
                    "要测什么",
                    selection: $mode,
                    options: [
                        (.v, "电压"),
                        (.a, "电流"),
                        (.ohm, "电阻"),
                    ]
                )
                VStack(alignment: .leading, spacing: 2) {
                    LabToggle(label: "电源接通", isOn: $on)
                    Text("测电阻前要断开")
                        .font(.caption)
                        .foregroundStyle(LabTheme.mutedForeground)
                }
                LabSlider(
                    label: "R1 的阻值（R2 = 2 × R1）",
                    value: $r1,
                    min: 100,
                    max: 10e6,
                    unit: "Ω",
                    log: true,
                    snap: .e12
                )
            }

            LabReadouts {
                LabReadout(
                    label: "表上的读数（\(modeName)）",
                    value: shown,
                    color: mode == .v ? LabTheme.Trace.voltage : (mode == .a ? LabTheme.Trace.current : nil)
                )
                LabReadout(
                    label: "不接表时的真实值",
                    value: SIFormat.formatSI(truth, unit: unit)
                )
                LabReadout(
                    label: "表带来的误差",
                    value: (invalid || truth <= 0) ? "—" : Self.errorText(err)
                )
            }

            LabNote(tone: tone, text: note)
        }
    }

    private func buildNote(r2: Double, r2Loaded: Double, truth: Double, err: Double) -> (LabNoteTone, String) {
        if mode == .ohm {
            return (
                on ? .bad : .good,
                on
                    ? "测电阻之前必须断电。电阻档是表自己送出一个小电流，再量电压算出阻值；电路里带着电，外来的电压会把读数搅乱，还可能烧坏表。先把电源开关断开。"
                    : "已经断电。表自己送出一个小电流，量到 R2 = \(SIFormat.formatSI(r2, unit: "Ω"))。在板子上量电阻要留心：量到的是它和所有并联通路合起来的阻值。"
            )
        }
        if !on {
            return (
                .neutral,
                mode == .v ? "电源断开，回路里没有电流，R2 两端是 0 V。" : "电源断开，回路里没有电流，读数是 0。"
            )
        }
        if mode == .v {
            let tone: LabNoteTone = abs(err) < 0.01 ? .good : .warn
            let msg = tone == .good
                ? "电压表并联在 R2 两端，红表笔接电位高的那一头。表的内阻约 10 MΩ，比 \(SIFormat.formatSI(r2, unit: "Ω")) 大得多，并上去几乎不改变电路，读数可信。"
                : "R2 有 \(SIFormat.formatSI(r2, unit: "Ω"))，和表的 10 MΩ 内阻已经是一个量级。表一并上去，这一段就变成了 \(SIFormat.formatSI(r2Loaded, unit: "Ω"))，读数比真实的 \(SIFormat.formatSI(truth, unit: "V")) 低了 \(SIFormat.fixed(-err * 100, decimals: 1))%。测高阻值电路的电压时，要想到表自己也是一只电阻。"
            return (tone, msg)
        }
        let tone: LabNoteTone = abs(err) < 0.01 ? .good : .warn
        let msg = tone == .good
            ? "回路在 R1 和 R2 之间断开，表串在中间：电流从红表笔流进、黑表笔流出，表才量得到。电流档的内阻很小（这里取 10 Ω），几乎不影响回路。"
            : "电流档的内阻约 10 Ω。串进去以后，回路电阻从 \(SIFormat.formatSI(r1 + r2, unit: "Ω")) 变成 \(SIFormat.formatSI(r1 + r2 + Self.rAmmeter, unit: "Ω"))，电流小了 \(SIFormat.fixed(-err * 100, decimals: 1))%。回路本身的电阻越小，这个影响越明显。"
        return (tone, msg)
    }
}
