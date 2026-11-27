import SwiftUI

struct ReferenceTabView: View {
    @Environment(AppRouter.self) private var router

    var body: some View {
        @Bindable var router = router
        VStack(spacing: 0) {
            Picker("速查分类", selection: $router.referenceSection) {
                ForEach(ReferenceSection.allCases) { sec in
                    Text(sec.rawValue).tag(sec)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, LabTheme.pagePadding)
            .padding(.vertical, 8)

            Divider().overlay(LabTheme.border)

            switch router.referenceSection {
            case .symbols:
                SymbolsView()
            case .glossary:
                GlossaryView()
            }
        }
        .background(LabTheme.background)
        .navigationTitle("速查")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Symbols View (100% parity with `SymbolsPage.tsx`)

struct SymbolSpecItem: Identifiable {
    let name: String
    let designator: String?
    let note: String
    let elements: [SchematicElement]
    var id: String { name }
}

struct SymbolGroupSpec: Identifiable {
    let title: String
    let lessonRoute: String?
    let lessonLabel: String?
    let items: [SymbolSpecItem]
    var id: String { title }
}

enum SymbolCatalog {
    private static let x: CGFloat = 75
    private static let y: CGFloat = 48

    static let groups: [SymbolGroupSpec] = [
        SymbolGroupSpec(
            title: "电阻、电容、电感",
            lessonRoute: "/learn/components",
            lessonLabel: "基本元件",
            items: [
                SymbolSpecItem(name: "电阻", designator: "R", note: "限流、分压、上拉。折线是美标画法。", elements: [.resistor(x: x, y: y)]),
                SymbolSpecItem(name: "电阻（国标）", designator: "R", note: "国标和 IEC 画成一个矩形，意思完全一样。", elements: [.resistor(x: x, y: y, variant: .iec)]),
                SymbolSpecItem(name: "可变电阻", designator: "RV", note: "斜箭头表示阻值可调。", elements: [.resistor(x: x, y: y, variable: true)]),
                SymbolSpecItem(name: "电位器", designator: "RP", note: "三个脚：两端是整只电阻，中间箭头是滑动触点。", elements: [.potentiometer(x: x, y: y + 6)]),
                SymbolSpecItem(name: "电容", designator: "C", note: "两块平行极板，无极性。", elements: [.capacitor(x: x, y: y)]),
                SymbolSpecItem(name: "电解电容", designator: "C", note: "有极性，「+」一侧接高电位，接反会损坏。", elements: [.capacitor(x: x, y: y, polarized: true)]),
                SymbolSpecItem(name: "电感", designator: "L", note: "一串线圈。", elements: [.inductor(x: x, y: y)]),
                SymbolSpecItem(name: "带磁芯电感", designator: "L", note: "两条线表示铁芯或铁氧体磁芯。", elements: [.inductor(x: x, y: y, core: true)]),
                SymbolSpecItem(name: "晶振", designator: "Y", note: "夹在两块极板间的石英晶体，提供精确的时钟频率。", elements: [.crystal(x: x, y: y)]),
                SymbolSpecItem(name: "保险丝", designator: "F", note: "电流过大时熔断，保护后面的电路。", elements: [.fuse(x: x, y: y)]),
            ]
        ),
        SymbolGroupSpec(
            title: "电源与地",
            lessonRoute: "/learn/schematics/reading-schematics",
            lessonLabel: "原理图怎么读",
            items: [
                SymbolSpecItem(name: "电池", designator: "BT", note: "长线是正极，短粗线是负极。", elements: [.battery(x: x, y: y)]),
                SymbolSpecItem(name: "直流电压源", designator: "V", note: "理想电压源，标了正负。", elements: [.source(x: x, y: y, kind: .dc)]),
                SymbolSpecItem(name: "交流电源", designator: "V", note: "圆圈里一个正弦波。", elements: [.source(x: x, y: y, kind: .ac)]),
                SymbolSpecItem(name: "电流源", designator: "I", note: "箭头是电流方向。", elements: [.source(x: x, y: y, kind: .current)]),
                SymbolSpecItem(name: "地", designator: "GND", note: "0 V 参考点。所有画了这个符号的地方都连在一起。", elements: [
                    .wire(points: [CGPoint(x: x, y: y - 22), CGPoint(x: x, y: y - 6)]),
                    .ground(x: x, y: y - 6),
                ]),
                SymbolSpecItem(name: "电源轨", designator: "VCC", note: "一小段横线加名字。同名的电源符号都连在一起。", elements: [
                    .rail(x: x, y: y + 6, label: "3V3"),
                    .wire(points: [CGPoint(x: x, y: y + 6), CGPoint(x: x, y: y + 24)]),
                ]),
            ]
        ),
        SymbolGroupSpec(
            title: "二极管",
            lessonRoute: "/learn/semiconductors/diodes",
            lessonLabel: "二极管",
            items: [
                SymbolSpecItem(name: "二极管", designator: "D", note: "三角形指向电流能通过的方向，竖线一端是负极（阴极）。", elements: [.diode(x: x, y: y, variant: .diode)]),
                SymbolSpecItem(name: "稳压二极管", designator: "D / ZD", note: "竖线两端带折角。反向工作，电压稳定在标称值。", elements: [.diode(x: x, y: y, variant: .zener)]),
                SymbolSpecItem(name: "肖特基二极管", designator: "D", note: "竖线两端弯成 S 形。压降低、速度快。", elements: [.diode(x: x, y: y, variant: .schottky)]),
                SymbolSpecItem(name: "发光二极管", designator: "D / LED", note: "向外的两个箭头表示发光。", elements: [.led(x: x, y: y + 4, glowColor: .red, brightness: 0.9)]),
                SymbolSpecItem(name: "光电二极管", designator: "D", note: "向内的两个箭头表示接收光。", elements: [.diode(x: x, y: y + 4, variant: .photo)]),
            ]
        ),
        SymbolGroupSpec(
            title: "晶体管",
            lessonRoute: "/learn/semiconductors/bjt",
            lessonLabel: "三极管（BJT）",
            items: [
                SymbolSpecItem(name: "NPN 三极管", designator: "Q", note: "箭头在发射极上，朝外。左边是基极，上面是集电极。", elements: [.bjt(x: x - 6, y: y - 3, type: .npn)]),
                SymbolSpecItem(name: "PNP 三极管", designator: "Q", note: "箭头朝里，指向基极。", elements: [.bjt(x: x - 6, y: y - 3, type: .pnp)]),
                SymbolSpecItem(name: "N 沟道 MOSFET", designator: "Q", note: "左边是栅极，上漏极、下源极。箭头指向沟道。", elements: [.mosfet(x: x - 6, y: y - 3, type: .n)]),
                SymbolSpecItem(name: "P 沟道 MOSFET", designator: "Q", note: "箭头背离沟道。", elements: [.mosfet(x: x - 6, y: y - 3, type: .p)]),
            ]
        ),
        SymbolGroupSpec(
            title: "集成电路与逻辑门",
            lessonRoute: "/learn/digital/logic-gates",
            lessonLabel: "逻辑电平与逻辑门",
            items: [
                SymbolSpecItem(name: "运算放大器", designator: "U", note: "三角形：左边两个输入（−、+），右边输出。", elements: [.opAmp(x: x - 2, y: y - 3)]),
                SymbolSpecItem(name: "芯片", designator: "U", note: "其他芯片都画成方框，引脚旁写着名字。", elements: [
                    .chip(spec: ChipSpec(x: x, y: y - 3, w: 96, h: 50, left: ["VCC", "IN"], right: ["OUT", "GND"]), label: "U1")
                ]),
                SymbolSpecItem(name: "与门", designator: "AND", note: "输入全为 1，输出才是 1。", elements: [.gate(x: x, y: y - 4, type: .and)]),
                SymbolSpecItem(name: "或门", designator: "OR", note: "任一输入为 1，输出就是 1。", elements: [.gate(x: x, y: y - 4, type: .or)]),
                SymbolSpecItem(name: "非门", designator: "NOT", note: "输出和输入相反。小圆圈表示取反。", elements: [.gate(x: x, y: y - 4, type: .not)]),
                SymbolSpecItem(name: "与非门", designator: "NAND", note: "与门后面加一个取反的小圆圈。", elements: [.gate(x: x, y: y - 4, type: .nand)]),
                SymbolSpecItem(name: "或非门", designator: "NOR", note: "或门后面加取反。", elements: [.gate(x: x, y: y - 4, type: .nor)]),
                SymbolSpecItem(name: "异或门", designator: "XOR", note: "两个输入不同，输出才是 1。", elements: [.gate(x: x, y: y - 4, type: .xor)]),
            ]
        ),
        SymbolGroupSpec(
            title: "开关、指示与连接",
            lessonRoute: "/learn/schematics/symbols",
            lessonLabel: "原理图符号",
            items: [
                SymbolSpecItem(name: "开关", designator: "SW", note: "杠杆抬起是断开，放平是接通。", elements: [.switchPart(x: x, y: y + 4)]),
                SymbolSpecItem(name: "灯", designator: "HL", note: "圆圈里一个叉。", elements: [.lamp(x: x, y: y, brightness: 0.7)]),
                SymbolSpecItem(name: "电压表", designator: "V", note: "并联在被测元件两端。", elements: [.meter(x: x, y: y, letter: "V")]),
                SymbolSpecItem(name: "电流表", designator: "A", note: "串联在被测支路里。", elements: [.meter(x: x, y: y, letter: "A")]),
                SymbolSpecItem(name: "电机", designator: "M", note: "圆圈里一个 M。", elements: [.meter(x: x, y: y, letter: "M")]),
                SymbolSpecItem(name: "天线", designator: "ANT", note: "射频信号从这里进出。", elements: [.antenna(x: x, y: y + 22)]),
                SymbolSpecItem(name: "连接点", designator: nil, note: "交叉处有实心圆点，表示导线相连。", elements: [
                    .wire(points: [CGPoint(x: x - 34, y: y), CGPoint(x: x + 34, y: y)]),
                    .wire(points: [CGPoint(x: x, y: y - 26), CGPoint(x: x, y: y + 26)]),
                    .junction(x: x, y: y),
                ]),
                SymbolSpecItem(name: "交叉不相连", designator: nil, note: "没有圆点的交叉，两条线只是路过，互不相通。", elements: [
                    .wire(points: [CGPoint(x: x - 34, y: y), CGPoint(x: x + 34, y: y)]),
                    .wire(points: [CGPoint(x: x, y: y - 26), CGPoint(x: x, y: y + 26)]),
                ]),
                SymbolSpecItem(name: "端口 / 测试点", designator: "TP", note: "空心圆圈加名字：信号从这里进出，或留给探头测量。", elements: [
                    .wire(points: [CGPoint(x: x - 34, y: y), CGPoint(x: x - 4, y: y)]),
                    .port(x: x, y: y, label: "OUT"),
                ]),
            ]
        ),
    ]
}

struct SymbolsView: View {
    @Environment(AppRouter.self) private var router

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                ForEach(SymbolCatalog.groups) { group in
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text(group.title)
                                .font(.title3.weight(.semibold))
                                .foregroundStyle(LabTheme.foreground)
                            Spacer()
                            if let route = group.lessonRoute, let label = group.lessonLabel {
                                Button("相关课程：\(label)") {
                                    router.navigate(to: route)
                                }
                                .font(.caption)
                                .foregroundStyle(LabTheme.mutedForeground)
                            }
                        }

                        LazyVGrid(
                            columns: [GridItem(.adaptive(minimum: 155, maximum: 220), spacing: 10)],
                            spacing: 10
                        ) {
                            ForEach(group.items) { item in
                                VStack(alignment: .leading, spacing: 0) {
                                    SchematicCanvas(width: 150, height: 90, elements: item.elements)
                                        .padding(6)
                                        .background(LabTheme.sunken)
                                    Divider().overlay(LabTheme.border)
                                    VStack(alignment: .leading, spacing: 3) {
                                        HStack {
                                            Text(item.name)
                                                .font(.subheadline.weight(.medium))
                                                .foregroundStyle(LabTheme.foreground)
                                            Spacer()
                                            if let des = item.designator {
                                                Text(des)
                                                    .font(.caption2.monospaced())
                                                    .foregroundStyle(LabTheme.faintForeground)
                                            }
                                        }
                                        Text(item.note)
                                            .font(.caption)
                                            .foregroundStyle(LabTheme.mutedForeground)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                    .padding(10)
                                }
                                .background(LabTheme.card)
                                .clipShape(RoundedRectangle(cornerRadius: LabTheme.cornerRadius))
                                .overlay(
                                    RoundedRectangle(cornerRadius: LabTheme.cornerRadius)
                                        .stroke(LabTheme.border, lineWidth: 1)
                                )
                            }
                        }
                    }
                }
            }
            .padding(LabTheme.pagePadding)
        }
    }
}

// MARK: - Glossary View

struct GlossaryView: View {
    @Environment(AppRouter.self) private var router
    private let repo = ContentRepository.shared

    private var filtered: [GlossaryEntry] {
        let q = router.glossaryQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if q.isEmpty { return repo.glossary }
        return repo.glossary.filter {
            $0.term.lowercased().contains(q)
            || ($0.en?.lowercased().contains(q) ?? false)
            || $0.text.lowercased().contains(q)
        }
    }

    var body: some View {
        @Bindable var router = router
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(LabTheme.faintForeground)
                TextField("例如：阻抗、PWM、pull-up", text: $router.glossaryQuery)
                    .textFieldStyle(.plain)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                if !router.glossaryQuery.isEmpty {
                    Button {
                        router.glossaryQuery = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(LabTheme.faintForeground)
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(LabTheme.sunken)
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .padding(.horizontal, LabTheme.pagePadding)
            .padding(.vertical, 10)

            if filtered.isEmpty {
                ContentUnavailableView("没有符合的术语", systemImage: "book.closed", description: Text("换个关键词试试"))
            } else {
                List(filtered) { entry in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text(entry.term)
                                .font(.body.weight(.semibold))
                                .foregroundStyle(LabTheme.foreground)
                            if let en = entry.en {
                                Text(en)
                                    .font(.caption)
                                    .foregroundStyle(LabTheme.faintForeground)
                            }
                        }
                        Text(entry.text)
                            .font(.subheadline)
                            .foregroundStyle(LabTheme.mutedForeground)
                        if let key = entry.lesson, let ref = repo.findLesson(key) {
                            Button {
                                router.navigate(to: "/learn/\(key)")
                            } label: {
                                Text("相关课程：\(ref.lesson.title)")
                                    .font(.caption)
                                    .foregroundStyle(LabTheme.info)
                            }
                            .buttonStyle(.plain)
                            .padding(.top, 2)
                        }
                    }
                    .padding(.vertical, 4)
                }
                .listStyle(.plain)
            }
        }
    }
}
