import SwiftUI

private enum OutputKind: String, Hashable {
    case pp, od
}

private enum OutputLevel: String, Hashable {
    case one = "1"
    case zero = "0"
}

private enum PinState {
    case high, low, float
}

/// The two transistors behind an output pin. Push-pull drives both ways;
/// open-drain can only pull low, so a "1" needs an external pull-up — without
/// one the pin is left floating.
/// Mirrors `ohmwork/src/widgets/mcu/OutputStageLab.tsx`.
struct OutputStageLab: View {
    private static let vdd: Double = 3.3
    private static let rPull: Double = 4700

    @State private var kind: OutputKind = .pp
    @State private var out: OutputLevel = .one
    @State private var pullup: Bool = false

    var body: some View {
        let pOn = kind == .pp && out == .one
        let nOn = out == .zero
        let pin: PinState = nOn ? .low : (pOn || pullup ? .high : .float)
        let i = nOn && pullup ? Self.vdd / Self.rPull : 0.0
        let pinText = pin == .high ? "3.3 V" : (pin == .low ? "0 V" : "悬空")
        let upper = kind == .od ? "不用" : (pOn ? "导通" : "关断")
        let lower = nOn ? "导通" : "关断"

        let tone: LabNoteTone
        let note: String
        if kind == .pp {
            tone = .neutral
            if out == .one {
                note = "推挽输出 1：上管导通，把引脚接到 3.3 V，可以向外供电流（拉电流）。\(pullup ? "外接的上拉这时不起作用。" : "")"
            } else {
                note = "推挽输出 0：下管导通，把引脚接到地，可以吸收流进来的电流（灌电流）。\(pullup ? "上拉电阻上白白流着 \(SIFormat.formatSI(i, unit: "A"))。" : "")"
            }
        } else if out == .zero {
            tone = .neutral
            note = "开漏输出 0：下管导通，引脚被拉到地。\(pullup ? "上拉电阻上流过 \(SIFormat.formatSI(i, unit: "A"))。" : "")"
        } else if pullup {
            tone = .good
            note = "开漏输出 1：下管关断，芯片「放手」，由外面的上拉电阻把引脚拉到 3.3 V。"
        } else {
            tone = .warn
            note = "开漏输出 1，却没有上拉：没有管子导通，引脚处于高阻，电平没人决定。开漏输出必须配上拉电阻。"
        }

        return LabCard(
            title: "推挽输出和开漏输出",
            hint: "切换输出类型，让程序写 1 或 0，看哪只管子导通、引脚是什么电平。",
            onReset: {
                kind = .pp
                out = .one
                pullup = false
            }
        ) {
            LabStage {
                SchematicCanvas(width: 300, height: 200) {
                    SchematicElement.box(
                        x: 16,
                        y: 6,
                        w: 134,
                        h: 188,
                        cornerRadius: 6,
                        stroke: LabTheme.inputBorder,
                        lineWidth: 1.75,
                        dashed: true
                    )
                    SchematicElement.label(x: 24, y: 21, text: "芯片内部", anchor: .start, muted: true)
                    SchematicElement.box(
                        x: 24,
                        y: 66,
                        w: 20,
                        h: 80,
                        cornerRadius: 3,
                        stroke: LabTheme.foreground,
                        lineWidth: 1.75
                    )
                    SchematicElement.label(x: 34, y: 162, text: "控制", muted: true)
                    SchematicElement.wire(points: [CGPoint(x: 44, y: 76), CGPoint(x: 56, y: 76)])
                    SchematicElement.wire(points: [CGPoint(x: 44, y: 136), CGPoint(x: 56, y: 136)])
                    SchematicElement.rail(x: 100, y: 46, label: "3.3 V")
                    SchematicElement.mosfet(x: 86, y: 76, type: .p, flip: true, dim: !pOn)
                    SchematicElement.mosfet(x: 86, y: 136, type: .n, dim: !nOn)
                    SchematicElement.label(x: 114, y: 73, text: "上管", anchor: .start)
                    SchematicElement.label(x: 114, y: 88, text: upper, anchor: .start, muted: true)
                    SchematicElement.label(x: 114, y: 133, text: "下管", anchor: .start)
                    SchematicElement.label(x: 114, y: 148, text: lower, anchor: .start, muted: true)
                    SchematicElement.ground(x: 100, y: 166)
                    SchematicElement.wire(points: [CGPoint(x: 100, y: 106), CGPoint(x: 250, y: 106)])
                    SchematicElement.junction(x: 100, y: 106)
                    SchematicElement.box(
                        x: 146,
                        y: 102,
                        w: 8,
                        h: 8,
                        cornerRadius: 0,
                        fill: LabTheme.background,
                        stroke: LabTheme.foreground,
                        lineWidth: 1.75
                    )
                    if pullup {
                        SchematicElement.rail(x: 200, y: 46, label: "3.3 V")
                        SchematicElement.resistor(
                            x: 200,
                            y: 76,
                            rot: .r90,
                            label: "外接上拉",
                            value: SIFormat.formatSI(Self.rPull, unit: "Ω")
                        )
                        SchematicElement.junction(x: 200, y: 106)
                        SchematicElement.wire(
                            points: [
                                CGPoint(x: 200, y: 46),
                                CGPoint(x: 200, y: 106),
                                CGPoint(x: 100, y: 106),
                                CGPoint(x: 100, y: 166),
                            ],
                            current: i,
                            scale: 0.0007,
                            color: .clear
                        )
                    }
                    SchematicElement.port(x: 250, y: 106, label: "引脚")
                    SchematicElement.label(
                        x: 200,
                        y: 130,
                        text: pinText,
                        color: pin == .float ? nil : LabTheme.Trace.voltage,
                        muted: pin == .float
                    )
                }
                .accessibilityLabel("输出引脚内部的上管和下管，以及外接的上拉电阻")
            }

            LabControls {
                LabSegmented("输出类型", selection: $kind, options: [
                    (.pp, "推挽"),
                    (.od, "开漏"),
                ])
                LabSegmented("程序往引脚写", selection: $out, options: [
                    (.one, "1"),
                    (.zero, "0"),
                ])
                LabToggle(label: "外接上拉电阻", isOn: $pullup)
            }

            LabReadouts {
                LabReadout(label: "上管", value: upper)
                LabReadout(label: "下管", value: lower)
                LabReadout(
                    label: "引脚",
                    value: pin == .high ? "3.3 V（高）" : (pin == .low ? "0 V（低）" : "高阻（悬空）"),
                    color: LabTheme.Trace.voltage
                )
            }

            LabNote(tone: tone, text: note)
        }
    }
}
