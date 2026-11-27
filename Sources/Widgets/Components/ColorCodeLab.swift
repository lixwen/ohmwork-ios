import SwiftUI
import UIKit

/// Read a resistor's colour bands: pick 4 or 5 bands and a colour for each,
/// get the value, tolerance and whether it is a standard value.
/// Mirrors `ohmwork/src/widgets/components/ColorCodeLab.tsx`.
struct ColorCodeLab: View {
    let keepAs: String?

    enum ColorKey: String, CaseIterable, Codable, Hashable {
        case black, brown, red, orange, yellow, green, blue, violet, grey, white, gold, silver
    }

    enum BandRole: Hashable {
        case first, digit, mult, tol
    }

    enum BandCount: String, CaseIterable, Codable, Hashable {
        case four = "4"
        case five = "5"
    }

    struct BandColor: Hashable, Identifiable {
        let key: ColorKey
        let name: String
        let hex: UInt32
        let digit: Int?
        let exp: Int?
        let tol: Double?

        var id: ColorKey { key }

        var color: Color { Color(hex: hex) }

        /// Original-rendered circular paint swatch for native iOS menus.
        var swatchImage: UIImage {
            let size = CGSize(width: 14, height: 14)
            let renderer = UIGraphicsImageRenderer(size: size)
            let img = renderer.image { ctx in
                let rect = CGRect(origin: .zero, size: size).insetBy(dx: 0.75, dy: 0.75)
                let r = CGFloat((hex >> 16) & 0xFF) / 255.0
                let g = CGFloat((hex >> 8) & 0xFF) / 255.0
                let b = CGFloat(hex & 0xFF) / 255.0
                UIColor(red: r, green: g, blue: b, alpha: 1.0).setFill()
                UIColor.label.withAlphaComponent(0.25).setStroke()
                let path = UIBezierPath(ovalIn: rect)
                path.lineWidth = 1.0
                path.fill()
                path.stroke()
            }
            return img.withRenderingMode(.alwaysOriginal)
        }
    }

    // Standard resistor colour code (IEC 60062). Physical paint colours.
    private static let allColors: [BandColor] = [
        BandColor(key: .black,  name: "黑", hex: 0x1c1c1c, digit: 0, exp: 0,  tol: nil),
        BandColor(key: .brown,  name: "棕", hex: 0x7b4a1e, digit: 1, exp: 1,  tol: 1),
        BandColor(key: .red,    name: "红", hex: 0xd0281e, digit: 2, exp: 2,  tol: 2),
        BandColor(key: .orange, name: "橙", hex: 0xf07f13, digit: 3, exp: 3,  tol: nil),
        BandColor(key: .yellow, name: "黄", hex: 0xf5d10d, digit: 4, exp: 4,  tol: nil),
        BandColor(key: .green,  name: "绿", hex: 0x2e9e4b, digit: 5, exp: 5,  tol: 0.5),
        BandColor(key: .blue,   name: "蓝", hex: 0x2b63c9, digit: 6, exp: 6,  tol: 0.25),
        BandColor(key: .violet, name: "紫", hex: 0x8e44ad, digit: 7, exp: 7,  tol: 0.1),
        BandColor(key: .grey,   name: "灰", hex: 0x8c8c8c, digit: 8, exp: nil, tol: nil),
        BandColor(key: .white,  name: "白", hex: 0xf7f7f7, digit: 9, exp: nil, tol: nil),
        BandColor(key: .gold,   name: "金", hex: 0xc9a227, digit: nil, exp: -1, tol: 5),
        BandColor(key: .silver, name: "银", hex: 0xbfc3c7, digit: nil, exp: -2, tol: 10),
    ]

    private static let byKey: [ColorKey: BandColor] = Dictionary(uniqueKeysWithValues: allColors.map { ($0.key, $0) })

    private static let bodyPaint: [BandCount: Color] = [
        .four: Color(hex: 0xe3cfa4),
        .five: Color(hex: 0x8fbadb),
    ]

    private static let rolesMap: [BandCount: [BandRole]] = [
        .four: [.first, .digit, .mult, .tol],
        .five: [.first, .digit, .digit, .mult, .tol],
    ]

    private static let roleNames: [BandCount: [String]] = [
        .four: ["第一位数字", "第二位数字", "倍率", "精度"],
        .five: ["第一位数字", "第二位数字", "第三位数字", "倍率", "精度"],
    ]

    private static let bandX: [BandCount: [CGFloat]] = [
        .four: [88, 110, 142, 208],
        .five: [84, 104, 124, 154, 208],
    ]

    private static let initial4: [ColorKey] = [.yellow, .violet, .red, .gold]
    private static let initial5: [ColorKey] = [.yellow, .violet, .black, .brown, .brown]

    private static let multText: [Int: String] = [
        -2: "0.01", -1: "0.1", 0: "1", 1: "10", 2: "100",
        3: "1 k", 4: "10 k", 5: "100 k", 6: "1 M", 7: "10 M",
    ]

    private static let e24: [Int] = [
        10, 11, 12, 13, 15, 16, 18, 20, 22, 24, 27, 30,
        33, 36, 39, 43, 47, 51, 56, 62, 68, 75, 82, 91,
    ]

    private static let seriesValues4: [Int] = e24.map { $0 * 10 } + [1000]
    private static let seriesValues5: [Int] = {
        let e96 = (0..<96).map { Int((100.0 * pow(10.0, Double($0) / 96.0)).rounded()) }
        return Array(Set(e96 + e24.map { $0 * 10 } + [1000])).sorted()
    }()

    @State private var count: BandCount
    @State private var bands4: [ColorKey]
    @State private var bands5: [ColorKey]

    init(keepAs: String? = nil) {
        self.keepAs = keepAs
        if let keepAs {
            let savedCount = UserDefaults.standard.string(forKey: "\(keepAs).count").flatMap(BandCount.init(rawValue:)) ?? .four
            let saved4 = (UserDefaults.standard.stringArray(forKey: "\(keepAs).bands4") ?? []).compactMap(ColorKey.init(rawValue:))
            let saved5 = (UserDefaults.standard.stringArray(forKey: "\(keepAs).bands5") ?? []).compactMap(ColorKey.init(rawValue:))
            _count = State(initialValue: savedCount)
            _bands4 = State(initialValue: saved4.count == 4 ? saved4 : Self.initial4)
            _bands5 = State(initialValue: saved5.count == 5 ? saved5 : Self.initial5)
        } else {
            _count = State(initialValue: .four)
            _bands4 = State(initialValue: Self.initial4)
            _bands5 = State(initialValue: Self.initial5)
        }
    }

    private func allowed(for role: BandRole) -> [BandColor] {
        switch role {
        case .first:
            return Self.allColors.filter { ($0.digit ?? 0) > 0 }
        case .digit:
            return Self.allColors.filter { $0.digit != nil }
        case .mult:
            let neg = Self.allColors.filter { ($0.exp ?? 0) < 0 && $0.exp != nil }.reversed()
            let pos = Self.allColors.filter { ($0.exp ?? -1) >= 0 && $0.exp != nil }
            return Array(neg) + pos
        case .tol:
            return Self.allColors.filter { $0.tol != nil }.sorted { ($0.tol ?? 0) < ($1.tol ?? 0) }
        }
    }

    private func formatTol(_ tol: Double) -> String {
        SIFormat.sig(tol, digits: 3)
    }

    private func meaning(_ band: BandColor, role: BandRole) -> String {
        switch role {
        case .mult:
            return "×\(Self.multText[band.exp ?? 0] ?? "1")"
        case .tol:
            return "±\(formatTol(band.tol ?? 0))%"
        case .first, .digit:
            return "\(band.digit ?? 0)"
        }
    }

    private func scale10(_ n: Int, _ exp: Int) -> Double {
        exp >= 0 ? Double(n) * pow(10.0, Double(exp)) : Double(n) / pow(10.0, Double(-exp))
    }

    private var activeKeys: [ColorKey] {
        count == .four ? bands4 : bands5
    }

    private func setBand(index: Int, key: ColorKey) {
        if count == .four {
            bands4[index] = key
        } else {
            bands5[index] = key
        }
        persist()
    }

    private func persist() {
        guard let keepAs else { return }
        UserDefaults.standard.set(count.rawValue, forKey: "\(keepAs).count")
        UserDefaults.standard.set(bands4.map(\.rawValue), forKey: "\(keepAs).bands4")
        UserDefaults.standard.set(bands5.map(\.rawValue), forKey: "\(keepAs).bands5")
    }

    var body: some View {
        let roles = Self.rolesMap[count] ?? []
        let roleNames = Self.roleNames[count] ?? []
        let xs = Self.bandX[count] ?? []
        let bands = activeKeys.compactMap { Self.byKey[$0] }

        let nDigits = roles.count - 2
        let digits = bands.prefix(nDigits).reduce(0) { $0 * 10 + ($1.digit ?? 0) }
        let exp = bands[nDigits].exp ?? 0
        let tol = bands[nDigits + 1].tol ?? 0
        let value = scale10(digits, exp)
        let lo = value * (1.0 - tol / 100.0)
        let hi = value * (1.0 + tol / 100.0)

        let seriesName = count == .four ? "E24" : "E24 / E96"
        let seriesValues = count == .four ? Self.seriesValues4 : Self.seriesValues5
        let sig3 = count == .four ? digits * 10 : digits
        let exp3 = count == .four ? exp - 1 : exp
        let standard = seriesValues.contains(sig3)
        let below = seriesValues.reversed().first { $0 < sig3 } ?? seriesValues.first ?? 100
        let above = seriesValues.first { $0 > sig3 } ?? seriesValues.last ?? 1000

        let multStr = Self.multText[exp] ?? "1"
        let sumText = "\(digits) × \(multStr) = \(SIFormat.formatSI(value, unit: "Ω"))"

        LabCard(
            title: "色环读数器",
            hint: "先选 4 环还是 5 环，再给每一环选颜色。试着拼出 5 kΩ，看看会怎样。",
            onReset: {
                count = .four
                bands4 = Self.initial4
                bands5 = Self.initial5
                persist()
            }
        ) {
            LabStage {
                SchematicCanvas(width: 300, height: 130) {
                    SchematicElement.label(x: 62, y: 24, text: "从色环密的一端读起 →", anchor: .start, muted: true)

                    // Leads
                    SchematicElement.customPath(
                        path: {
                            var p = Path()
                            p.move(to: CGPoint(x: 12, y: 60)); p.addLine(to: CGPoint(x: 62, y: 60))
                            p.move(to: CGPoint(x: 238, y: 60)); p.addLine(to: CGPoint(x: 288, y: 60))
                            return p
                        }(),
                        stroke: LabTheme.foreground,
                        lineWidth: 3
                    )

                    // Body fill
                    SchematicElement.box(
                        x: 62, y: 38, w: 176, h: 44,
                        cornerRadius: 14,
                        fill: Self.bodyPaint[count],
                        stroke: nil
                    )

                    // Colour bands
                    for (i, c) in bands.enumerated() {
                        SchematicElement.box(
                            x: xs[i] - 6.5, y: 38.5, w: 13, h: 43,
                            cornerRadius: 0,
                            fill: c.color,
                            stroke: LabTheme.foreground.opacity(0.45),
                            lineWidth: 0.75
                        )
                    }

                    // Body outline
                    SchematicElement.box(
                        x: 62, y: 38, w: 176, h: 44,
                        cornerRadius: 14,
                        fill: nil,
                        stroke: LabTheme.foreground,
                        lineWidth: 1.75
                    )

                    // Colour name and meaning under each band
                    for (i, c) in bands.enumerated() {
                        SchematicElement.label(x: xs[i], y: 102, text: c.name)
                        SchematicElement.label(x: xs[i], y: 118, text: meaning(c, role: roles[i]), muted: true)
                    }
                }
                .accessibilityLabel("一只 \(count.rawValue) 环电阻，色环依次是\(bands.map(\.name).joined(separator: "、"))")
            }

            LabControls {
                LabSegmented(
                    "色环数",
                    selection: Binding(
                        get: { count },
                        set: { newCount in
                            count = newCount
                            persist()
                        }
                    ),
                    options: [(.four, "4 环"), (.five, "5 环")]
                )

                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: 130, maximum: 220), alignment: .leading)],
                    alignment: .leading,
                    spacing: 10
                ) {
                    ForEach(Array(roles.enumerated()), id: \.offset) { idx, role in
                        let current = bands[idx]
                        VStack(alignment: .leading, spacing: 5) {
                            Text("第 \(idx + 1) 环 · \(roleNames[idx])")
                                .font(.caption)
                                .foregroundStyle(LabTheme.mutedForeground)

                            Menu {
                                ForEach(allowed(for: role)) { option in
                                    Button {
                                        setBand(index: idx, key: option.key)
                                    } label: {
                                        Label {
                                            Text("\(option.name)  \(meaning(option, role: role))")
                                        } icon: {
                                            Image(uiImage: option.swatchImage)
                                        }
                                    }
                                }
                            } label: {
                                HStack(spacing: 7) {
                                    Circle()
                                        .fill(current.color)
                                        .frame(width: 12, height: 12)
                                        .overlay(Circle().stroke(LabTheme.inputBorder, lineWidth: 1))
                                    Text(current.name)
                                        .font(.subheadline)
                                        .foregroundStyle(LabTheme.foreground)
                                    Text(meaning(current, role: role))
                                        .font(.subheadline.monospacedDigit())
                                        .foregroundStyle(LabTheme.mutedForeground)
                                    Spacer(minLength: 4)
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
                            .accessibilityLabel("第 \(idx + 1) 环的颜色")
                        }
                    }
                }
            }

            LabReadouts {
                LabReadout(label: "阻值", value: SIFormat.formatSI(value, unit: "Ω"))
                LabReadout(label: "精度", value: "±\(formatTol(tol))%")
                LabReadout(
                    label: "合格范围",
                    value: "\(SIFormat.formatSI(lo, unit: "Ω", digits: 4)) – \(SIFormat.formatSI(hi, unit: "Ω", digits: 4))"
                )
                LabReadout(label: "\(seriesName) 标准值", value: standard ? "是" : "不是")
            }

            if standard {
                LabNote(
                    tone: .good,
                    text: "\(sumText)，精度 ±\(formatTol(tol))%：实测落在 \(SIFormat.formatSI(lo, unit: "Ω", digits: 4)) 到 \(SIFormat.formatSI(hi, unit: "Ω", digits: 4)) 之间都算合格。它是 \(seriesName) 系列的标准值，买得到。"
                )
            } else {
                LabNote(
                    tone: .warn,
                    text: "\(sumText)。读法没错，但它不在 \(seriesName) 系列里，市面上基本买不到。最接近的标准值是 \(SIFormat.formatSI(scale10(below, exp3), unit: "Ω")) 和 \(SIFormat.formatSI(scale10(above, exp3), unit: "Ω"))。"
                )
            }
        }
    }
}
