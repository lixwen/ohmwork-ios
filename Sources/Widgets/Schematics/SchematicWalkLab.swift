import SwiftUI

/// Read a board schematic step by step (power, ground, the main chip, inputs, outputs, buses),
/// or light up one net everywhere it appears.
/// Mirrors `ohmwork/src/widgets/schematics/SchematicWalkLab.tsx`.
struct SchematicWalkLab: View {
    private enum Net: String, Hashable, CaseIterable {
        case n3v3 = "3V3"
        case gnd = "GND"
        case sda = "SDA"
        case scl = "SCL"
    }

    private enum Tag: Hashable {
        case power, ground, mcu, input, output, comm
        case net(Net)
    }

    private struct WalkStep {
        let name: String
        let tags: [Tag]
        let note: String
    }

    private static let steps: [WalkStep] = [
        WalkStep(
            name: "全图",
            tags: [],
            note: "一块最小系统板：USB 供电，单片机读一个按键、点一颗 LED，再通过 I²C 读温湿度传感器。点「下一步」，按顺序把它读一遍。"
        ),
        WalkStep(
            name: "找电源",
            tags: [.power, .net(.n3v3)],
            note: "从接口读起：J1 的 VBUS 送进 5 V，U1（AMS1117-3.3）把它稳成 3.3 V，C1、C2 是它的输入、输出电容。图上另外 5 个写着 3V3 的电源符号都是这一路，不用画线连过去。"
        ),
        WalkStep(
            name: "找地",
            tags: [.net(.gnd)],
            note: "10 个接地符号全是同一个网络 GND。J1、U1 的地脚和每只电容的一端都接在上面。"
        ),
        WalkStep(
            name: "找主芯片",
            tags: [.mcu],
            note: "U2 是单片机 CH32V003，全图的中心。VDD 接 3V3，VSS 接地，C3（100 nF）紧挨着 VDD 去耦。其余引脚接到哪，看引脚上挂的标号。"
        ),
        WalkStep(
            name: "看输入",
            tags: [.input],
            note: "按键 SW1 接在 PC3 和地之间，R3（10 kΩ）把 PC3 上拉到 3V3：松开读到 1，按下读到 0。离得近，所以直接画线。"
        ),
        WalkStep(
            name: "看输出",
            tags: [.output],
            note: "PC4 挂着标号 LED，右上角有一个同名标号，接 R4 和 D1。PC4 输出高电平时 LED 亮，R4 限流：(3.3 − 2) V / 1 kΩ ≈ 1.3 mA。"
        ),
        WalkStep(
            name: "看通信",
            tags: [.comm],
            note: "PC2、PC1 挂着 SCL、SDA，和右下角传感器 U3（AHT20）的同名引脚相连。R1、R2（4.7 kΩ）是 I²C 的上拉，C4 给 U3 去耦。R2 的线跨过 SDA 时没有圆点：这两根线不相连。"
        ),
    ]

    private static let netNotes: [Net: String] = [
        .n3v3: "3V3 出现在 6 个电源符号上：U1 的输出、R3、U2、上拉电阻、C4 和 U3。名字相同，就是同一个网络。",
        .gnd: "10 个接地符号是同一个网络。原理图上地线几乎从不连成一根长线，各画各的符号。",
        .sda: "SDA 出现在两个标号上：U2 的 PC1 和 U3 的 SDA 脚，R1 把这根线上拉到 3V3。两个标号之间没有画线，但它们是通的。",
        .scl: "SCL 出现在两个标号上：U2 的 PC2 和 U3 的 SCL 脚，R2 是它的上拉。R2 往下走时跨过了 SDA，交叉处没有圆点，两根线不相连。",
    ]

    private static let hl = LabTheme.Trace.second

    private static let j1Spec = ChipSpec(x: 40, y: 80, w: 48, h: 80, right: ["VBUS", "D−", "D+", "GND"])
    private static let u1Spec = ChipSpec(x: 190, y: 50, w: 80, h: 50, left: ["VIN"], right: ["VOUT"], bottom: ["GND"])
    private static let u2Spec = ChipSpec(x: 170, y: 250, w: 140, h: 100, left: ["PC3"], right: ["PC4", "PC2", "PC1"], top: ["VDD"], bottom: ["VSS"])
    private static let u3Spec = ChipSpec(x: 470, y: 310, w: 80, h: 70, left: ["SDA", "SCL"], top: ["VDD"], bottom: ["GND"])

    @State private var step = 0
    @State private var net: Net? = nil

    private var focus: [Tag]? {
        if let net { return [.net(net)] }
        let tags = Self.steps[step].tags
        return tags.isEmpty ? nil : tags
    }

    private func lit(_ tags: [Tag]) -> Bool {
        guard let focus else { return true }
        return tags.contains { focus.contains($0) }
    }

    private func netColor(_ n: Net) -> Color? {
        net == n ? Self.hl : nil
    }

    private func go(to index: Int) {
        net = nil
        step = max(0, min(Self.steps.count - 1, index))
    }

    private func layer(on: Bool, @SchematicBuilder content: () -> [SchematicElement]) -> some View {
        SchematicCanvas(width: 520, height: 390, content: content)
            .opacity(on ? 1.0 : 0.22)
    }

    var body: some View {
        let j1 = Self.j1Spec.pins()
        let u1 = Self.u1Spec.pins()
        let u2 = Self.u2Spec.pins()
        let u3 = Self.u3Spec.pins()

        let currentNote = net.flatMap { Self.netNotes[$0] } ?? Self.steps[step].note

        return LabCard(
            title: "读一张完整的原理图",
            hint: "按「下一步」按顺序读图，相关的部分会亮起来；或者选一个网络名，看它在图上出现在哪几处。",
            onReset: {
                step = 0
                net = nil
            }
        ) {
            LabStage {
                ZStack {
                    // ---------- power ----------
                    layer(on: lit([.power])) {
                        SchematicElement.chip(spec: Self.j1Spec)
                        SchematicElement.label(x: 40, y: 18, text: "J1", bold: true)
                        SchematicElement.label(x: 40, y: 33, text: "Micro USB", size: 12, muted: true)
                        if let dm = j1["D−"] {
                            SchematicsKit.noConnect(x: dm.x, y: dm.y)
                        }
                        if let dp = j1["D+"] {
                            SchematicsKit.noConnect(x: dp.x, y: dp.y)
                        }
                        if let vbus = j1["VBUS"], let vin = u1["VIN"] {
                            SchematicElement.wire(points: [vbus, vin])
                        }
                        SchematicElement.junction(x: 104, y: 50)
                        SchematicElement.label(x: 91, y: 44, text: "5V", size: 12, muted: true)
                        SchematicElement.capacitor(x: 104, y: 80, rot: .r90, label: "C1", value: "10 μF")
                        SchematicElement.chip(spec: Self.u1Spec)
                        SchematicElement.label(x: 150, y: 17, text: "U1", anchor: .start, bold: true)
                        SchematicElement.label(x: 172, y: 17, text: "AMS1117-3.3", anchor: .start, size: 12, muted: true)
                        SchematicElement.capacitor(x: 264, y: 80, rot: .r90, polarized: true, label: "C2", value: "22 μF")
                    }
                    layer(on: lit([.power, .net(.n3v3)])) {
                        if let vout = u1["VOUT"] {
                            SchematicElement.wire(points: [vout, CGPoint(x: 310, y: 50)], color: netColor(.n3v3))
                        }
                        SchematicElement.junction(x: 264, y: 50, color: netColor(.n3v3))
                        SchematicElement.rail(x: 310, y: 50, label: "3V3", color: netColor(.n3v3))
                    }
                    layer(on: lit([.power, .net(.gnd)])) {
                        if let jGnd = j1["GND"] {
                            SchematicElement.ground(x: jGnd.x, y: jGnd.y, color: netColor(.gnd))
                        }
                        SchematicElement.ground(x: 104, y: 110, color: netColor(.gnd))
                        if let u1Gnd = u1["GND"] {
                            SchematicElement.ground(x: u1Gnd.x, y: u1Gnd.y, color: netColor(.gnd))
                        }
                        SchematicElement.ground(x: 264, y: 110, color: netColor(.gnd))
                    }

                    // ---------- LED ----------
                    layer(on: lit([.output])) {
                        SchematicsKit.netFlag(x: 380, y: 50, name: "LED", side: .left)
                        SchematicElement.wire(points: [CGPoint(x: 380, y: 50), CGPoint(x: 390, y: 50)])
                        SchematicElement.resistor(x: 420, y: 50, label: "R4", value: "1 kΩ")
                        SchematicElement.wire(points: [CGPoint(x: 450, y: 50), CGPoint(x: 470, y: 50)])
                        SchematicElement.led(x: 470, y: 80, rot: .r90, label: "D1", value: "红色", labelSide: .left)
                    }
                    layer(on: lit([.output, .net(.gnd)])) {
                        SchematicElement.ground(x: 470, y: 110, color: netColor(.gnd))
                    }

                    // ---------- button ----------
                    layer(on: lit([.input, .net(.n3v3)])) {
                        SchematicElement.rail(x: 30, y: 190, label: "3V3", color: netColor(.n3v3))
                    }
                    layer(on: lit([.input])) {
                        SchematicElement.resistor(x: 30, y: 220, rot: .r90, label: "R3", value: "10 kΩ")
                        SchematicElement.junction(x: 30, y: 250)
                        SchematicElement.switchPart(x: 30, y: 280, rot: .r90, label: "SW1")
                        if let pc3 = u2["PC3"] {
                            SchematicElement.wire(points: [CGPoint(x: 30, y: 250), pc3])
                        }
                    }
                    layer(on: lit([.input, .net(.gnd)])) {
                        SchematicElement.ground(x: 30, y: 310, color: netColor(.gnd))
                    }

                    // ---------- MCU ----------
                    layer(on: lit([.mcu, .input, .output, .comm])) {
                        SchematicElement.chip(spec: Self.u2Spec)
                        SchematicElement.label(x: 170, y: 245, text: "U2", bold: true)
                        SchematicElement.label(x: 170, y: 261, text: "CH32V003", size: 12, muted: true)
                    }
                    layer(on: lit([.mcu, .net(.n3v3)])) {
                        if let vdd = u2["VDD"] {
                            SchematicElement.wire(points: [vdd, CGPoint(x: 170, y: 156)], color: netColor(.n3v3))
                        }
                        SchematicElement.rail(x: 170, y: 156, label: "3V3", color: netColor(.n3v3))
                        SchematicElement.junction(x: 170, y: 170, color: netColor(.n3v3))
                        SchematicElement.wire(points: [CGPoint(x: 170, y: 170), CGPoint(x: 180, y: 170)], color: netColor(.n3v3))
                    }
                    layer(on: lit([.mcu])) {
                        SchematicElement.capacitor(x: 210, y: 170, label: "C3", value: "100 nF")
                    }
                    layer(on: lit([.mcu, .net(.gnd)])) {
                        SchematicElement.ground(x: 240, y: 170, color: netColor(.gnd))
                        if let vss = u2["VSS"] {
                            SchematicElement.ground(x: vss.x, y: vss.y, color: netColor(.gnd))
                        }
                    }
                    layer(on: lit([.output])) {
                        if let pc4 = u2["PC4"] {
                            SchematicElement.wire(points: [pc4, CGPoint(x: 264, y: 230)])
                        }
                        SchematicsKit.netFlag(x: 264, y: 230, name: "LED")
                    }
                    layer(on: lit([.comm, .net(.scl)])) {
                        if let pc2 = u2["PC2"] {
                            SchematicElement.wire(points: [pc2, CGPoint(x: 264, y: 250)], color: netColor(.scl))
                        }
                        SchematicsKit.netFlag(x: 264, y: 250, name: "SCL", color: netColor(.scl))
                    }
                    layer(on: lit([.comm, .net(.sda)])) {
                        if let pc1 = u2["PC1"] {
                            SchematicElement.wire(points: [pc1, CGPoint(x: 264, y: 270)], color: netColor(.sda))
                        }
                        SchematicsKit.netFlag(x: 264, y: 270, name: "SDA", color: netColor(.sda))
                    }

                    // ---------- sensor ----------
                    layer(on: lit([.comm, .net(.n3v3)])) {
                        SchematicElement.wire(points: [CGPoint(x: 360, y: 220), CGPoint(x: 400, y: 220)], color: netColor(.n3v3))
                        SchematicElement.rail(x: 380, y: 220, label: "3V3", color: netColor(.n3v3))
                        SchematicElement.rail(x: 505, y: 180, label: "3V3", color: netColor(.n3v3))
                        if let vdd = u3["VDD"] {
                            SchematicElement.rail(x: vdd.x, y: vdd.y, label: "3V3", color: netColor(.n3v3))
                        }
                    }
                    layer(on: lit([.comm])) {
                        SchematicElement.resistor(x: 360, y: 250, rot: .r90, label: "R2", value: "4k7", labelSide: .left)
                        SchematicElement.resistor(x: 400, y: 250, rot: .r90, label: "R1", value: "4k7")
                        SchematicElement.capacitor(x: 505, y: 210, rot: .r90, label: "C4", value: "100 nF", labelSide: .left)
                        SchematicElement.chip(spec: Self.u3Spec)
                        SchematicElement.label(x: 488, y: 309, text: "U3", bold: true)
                        SchematicElement.label(x: 488, y: 325, text: "AHT20", size: 12, muted: true)
                    }
                    layer(on: lit([.comm, .net(.sda)])) {
                        SchematicsKit.netFlag(x: 350, y: 300, name: "SDA", side: .left, color: netColor(.sda))
                        if let sda = u3["SDA"] {
                            SchematicElement.wire(points: [CGPoint(x: 350, y: 300), sda], color: netColor(.sda))
                        }
                        SchematicElement.wire(points: [CGPoint(x: 400, y: 280), CGPoint(x: 400, y: 300)], color: netColor(.sda))
                        SchematicElement.junction(x: 400, y: 300, color: netColor(.sda))
                    }
                    layer(on: lit([.comm, .net(.scl)])) {
                        SchematicsKit.netFlag(x: 350, y: 320, name: "SCL", side: .left, color: netColor(.scl))
                        if let scl = u3["SCL"] {
                            SchematicElement.wire(points: [CGPoint(x: 350, y: 320), scl], color: netColor(.scl))
                        }
                        SchematicElement.wire(points: [CGPoint(x: 360, y: 280), CGPoint(x: 360, y: 320)], color: netColor(.scl))
                        SchematicElement.junction(x: 360, y: 320, color: netColor(.scl))
                    }
                    layer(on: lit([.comm, .net(.gnd)])) {
                        SchematicElement.ground(x: 505, y: 240, color: netColor(.gnd))
                        if let u3Gnd = u3["GND"] {
                            SchematicElement.ground(x: u3Gnd.x, y: u3Gnd.y, color: netColor(.gnd))
                        }
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("最小系统板原理图：Micro USB 输入 5 V，AMS1117-3.3 稳压，CH32V003 单片机带按键、LED，并通过 I²C 连接 AHT20 温湿度传感器")
            }

            LabControls {
                VStack(alignment: .leading, spacing: 6) {
                    Text("读图步骤 \(step + 1) / \(Self.steps.count)：\(Self.steps[step].name)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(LabTheme.mutedForeground)
                    HStack(spacing: 8) {
                        stepButton(
                            title: "上一步",
                            systemImage: "chevron.left",
                            imageLeading: true,
                            disabled: step == 0 && net == nil
                        ) {
                            go(to: net != nil ? step : step - 1)
                        }
                        stepButton(
                            title: "下一步",
                            systemImage: "chevron.right",
                            imageLeading: false,
                            disabled: step == Self.steps.count - 1 && net == nil
                        ) {
                            go(to: net != nil ? step : step + 1)
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("高亮一个网络")
                        .font(.caption)
                        .foregroundStyle(LabTheme.mutedForeground)
                    Picker("网络名", selection: $net) {
                        ForEach(Net.allCases, id: \.self) { opt in
                            Text(opt.rawValue).tag(Optional(opt))
                        }
                    }
                    .pickerStyle(.segmented)
                }
            }

            LabNote(tone: .neutral, text: currentNote)
        }
    }

    private func stepButton(
        title: String,
        systemImage: String,
        imageLeading: Bool,
        disabled: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                if imageLeading {
                    Image(systemName: systemImage)
                        .font(.caption.weight(.semibold))
                }
                Text(title)
                    .font(.subheadline.weight(.medium))
                if !imageLeading {
                    Image(systemName: systemImage)
                        .font(.caption.weight(.semibold))
                }
            }
            .foregroundStyle(disabled ? LabTheme.faintForeground : LabTheme.foreground)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(LabTheme.background)
            .clipShape(RoundedRectangle(cornerRadius: LabTheme.innerRadius))
            .overlay(
                RoundedRectangle(cornerRadius: LabTheme.innerRadius)
                    .stroke(LabTheme.inputBorder, lineWidth: 1)
            )
            .opacity(disabled ? 0.55 : 1.0)
        }
        .buttonStyle(.plain)
        .disabled(disabled)
    }
}
