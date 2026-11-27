import SwiftUI

private enum BlockValueContent {
    case text(String)
    case tex(String)
}

private struct BlockRow {
    let key: String
    let value: BlockValueContent
}

private struct BlockItem {
    let id: String
    let label: String
    let alt: String
    let width: CGFloat
    let height: CGFloat
    let draw: [SchematicElement]
    let why: String
    let without: String
    let values: [BlockRow]
}

/// Pick a common building block: see its schematic, why it is there, what breaks without it, and typical values.
/// Mirrors `ohmwork/src/widgets/schematics/BlockExplorerLab.tsx`.
struct BlockExplorerLab: View {
    private static func pinNode(
        rail: String,
        pin: String,
        title: String,
        upper: SchematicElement,
        lower: SchematicElement,
        parallel: SchematicElement
    ) -> [SchematicElement] {
        let spec = ChipSpec(x: 270, y: 90, w: 80, h: 50, left: [pin])
        let p = spec.pins()[pin] ?? CGPoint(x: 216, y: 90)
        return [
            .rail(x: 80, y: 30, label: rail),
            upper,
            .junction(x: 80, y: 90),
            lower,
            .ground(x: 80, y: 150),
            .junction(x: 150, y: 90),
            parallel,
            .ground(x: 150, y: 150),
            .wire(points: [CGPoint(x: 80, y: 90), p]),
            .chip(spec: spec),
            .label(x: 270, y: 56, text: title),
        ]
    }

    private static let blocks: [BlockItem] = [
        BlockItem(
            id: "decouple",
            label: "去耦电容",
            alt: "芯片的 VDD 脚接 3.3 V，旁边并着 100 nF 和 10 μF 两只电容到地",
            width: 330,
            height: 170,
            draw: [
                .rail(x: 40, y: 40, label: "3V3"),
                .wire(points: [CGPoint(x: 40, y: 40), CGPoint(x: 280, y: 40), CGPoint(x: 280, y: 56)]),
                .junction(x: 100, y: 40),
                .junction(x: 170, y: 40),
                .capacitor(x: 100, y: 70, rot: .r90, label: "C2", value: "10 μF", labelSide: .left),
                .ground(x: 100, y: 100),
                .capacitor(x: 170, y: 70, rot: .r90, label: "C1", value: "100 nF"),
                .ground(x: 170, y: 100),
                .chip(spec: ChipSpec(x: 280, y: 100, w: 80, h: 60, top: ["VDD"], bottom: ["GND"]), label: "U1", sub: "芯片"),
                .ground(x: 280, y: 144),
            ],
            why: "芯片内部翻转时会在几纳秒里抽一大口电流，远处的稳压器来不及送。贴在电源脚旁的电容先把电荷垫上。",
            without: "电源脚上出现毛刺和跌落：程序跑飞、莫名复位、ADC 读数乱跳。",
            values: [
                BlockRow(key: "小电容", value: .text("每个电源脚一只 100 nF，紧贴引脚")),
                BlockRow(key: "大电容", value: .text("每组电源一只 10 μF 左右")),
                BlockRow(key: "类型", value: .text("X7R 或 X5R 陶瓷电容")),
            ]
        ),
        BlockItem(
            id: "reset",
            label: "复位电路",
            alt: "3.3 V 经 10 kΩ 电阻接到单片机的 NRST 脚，NRST 对地接 100 nF 电容，电容两端并一个复位按键",
            width: 320,
            height: 172,
            draw: pinNode(
                rail: "3V3",
                pin: "NRST",
                title: "U1 单片机",
                upper: .resistor(x: 80, y: 60, rot: .r90, label: "R1", value: "10 kΩ", labelSide: .left),
                lower: .capacitor(x: 80, y: 120, rot: .r90, label: "C1", value: "100 nF", labelSide: .left),
                parallel: .switchPart(x: 150, y: 120, rot: .r90, label: "SW1", value: "复位键")
            ),
            why: "上电时电容从 0 V 开始充电，NRST 先保持一段低电平（τ = RC = 1 ms），等电源稳了才放开复位。按下按键把电容短路，就是手动复位。",
            without: "电源上升得慢时，芯片可能在电压还不够的时候就开始跑，偶尔上电不启动。",
            values: [
                BlockRow(key: "R", value: .text("10 kΩ（很多单片机内部已有上拉，可以省掉）")),
                BlockRow(key: "C", value: .text("100 nF")),
                BlockRow(key: "注意", value: .text("51 单片机是高电平复位：电容接电源，电阻接地")),
            ]
        ),
        BlockItem(
            id: "crystal",
            label: "晶振电路",
            alt: "8 MHz 晶振接在单片机的 OSC_IN 和 OSC_OUT 之间，两端各有一只 20 pF 电容到地",
            width: 320,
            height: 196,
            draw: [
                .chip(spec: ChipSpec(x: 160, y: 50, w: 160, h: 40, bottom: ["OSC_IN", "OSC_OUT"], pitch: 80)),
                .label(x: 160, y: 22, text: "U1 单片机"),
                .wire(points: [CGPoint(x: 120, y: 84), CGPoint(x: 120, y: 110), CGPoint(x: 130, y: 110)]),
                .wire(points: [CGPoint(x: 200, y: 84), CGPoint(x: 200, y: 110), CGPoint(x: 190, y: 110)]),
                .junction(x: 120, y: 110),
                .junction(x: 200, y: 110),
                .crystal(x: 160, y: 110, label: "Y1", value: "8 MHz", labelSide: .bottom),
                .capacitor(x: 120, y: 140, rot: .r90, label: "C1", value: "20 pF", labelSide: .left),
                .capacitor(x: 200, y: 140, rot: .r90, label: "C2", value: "20 pF"),
                .ground(x: 120, y: 170),
                .ground(x: 200, y: 170),
            ],
            why: "晶体和芯片里的反相放大器一起组成振荡器，两只负载电容让它稳定地振在标称频率上。",
            without: "负载电容不对，频率会偏，起振慢甚至不起振。不接外部晶振也能用芯片内部的 RC 振荡器，但它的精度一般只有 1% 左右，USB 和精确计时不够用。",
            values: [
                BlockRow(key: "晶振", value: .text("8 MHz、12 MHz 常见；32.768 kHz 给实时时钟")),
                BlockRow(key: "负载电容", value: .text("C ≈ 2 × (CL − Cs)，常见 10–22 pF")),
                BlockRow(key: "布局", value: .text("晶振和电容紧贴芯片，下面不走别的线")),
            ]
        ),
        BlockItem(
            id: "button",
            label: "按键输入",
            alt: "3.3 V 经 10 kΩ 上拉电阻接到单片机的 PA0 脚，PA0 经按键接地，按键两端可选并一只 100 nF 电容",
            width: 320,
            height: 172,
            draw: pinNode(
                rail: "3V3",
                pin: "PA0",
                title: "U1 单片机",
                upper: .resistor(x: 80, y: 60, rot: .r90, label: "R1", value: "10 kΩ", labelSide: .left),
                lower: .switchPart(x: 80, y: 120, rot: .r90, label: "SW1", labelSide: .left),
                parallel: .capacitor(x: 150, y: 120, rot: .r90, label: "C1", value: "100 nF 可选")
            ),
            why: "上拉电阻给引脚一个默认的高电平，按下按键把引脚接到地，变成低电平。",
            without: "引脚悬空，读数随干扰乱跳。",
            values: [
                BlockRow(key: "上拉", value: .text("10 kΩ，或打开芯片的内部上拉")),
                BlockRow(key: "消抖电容", value: .text("可选 100 nF，软件里仍要消抖")),
                BlockRow(key: "读数", value: .text("松开读到 1，按下读到 0")),
            ]
        ),
        BlockItem(
            id: "reverse",
            label: "电源防反接",
            alt: "两种防反接：上面在输入和输出之间串一只肖特基二极管；下面串一只 P 沟道 MOSFET，漏极接输入，源极接输出，栅极接地，体二极管从输入指向输出",
            width: 340,
            height: 222,
            draw: [
                .label(x: 10, y: 16, text: "方案一：串肖特基二极管", anchor: .start, size: 12, muted: true),
                .port(x: 30, y: 40, label: "VIN", side: .top),
                .wire(points: [CGPoint(x: 30, y: 40), CGPoint(x: 130, y: 40)]),
                .diode(x: 160, y: 40, variant: .schottky, label: "D1", value: "SS34", labelSide: .bottom),
                .wire(points: [CGPoint(x: 190, y: 40), CGPoint(x: 300, y: 40)]),
                .port(x: 300, y: 40, label: "VOUT", side: .top),

                .label(x: 10, y: 112, text: "方案二：P-MOS", anchor: .start, size: 12, muted: true),
                .port(x: 30, y: 150, label: "VIN", side: .top),
                .wire(points: [CGPoint(x: 30, y: 150), CGPoint(x: 130, y: 150)]),
                .mosfet(x: 160, y: 164, rot: .r270, type: .p),
                .diode(x: 160, y: 120, label: "体二极管"),
                .wire(points: [CGPoint(x: 130, y: 150), CGPoint(x: 130, y: 120)]),
                .wire(points: [CGPoint(x: 190, y: 120), CGPoint(x: 190, y: 150)]),
                .junction(x: 130, y: 150),
                .junction(x: 190, y: 150),
                .wire(points: [CGPoint(x: 190, y: 150), CGPoint(x: 300, y: 150)]),
                .port(x: 300, y: 150, label: "VOUT", side: .top),
                .ground(x: 160, y: 194),
                .label(x: 205, y: 172, text: "Q1", anchor: .start),
                .label(x: 205, y: 187, text: "AO3401", anchor: .start, muted: true),
            ],
            why: "电源接反时把后面的电路断开。串二极管最简单；P-MOS 正接时先由体二极管导通，栅源电压随即把管子打开，压降只剩 I × RDS(on)；接反时管子和体二极管都不通。",
            without: "电池或适配器一插反，芯片和电解电容直接损坏。",
            values: [
                BlockRow(key: "二极管", value: .text("SS34 肖特基，压降 0.3–0.5 V")),
                BlockRow(key: "P-MOS", value: .text("AO3401，1 A 时压降约 0.05 V")),
                BlockRow(key: "栅极", value: .text("输入超过栅极耐压（AO3401 是 12 V）时，栅极加稳压管和电阻")),
            ]
        ),
        BlockItem(
            id: "level",
            label: "电平转换",
            alt: "BSS138 双向电平转换：源极接 3.3 V 侧信号，经 10 kΩ 上拉到 3.3 V；漏极接 5 V 侧信号，经 10 kΩ 上拉到 5 V；栅极接 3.3 V",
            width: 330,
            height: 156,
            draw: [
                .rail(x: 100, y: 60, label: "3V3"),
                .resistor(x: 100, y: 90, rot: .r90, label: "R1", value: "10 kΩ", labelSide: .left),
                .rail(x: 170, y: 56, label: "3V3"),
                .wire(points: [CGPoint(x: 170, y: 56), CGPoint(x: 170, y: 76)]),
                .mosfet(x: 170, y: 106, rot: .r90),
                .rail(x: 240, y: 60, label: "5V"),
                .resistor(x: 240, y: 90, rot: .r90, label: "R2", value: "10 kΩ"),
                .port(x: 40, y: 120, label: "LV", side: .left),
                .wire(points: [CGPoint(x: 40, y: 120), CGPoint(x: 140, y: 120)]),
                .junction(x: 100, y: 120),
                .wire(points: [CGPoint(x: 200, y: 120), CGPoint(x: 300, y: 120)]),
                .junction(x: 240, y: 120),
                .port(x: 300, y: 120, label: "HV", side: .right),
                .label(x: 170, y: 146, text: "Q1 BSS138", muted: true),
            ],
            why: "两边各有上拉。3.3 V 侧拉低时管子导通，把 5 V 侧也拉低；5 V 侧拉低时，体二极管先把 3.3 V 侧拉到约 0.7 V，管子随即导通。两边都不拉时，各自被上拉到自己的电压。",
            without: "5 V 器件的高电平直接进 3.3 V 引脚可能损坏引脚；3.3 V 的高电平又可能不够 5 V 器件认。",
            values: [
                BlockRow(key: "MOS 管", value: .text("BSS138 或 2N7002")),
                BlockRow(key: "上拉", value: .text("两侧各 4.7–10 kΩ")),
                BlockRow(key: "适用", value: .text("I²C 这类开漏、双向信号，几百 kHz 以内")),
            ]
        ),
        BlockItem(
            id: "divider",
            label: "电池电压采样",
            alt: "电池电压经两只 100 kΩ 电阻分压后接到单片机的 ADC 脚，ADC 脚对地并一只 100 nF 电容",
            width: 320,
            height: 172,
            draw: pinNode(
                rail: "VBAT",
                pin: "ADC",
                title: "U1 单片机",
                upper: .resistor(x: 80, y: 60, rot: .r90, label: "R1", value: "100 kΩ", labelSide: .left),
                lower: .resistor(x: 80, y: 120, rot: .r90, label: "R2", value: "100 kΩ", labelSide: .left),
                parallel: .capacitor(x: 150, y: 120, rot: .r90, label: "C1", value: "100 nF")
            ),
            why: "单片机的 ADC 量程到 3.3 V 为止，测不了 4.2 V 的锂电池。两只相同的电阻分掉一半，电池电压等于读数乘 2。",
            without: "直接接上，超出量程的部分读不出来，还可能损坏引脚。",
            values: [
                BlockRow(key: "电阻", value: .text("两只 100 kΩ，一直耗电 4.2 V / 200 kΩ = 21 μA")),
                BlockRow(key: "电容", value: .text("100 nF，ADC 采样时由它就近供电荷")),
                BlockRow(key: "换算", value: .tex(#"V_{\mathrm{BAT}} = V_{\mathrm{ADC}} \times \frac{R_1 + R_2}{R_2}"#)),
            ]
        ),
        BlockItem(
            id: "relay",
            label: "继电器驱动",
            alt: "单片机引脚经 1 kΩ 电阻驱动 S8050 三极管，三极管接在继电器线圈和地之间，线圈两端反向并联续流二极管",
            width: 280,
            height: 226,
            draw: [
                .rail(x: 160, y: 40, label: "5V"),
                .wire(points: [CGPoint(x: 160, y: 40), CGPoint(x: 160, y: 50)]),
                .wire(points: [CGPoint(x: 100, y: 50), CGPoint(x: 160, y: 50)]),
                .wire(points: [CGPoint(x: 100, y: 110), CGPoint(x: 160, y: 110)]),
                .wire(points: [CGPoint(x: 160, y: 110), CGPoint(x: 160, y: 130)]),
                .wire(points: [CGPoint(x: 160, y: 190), CGPoint(x: 160, y: 200)]),
                .wire(points: [CGPoint(x: 50, y: 160), CGPoint(x: 56, y: 160)]),
                .junction(x: 160, y: 50),
                .junction(x: 160, y: 110),
                .inductor(x: 160, y: 80, rot: .r90, label: "K1", value: "继电器线圈"),
                .diode(x: 100, y: 80, rot: .r270, label: "D1", value: "1N4148", labelSide: .left),
                .bjt(x: 146, y: 160, label: "Q1", value: "S8050"),
                .resistor(x: 86, y: 160, label: "R1", value: "1 kΩ"),
                .port(x: 50, y: 160, label: "GPIO", side: .left),
                .ground(x: 160, y: 200),
            ],
            why: "引脚只能给几毫安，继电器线圈要几十毫安。引脚经电阻驱动三极管，由三极管去开关线圈。",
            without: "引脚直接接线圈带不动，还可能烧坏；没有续流二极管，关断瞬间线圈产生的反向高压会击穿三极管。",
            values: [
                BlockRow(key: "三极管", value: .text("S8050，或 AO3400 这类 MOSFET")),
                BlockRow(key: "基极电阻", value: .text("1 kΩ")),
                BlockRow(key: "续流二极管", value: .text("1N4148 或 1N4007，负极接电源")),
            ]
        ),
    ]

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var selectedId: String = "decouple"

    var body: some View {
        let block = Self.blocks.first { $0.id == selectedId } ?? Self.blocks[0]

        return LabCard(
            title: "单元电路图鉴",
            hint: "从下拉框里选一个单元电路，看它长什么样、为什么要有它、通常取什么值。",
            onReset: {
                selectedId = Self.blocks[0].id
            }
        ) {
            LabControls {
                VStack(alignment: .leading, spacing: 6) {
                    Text("单元电路")
                        .font(.caption)
                        .foregroundStyle(LabTheme.mutedForeground)
                    Menu {
                        ForEach(Self.blocks, id: \.id) { opt in
                            Button {
                                selectedId = opt.id
                            } label: {
                                Text(opt.label)
                            }
                        }
                    } label: {
                        HStack {
                            Text(block.label)
                                .font(.subheadline)
                                .foregroundStyle(LabTheme.foreground)
                            Spacer()
                            Image(systemName: "chevron.up.chevron.down")
                                .font(.caption2)
                                .foregroundStyle(LabTheme.faintForeground)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .background(LabTheme.background)
                        .clipShape(RoundedRectangle(cornerRadius: LabTheme.innerRadius))
                        .overlay(
                            RoundedRectangle(cornerRadius: LabTheme.innerRadius)
                                .stroke(LabTheme.inputBorder, lineWidth: 1)
                        )
                    }
                    .accessibilityLabel("单元电路")
                }
            }

            LabStage {
                SchematicCanvas(width: block.width, height: block.height, elements: block.draw)
                    .accessibilityLabel(block.alt)
            }

            Divider().overlay(LabTheme.border)
            detailsSection(for: block)
                .padding(14)
        }
    }

    @ViewBuilder
    private func detailsSection(for block: BlockItem) -> some View {
        let leftCol = VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text("为什么要有它")
                    .font(.caption)
                    .foregroundStyle(LabTheme.faintForeground)
                Text(block.why)
                    .font(.footnote)
                    .foregroundStyle(LabTheme.foreground)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text("不加会怎样")
                    .font(.caption)
                    .foregroundStyle(LabTheme.faintForeground)
                Text(block.without)
                    .font(.footnote)
                    .foregroundStyle(LabTheme.warning)
            }
        }

        let rightCol = VStack(alignment: .leading, spacing: 4) {
            Text("典型取值")
                .font(.caption)
                .foregroundStyle(LabTheme.faintForeground)
            VStack(spacing: 0) {
                ForEach(Array(block.values.enumerated()), id: \.offset) { idx, row in
                    if idx > 0 {
                        Divider().overlay(LabTheme.border)
                    }
                    HStack(alignment: .top, spacing: 12) {
                        Text(row.key)
                            .font(.footnote)
                            .foregroundStyle(LabTheme.mutedForeground)
                            .frame(width: 76, alignment: .leading)
                        switch row.value {
                        case .text(let str):
                            Text(str)
                                .font(.footnote)
                                .foregroundStyle(LabTheme.foreground)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        case .tex(let latex):
                            NativeMathView(latex: latex, fontSize: 14, color: LabTheme.foreground)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .padding(.vertical, 6)
                }
            }
        }

        if horizontalSizeClass == .regular {
            HStack(alignment: .top, spacing: 24) {
                leftCol
                    .frame(maxWidth: .infinity, alignment: .leading)
                rightCol
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        } else {
            VStack(alignment: .leading, spacing: 14) {
                leftCol
                rightCol
            }
        }
    }
}
