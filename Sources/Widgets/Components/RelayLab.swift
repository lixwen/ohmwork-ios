import Combine
import SwiftUI

/// A relay as two separate circuits: a 5 V loop that energises the coil, and a
/// 12 V loop switched by the contacts. Nothing but the magnetic pull on the
/// armature links them.
/// Mirrors `ohmwork/src/widgets/components/RelayLab.tsx`.
struct RelayLab: View {
    private static let vCoil: Double = 5
    private static let rCoil: Double = 70
    private static let vLoad: Double = 12
    private static let rLamp: Double = 12
    private static let travel: Double = 0.12

    enum Contact: String, Hashable {
        case no, nc
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var pressed: Bool = false
    @State private var contact: Contact = .no
    @State private var pos: Double = 0
    @State private var lastTick: Date? = nil

    private let ticker = Timer.publish(every: 1.0 / 60.0, on: .main, in: .common).autoconnect()

    private var target: Double { pressed ? 1.0 : 0.0 }

    private func press(_ on: Bool) {
        pressed = on
        if reduceMotion {
            pos = on ? 1.0 : 0.0
            lastTick = nil
        }
    }

    var body: some View {
        let iCoil = pressed ? Self.vCoil / Self.rCoil : 0.0
        let made = contact == .no ? (pos >= 1.0) : (pos <= 0.0)
        let iLoad = made ? Self.vLoad / Self.rLamp : 0.0
        let tipX = 185.0 - 30.0 * pos
        let linkX = 178.2 - 16.5 * pos

        let noteText: String = {
            if contact == .no {
                return pressed
                    ? "按下按键：线圈流过约 \(SIFormat.formatSI(Self.vCoil / Self.rCoil, unit: "A", digits: 2))，磁力把衔铁吸过来，常开触点闭合，\(Int(Self.vLoad)) V 回路接通，灯里流过 \(SIFormat.formatSI(Self.vLoad / Self.rLamp, unit: "A"))。两个回路之间没有一根导线相连。"
                    : "按键松开：线圈没电，弹簧把衔铁拉回常闭一侧，常开触点断开，灯灭。"
            } else {
                return pressed
                    ? "按下按键：衔铁被吸走，离开了常闭触点，灯灭。常闭的意思就是「平时接通，线圈通电才断开」。"
                    : "线圈没电时，衔铁靠在常闭触点上，灯一直亮。需要「控制电路断电时负载也保持接通」的场合用它。"
            }
        }()

        LabCard(
            title: "继电器：小电流控制大负载",
            hint: "按住按键给线圈通电，看衔铁怎么动。再把灯改接到常闭触点试试。",
            onReset: {
                pressed = false
                contact = .no
                pos = 0
                lastTick = nil
            }
        ) {
            LabStage {
                SchematicCanvas(width: 300, height: 185) {
                    SchematicElement.box(
                        x: 100, y: 50, w: 120, h: 96,
                        cornerRadius: 4,
                        fill: nil,
                        stroke: LabTheme.mutedForeground,
                        lineWidth: 1.25,
                        dashed: true
                    )
                    SchematicElement.label(x: 140, y: 161, text: "继电器", muted: true)

                    // Control loop
                    SchematicElement.wire(points: [CGPoint(x: 30, y: 80), CGPoint(x: 30, y: 40), CGPoint(x: 40, y: 40)], current: iCoil)
                    SchematicElement.wire(points: [CGPoint(x: 100, y: 40), CGPoint(x: 115, y: 40), CGPoint(x: 115, y: 70)], current: iCoil)
                    SchematicElement.wire(points: [CGPoint(x: 115, y: 130), CGPoint(x: 115, y: 170), CGPoint(x: 30, y: 170), CGPoint(x: 30, y: 140)], current: iCoil)
                    SchematicElement.battery(x: 30, y: 110, rot: .r90, label: "\(Int(Self.vCoil)) V")
                    SchematicElement.switchPart(x: 70, y: 40, closed: pressed) {
                        press(!pressed)
                    }
                    SchematicElement.label(x: 70, y: 18, text: "按键")
                    SchematicElement.inductor(x: 115, y: 100, rot: .r90, core: true, color: pressed ? LabTheme.Trace.current : nil)
                    SchematicElement.label(x: 131, y: 127, text: "线圈", anchor: .start, muted: true)

                    // Mechanical pull link between coil and armature
                    SchematicElement.wire(
                        points: [CGPoint(x: 130, y: 100), CGPoint(x: linkX - 4.0, y: 100)],
                        color: pressed ? LabTheme.Trace.current : LabTheme.mutedForeground,
                        dashed: true,
                        width: 1.25
                    )

                    // Load loop
                    SchematicElement.wire(points: [CGPoint(x: 270, y: 80), CGPoint(x: 270, y: 40), CGPoint(x: 255, y: 40)], current: iLoad)
                    SchematicElement.wire(
                        points: contact == .no
                            ? [CGPoint(x: 195, y: 40), CGPoint(x: 154, y: 40), CGPoint(x: 154, y: 70.5)]
                            : [CGPoint(x: 195, y: 40), CGPoint(x: 186, y: 40), CGPoint(x: 186, y: 70.5)],
                        current: iLoad
                    )
                    SchematicElement.wire(
                        points: contact == .no
                            ? [CGPoint(x: 186, y: 70.5), CGPoint(x: 186, y: 60)]
                            : [CGPoint(x: 154, y: 70.5), CGPoint(x: 154, y: 60)],
                        color: LabTheme.foreground.opacity(0.4)
                    )
                    SchematicElement.wire(
                        points: [CGPoint(x: tipX, y: 75.4), CGPoint(x: 170, y: 127.5)],
                        current: iLoad,
                        width: 2.5
                    )
                    SchematicElement.wire(
                        points: [CGPoint(x: 170, y: 132.5), CGPoint(x: 170, y: 170), CGPoint(x: 270, y: 170), CGPoint(x: 270, y: 140)],
                        current: iLoad
                    )

                    SchematicElement.circleShape(x: 154, y: 73, r: 2.5, fill: nil, stroke: LabTheme.foreground.opacity(contact == .no ? 1.0 : 0.4), lineWidth: 1.75)
                    SchematicElement.circleShape(x: 186, y: 73, r: 2.5, fill: nil, stroke: LabTheme.foreground.opacity(contact == .nc ? 1.0 : 0.4), lineWidth: 1.75)
                    SchematicElement.circleShape(x: 170, y: 130, r: 2.5, fill: nil, stroke: LabTheme.foreground, lineWidth: 1.75)

                    SchematicElement.lamp(x: 225, y: 40, brightness: made ? 1.0 : 0.0, label: "灯")
                    SchematicElement.battery(x: 270, y: 110, rot: .r90, label: "\(Int(Self.vLoad)) V", labelSide: .left)
                    SchematicElement.label(x: 149, y: 66, text: "常开", anchor: .end, muted: contact != .no)
                    SchematicElement.label(x: 191, y: 66, text: "常闭", anchor: .start, muted: contact != .nc)
                }
                .accessibilityLabel("左边是 5 V 电源、按键和继电器线圈组成的控制回路，右边是 12 V 电源、灯和继电器触点组成的被控回路，两个回路之间没有导线相连")
            }

            LabControls {
                VStack(alignment: .leading, spacing: 2) {
                    LabToggle(
                        label: "按住按键",
                        isOn: Binding(
                            get: { pressed },
                            set: { press($0) }
                        )
                    )
                    Text("给线圈通电")
                        .font(.caption)
                        .foregroundStyle(LabTheme.mutedForeground)
                }

                LabSegmented(
                    "灯接在",
                    selection: $contact,
                    options: [(.no, "常开触点"), (.nc, "常闭触点")]
                )
            }

            LabReadouts {
                LabReadout(label: "线圈电流（控制侧）", value: SIFormat.formatSI(iCoil, unit: "A"), color: LabTheme.Trace.current)
                LabReadout(label: "衔铁", value: pressed ? "吸合" : "释放")
                LabReadout(
                    label: "灯的电流（负载侧）",
                    value: SIFormat.formatSI(iLoad, unit: "A"),
                    color: LabTheme.Trace.current,
                    sub: made ? "灯亮" : "灯灭"
                )
            }

            LabNote(tone: made ? .good : .neutral, text: noteText)
        }
        .onReceive(ticker) { now in
            guard pos != target else {
                lastTick = nil
                return
            }
            guard let prev = lastTick else {
                lastTick = now
                return
            }
            let dt = min(0.05, max(0, now.timeIntervalSince(prev)))
            lastTick = now
            if target > pos {
                pos = min(target, pos + dt / Self.travel)
            } else {
                pos = max(target, pos - dt / Self.travel)
            }
        }
    }
}
