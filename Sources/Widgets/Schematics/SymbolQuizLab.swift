import SwiftUI

private struct SymbolQuestion {
    let name: String
    let wrong: [String]
    let why: String
    let draw: [SchematicElement]
}

/// A symbol-naming game: one symbol, four names, a one-line explanation and a running score.
/// Mirrors `ohmwork/src/widgets/schematics/SymbolQuizLab.tsx`.
struct SymbolQuizLab: View {
    private static let x: CGFloat = 100
    private static let y: CGFloat = 50
    private static let seed = 2024

    private static let diodes = ["普通二极管", "稳压二极管", "肖特基二极管", "发光二极管"]
    private static let transistors = ["NPN 三极管", "PNP 三极管", "N 沟道 MOSFET", "P 沟道 MOSFET"]

    private static func others(_ all: [String], right: String) -> [String] {
        all.filter { $0 != right }
    }

    private static let questions: [SymbolQuestion] = [
        SymbolQuestion(
            name: "电阻",
            wrong: ["电感", "保险丝", "晶振"],
            why: "折线是美标的电阻画法，位号 R。",
            draw: [.resistor(x: x, y: y)]
        ),
        SymbolQuestion(
            name: "电阻",
            wrong: ["保险丝", "电容", "晶振"],
            why: "国标和 IEC 把电阻画成空心矩形，位号 R。保险丝的矩形里有一根线穿过。",
            draw: [.resistor(x: x, y: y, variant: .iec)]
        ),
        SymbolQuestion(
            name: "电解电容",
            wrong: ["无极性电容", "电池", "晶振"],
            why: "两块一样长的极板加一个「+」号：有极性的电解电容，位号 C。电池的两块板一长一短。",
            draw: [.capacitor(x: x, y: y, polarized: true)]
        ),
        SymbolQuestion(
            name: "电容",
            wrong: ["电池", "晶振", "开关"],
            why: "两块平行极板、没有「+」号：无极性电容，位号 C。",
            draw: [.capacitor(x: x, y: y)]
        ),
        SymbolQuestion(
            name: "电感",
            wrong: ["电阻", "保险丝", "晶振"],
            why: "一串半圆是线圈：电感，位号 L。",
            draw: [.inductor(x: x, y: y)]
        ),
        SymbolQuestion(
            name: "普通二极管",
            wrong: others(diodes, right: "普通二极管"),
            why: "三角形加一条直竖线，没有折角也没有箭头：普通二极管，位号 D。竖线一端是负极。",
            draw: [.diode(x: x, y: y)]
        ),
        SymbolQuestion(
            name: "稳压二极管",
            wrong: others(diodes, right: "稳压二极管"),
            why: "竖线两端带折角：稳压二极管（齐纳管），反向接在电路里用。",
            draw: [.diode(x: x, y: y, variant: .zener)]
        ),
        SymbolQuestion(
            name: "肖特基二极管",
            wrong: others(diodes, right: "肖特基二极管"),
            why: "竖线两端弯成 S 形：肖特基二极管，压降低、速度快。",
            draw: [.diode(x: x, y: y, variant: .schottky)]
        ),
        SymbolQuestion(
            name: "发光二极管",
            wrong: others(diodes, right: "发光二极管"),
            why: "两个向外的箭头表示发光：LED，位号 D 或 LED。",
            draw: [.led(x: x, y: y + 4)]
        ),
        SymbolQuestion(
            name: "NPN 三极管",
            wrong: others(transistors, right: "NPN 三极管"),
            why: "基极是一根粗竖线，发射极上的箭头朝外：NPN 三极管，位号 Q。",
            draw: [.bjt(x: x - 6, y: y)]
        ),
        SymbolQuestion(
            name: "PNP 三极管",
            wrong: others(transistors, right: "PNP 三极管"),
            why: "箭头朝里、指向基极：PNP 三极管。",
            draw: [.bjt(x: x - 6, y: y, type: .pnp)]
        ),
        SymbolQuestion(
            name: "N 沟道 MOSFET",
            wrong: others(transistors, right: "N 沟道 MOSFET"),
            why: "栅极和沟道之间隔着一道缝（绝缘栅），箭头指向沟道：N 沟道 MOSFET，位号 Q。",
            draw: [.mosfet(x: x - 6, y: y)]
        ),
        SymbolQuestion(
            name: "P 沟道 MOSFET",
            wrong: others(transistors, right: "P 沟道 MOSFET"),
            why: "绝缘栅，箭头背离沟道：P 沟道 MOSFET。",
            draw: [.mosfet(x: x - 6, y: y, type: .p)]
        ),
        SymbolQuestion(
            name: "晶振",
            wrong: ["电容", "保险丝", "电池"],
            why: "两块极板中间夹一块晶体：晶振，位号 Y。",
            draw: [.crystal(x: x, y: y)]
        ),
        SymbolQuestion(
            name: "保险丝",
            wrong: ["电阻", "晶振", "电感"],
            why: "矩形中间穿过一根线：保险丝，位号 F。",
            draw: [.fuse(x: x, y: y)]
        ),
        SymbolQuestion(
            name: "电池",
            wrong: ["电解电容", "电容", "晶振"],
            why: "一长一短两块板，长的是正极：电池，位号 BT。",
            draw: [.battery(x: x, y: y)]
        ),
        SymbolQuestion(
            name: "开关",
            wrong: ["保险丝", "二极管", "电容"],
            why: "一根抬起的杠杆：开关，位号 SW。按下去两端接通。",
            draw: [.switchPart(x: x, y: y + 4)]
        ),
        SymbolQuestion(
            name: "运算放大器",
            wrong: ["与门", "非门", "二极管"],
            why: "三角形左边两个输入，标着 − 和 +：运算放大器，位号 U。非门的输出端有个小圆圈，也只有一个输入。",
            draw: [.opAmp(x: x - 2, y: y)]
        ),
        SymbolQuestion(
            name: "非门",
            wrong: ["运算放大器", "二极管", "与门"],
            why: "三角形加输出端的小圆圈：非门，输出和输入相反。整颗芯片的位号是 U。",
            draw: [.gate(x: x, y: y, type: .not)]
        ),
        SymbolQuestion(
            name: "地",
            wrong: ["电源", "天线", "测试点"],
            why: "由长到短的几条横线：地（GND），0 V 参考点。画着它的地方都连在一起。",
            draw: [
                .wire(points: [CGPoint(x: x, y: y - 26), CGPoint(x: x, y: y - 6)]),
                .ground(x: x, y: y - 6),
            ]
        ),
    ]

    @State private var round = 0
    @State private var pos = 0
    @State private var picked: String? = nil
    @State private var score = 0

    var body: some View {
        let order = SchematicsKit.shuffled(Self.questions, seed: Self.seed + round)
        let q = order[min(pos, order.count - 1)]
        let options = SchematicsKit.shuffled([q.name] + q.wrong, seed: Self.seed * 31 + round * 101 + pos)
        let answered = picked != nil
        let right = picked == q.name
        let last = pos == order.count - 1
        let done = pos + (answered ? 1 : 0)

        let tone: LabNoteTone = !answered ? .neutral : (right ? .good : .bad)
        let noteText = !answered ? "选一个名字。" : "\(right ? "答对了。" : "不对，这是\(q.name)。")\(q.why)"

        return LabCard(
            title: "认符号",
            hint: "看图选名字。答完会告诉你怎么从图上认出来，再点「下一题」。",
            onReset: {
                round = 0
                pos = 0
                picked = nil
                score = 0
            }
        ) {
            LabStage {
                VStack(spacing: 8) {
                    Text("第 \(pos + 1) 题，共 \(order.count) 题：这是什么符号？")
                        .font(.footnote.monospacedDigit())
                        .foregroundStyle(LabTheme.mutedForeground)
                        .multilineTextAlignment(.center)
                    SchematicCanvas(width: 200, height: 100, elements: q.draw)
                        .accessibilityLabel("待辨认的电路符号")
                }
            }

            Divider().overlay(LabTheme.border)
            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 145), spacing: 8)],
                spacing: 8
            ) {
                ForEach(options, id: \.self) { name in
                    optionButton(name: name, question: q, answered: answered, right: right)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)

            LabNote(tone: tone, text: noteText)

            Divider().overlay(LabTheme.border)
            HStack(spacing: 12) {
                Text("得分 \(score) / \(done)\(answered && last ? "，这一轮答完了\(score == order.count ? "，全对" : "")" : "")")
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(LabTheme.mutedForeground)
                Spacer()
                Button {
                    guard answered else { return }
                    if last {
                        round += 1
                        pos = 0
                        score = 0
                    } else {
                        pos += 1
                    }
                    picked = nil
                } label: {
                    Text(last ? "再来一轮" : "下一题")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(answered ? LabTheme.primaryForeground : LabTheme.mutedForeground)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(answered ? LabTheme.primary : LabTheme.muted)
                        .clipShape(RoundedRectangle(cornerRadius: LabTheme.innerRadius))
                }
                .buttonStyle(.plain)
                .disabled(!answered)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
        }
    }

    private func optionButton(name: String, question: SymbolQuestion, answered: Bool, right: Bool) -> some View {
        let isRight = answered && name == question.name
        let isWrong = answered && name == picked && !right
        let disabled = answered && !isRight && !isWrong

        return Button {
            guard !answered else { return }
            picked = name
            if name == question.name {
                score += 1
            }
        } label: {
            HStack(spacing: 8) {
                if isRight {
                    Image(systemName: "checkmark")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(LabTheme.success)
                } else if isWrong {
                    Image(systemName: "xmark")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(LabTheme.destructive)
                }
                Text(name)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(disabled ? LabTheme.faintForeground : LabTheme.foreground)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                isRight ? LabTheme.success.opacity(0.12) :
                (isWrong ? LabTheme.destructive.opacity(0.12) : LabTheme.background)
            )
            .clipShape(RoundedRectangle(cornerRadius: LabTheme.innerRadius))
            .overlay(
                RoundedRectangle(cornerRadius: LabTheme.innerRadius)
                    .stroke(
                        isRight ? LabTheme.success :
                        (isWrong ? LabTheme.destructive : LabTheme.inputBorder),
                        lineWidth: 1
                    )
            )
            .opacity(disabled ? 0.55 : 1.0)
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .sensoryFeedback(
            name == question.name ? .success : .error,
            trigger: picked == name ? (picked ?? "") : ""
        )
    }
}
