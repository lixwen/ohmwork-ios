import SwiftUI

struct ToolsListView: View {
    private let repo = ContentRepository.shared

    var body: some View {
        List {
            ForEach(repo.toolGroups) { group in
                Section(group.label) {
                    ForEach(group.tools) { tool in
                        NavigationLink(value: tool) {
                            HStack(spacing: 12) {
                                Image(systemName: tool.sfSymbol)
                                    .font(.body)
                                    .foregroundStyle(LabTheme.mutedForeground)
                                    .frame(width: 24)
                                Text(tool.title)
                                    .font(.body)
                                    .foregroundStyle(LabTheme.foreground)
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("工具箱")
    }
}

struct ToolDetailView: View {
    let tool: ToolMeta
    @Environment(AppRouter.self) private var router
    private let repo = ContentRepository.shared

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if tool.id == "color-code" {
                    WidgetRegistry.view(for: "ColorCodeLab", props: ["keepAs": .string("tools.color-code")])
                } else if let def = ToolCalculators.definitions[tool.id] {
                    ToolCalculatorCard(tool: tool, def: def)
                } else {
                    ContentUnavailableView("暂未支持的公式", systemImage: "wrench")
                }

                if let lessonKey = tool.lesson, let ref = repo.findLesson(lessonKey) {
                    Button {
                        router.navigate(to: "/learn/\(lessonKey)")
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("讲它的课程")
                                    .font(.caption)
                                    .foregroundStyle(LabTheme.faintForeground)
                                Text(ref.lesson.title)
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(LabTheme.foreground)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption)
                                .foregroundStyle(LabTheme.faintForeground)
                        }
                        .padding(14)
                        .background(LabTheme.card)
                        .clipShape(RoundedRectangle(cornerRadius: LabTheme.cornerRadius))
                        .overlay(
                            RoundedRectangle(cornerRadius: LabTheme.cornerRadius)
                                .stroke(LabTheme.border, lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(LabTheme.pagePadding)
        }
        .background(LabTheme.background)
        .navigationTitle(tool.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Tool Calculator Definitions (100% parity with `ToolsPage.tsx`)

struct ToolInputDef: Identifiable {
    let key: String
    let label: String
    let initial: String
    var anySign: Bool = false
    var id: String { key }
}

struct ToolResult: Identifiable {
    let label: String
    let tex: String?
    let value: String
    var id: String { label }
}

struct ToolVariant: Identifiable {
    let id: String
    let label: String
    let inputs: [ToolInputDef]
    let compute: ([String: Double]) -> Result<[ToolResult], ToolComputeError>
}

struct ToolComputeError: Error {
    let message: String
}

struct ToolCalcDef {
    let formulaLatex: String
    let variants: [ToolVariant]
}

enum ToolCalculators {
    static let definitions: [String: ToolCalcDef] = [
        "ohm": ToolCalcDef(
            formulaLatex: #"I = V/R,\quad P = VI"#,
            variants: [
                ToolVariant(
                    id: "i",
                    label: "求电流",
                    inputs: [
                        ToolInputDef(key: "v", label: "电压", initial: "5"),
                        ToolInputDef(key: "r", label: "电阻", initial: "1k"),
                    ],
                    compute: { p in
                        let v = p["v"]!, r = p["r"]!
                        return .success([
                            ToolResult(label: "电流", tex: nil, value: SIFormat.formatSI(v / r, unit: "A")),
                            ToolResult(label: "功率", tex: nil, value: SIFormat.formatSI((v * v) / r, unit: "W")),
                        ])
                    }
                ),
                ToolVariant(
                    id: "v",
                    label: "求电压",
                    inputs: [
                        ToolInputDef(key: "i", label: "电流", initial: "20m"),
                        ToolInputDef(key: "r", label: "电阻", initial: "150"),
                    ],
                    compute: { p in
                        let i = p["i"]!, r = p["r"]!
                        return .success([
                            ToolResult(label: "电压", tex: nil, value: SIFormat.formatSI(i * r, unit: "V")),
                            ToolResult(label: "功率", tex: nil, value: SIFormat.formatSI(i * i * r, unit: "W")),
                        ])
                    }
                ),
                ToolVariant(
                    id: "r",
                    label: "求电阻",
                    inputs: [
                        ToolInputDef(key: "v", label: "电压", initial: "3.3"),
                        ToolInputDef(key: "i", label: "电流", initial: "1m"),
                    ],
                    compute: { p in
                        let v = p["v"]!, i = p["i"]!
                        return .success([
                            ToolResult(label: "电阻", tex: nil, value: SIFormat.formatSI(v / i, unit: "Ω")),
                            ToolResult(label: "功率", tex: nil, value: SIFormat.formatSI(v * i, unit: "W")),
                        ])
                    }
                ),
            ]
        ),
        "led": ToolCalcDef(
            formulaLatex: #"R = (V_s - V_f) / I_f"#,
            variants: [
                ToolVariant(
                    id: "led",
                    label: "",
                    inputs: [
                        ToolInputDef(key: "vs", label: "电源电压", initial: "5"),
                        ToolInputDef(key: "vf", label: "LED 压降 Vf", initial: "2.0"),
                        ToolInputDef(key: "i", label: "目标电流", initial: "10m"),
                    ],
                    compute: { p in
                        let vs = p["vs"]!, vf = p["vf"]!, i = p["i"]!
                        if vs <= vf { return .failure(ToolComputeError(message: "电源电压要高于 LED 压降")) }
                        let exact = (vs - vf) / i
                        let std = CircuitMath.ceilE24(exact)
                        let actual = (vs - vf) / std
                        return .success([
                            ToolResult(label: "计算阻值", tex: nil, value: SIFormat.formatSI(exact, unit: "Ω")),
                            ToolResult(label: "选用标准值（E24）", tex: nil, value: SIFormat.formatSI(std, unit: "Ω")),
                            ToolResult(label: "实际电流", tex: nil, value: SIFormat.formatSI(actual, unit: "A")),
                            ToolResult(label: "电阻功耗", tex: nil, value: SIFormat.formatSI(actual * actual * std, unit: "W")),
                        ])
                    }
                )
            ]
        ),
        "divider": ToolCalcDef(
            formulaLatex: #"V_{\mathrm{out}} = V_{\mathrm{in}} \times \frac{R_2}{R_1 + R_2}"#,
            variants: [
                ToolVariant(
                    id: "out",
                    label: "求输出",
                    inputs: [
                        ToolInputDef(key: "vin", label: "输入电压", initial: "12"),
                        ToolInputDef(key: "r1", label: "上电阻 R1", initial: "30k"),
                        ToolInputDef(key: "r2", label: "下电阻 R2", initial: "10k"),
                    ],
                    compute: { p in
                        let vin = p["vin"]!, r1 = p["r1"]!, r2 = p["r2"]!
                        return .success([
                            ToolResult(label: "输出电压", tex: nil, value: SIFormat.formatSI((vin * r2) / (r1 + r2), unit: "V")),
                            ToolResult(label: "流过分压器的电流", tex: nil, value: SIFormat.formatSI(vin / (r1 + r2), unit: "A")),
                            ToolResult(label: "输出阻抗（R1 ∥ R2）", tex: nil, value: SIFormat.formatSI(CircuitMath.parallel(r1, r2), unit: "Ω")),
                        ])
                    }
                ),
                ToolVariant(
                    id: "pick",
                    label: "选电阻",
                    inputs: [
                        ToolInputDef(key: "vin", label: "输入电压", initial: "12"),
                        ToolInputDef(key: "vout", label: "想要的输出", initial: "3.3"),
                        ToolInputDef(key: "r2", label: "下电阻 R2", initial: "10k"),
                    ],
                    compute: { p in
                        let vin = p["vin"]!, vout = p["vout"]!, r2 = p["r2"]!
                        if vout >= vin { return .failure(ToolComputeError(message: "分压器只能降压，输出要低于输入")) }
                        let exact = r2 * (vin / vout - 1.0)
                        let std = CircuitMath.nearestE(exact, series: .e24)
                        return .success([
                            ToolResult(label: "R1 计算值", tex: nil, value: SIFormat.formatSI(exact, unit: "Ω")),
                            ToolResult(label: "R1 选用标准值（E24）", tex: nil, value: SIFormat.formatSI(std, unit: "Ω")),
                            ToolResult(label: "实际输出", tex: nil, value: SIFormat.formatSI((vin * r2) / (std + r2), unit: "V")),
                        ])
                    }
                ),
            ]
        ),
        "rc": ToolCalcDef(
            formulaLatex: #"\tau = RC,\quad f_c = \frac{1}{2\pi RC}"#,
            variants: [
                ToolVariant(
                    id: "rc",
                    label: "",
                    inputs: [
                        ToolInputDef(key: "r", label: "电阻", initial: "10k"),
                        ToolInputDef(key: "c", label: "电容", initial: "100n"),
                    ],
                    compute: { p in
                        let r = p["r"]!, c = p["c"]!
                        return .success([
                            ToolResult(label: "时间常数 τ", tex: nil, value: SIFormat.formatSI(r * c, unit: "s")),
                            ToolResult(label: "基本充满（5τ）", tex: nil, value: SIFormat.formatSI(5 * r * c, unit: "s")),
                            ToolResult(label: "截止频率", tex: nil, value: SIFormat.formatSI(1.0 / (2.0 * Double.pi * r * c), unit: "Hz")),
                        ])
                    }
                )
            ]
        ),
        "lc": ToolCalcDef(
            formulaLatex: #"f_0 = \frac{1}{2\pi\sqrt{LC}}"#,
            variants: [
                ToolVariant(
                    id: "lc",
                    label: "",
                    inputs: [
                        ToolInputDef(key: "l", label: "电感", initial: "10u"),
                        ToolInputDef(key: "c", label: "电容", initial: "100p"),
                    ],
                    compute: { p in
                        let l = p["l"]!, c = p["c"]!
                        return .success([
                            ToolResult(label: "谐振频率", tex: nil, value: SIFormat.formatSI(1.0 / (2.0 * Double.pi * sqrt(l * c)), unit: "Hz")),
                            ToolResult(label: "特性阻抗 √(L/C)", tex: nil, value: SIFormat.formatSI(sqrt(l / c), unit: "Ω")),
                        ])
                    }
                )
            ]
        ),
        "series-parallel": ToolCalcDef(
            formulaLatex: #"R_s = R_1 + R_2,\quad \frac{1}{R_p} = \frac{1}{R_1} + \frac{1}{R_2}"#,
            variants: [
                ToolVariant(
                    id: "combine",
                    label: "",
                    inputs: [
                        ToolInputDef(key: "r1", label: "R1", initial: "10k"),
                        ToolInputDef(key: "r2", label: "R2", initial: "4.7k"),
                    ],
                    compute: { p in
                        let r1 = p["r1"]!, r2 = p["r2"]!
                        return .success([
                            ToolResult(label: "串联", tex: nil, value: SIFormat.formatSI(r1 + r2, unit: "Ω")),
                            ToolResult(label: "并联", tex: nil, value: SIFormat.formatSI(CircuitMath.parallel(r1, r2), unit: "Ω")),
                        ])
                    }
                )
            ]
        ),
        "battery": ToolCalcDef(
            formulaLatex: #"t = \frac{\mathrm{Capacity}}{\bar{I}}"#,
            variants: [
                ToolVariant(
                    id: "battery",
                    label: "",
                    inputs: [
                        ToolInputDef(key: "cap", label: "容量（mAh）", initial: "2000"),
                        ToolInputDef(key: "i", label: "平均电流", initial: "15m"),
                    ],
                    compute: { p in
                        let cap = p["cap"]!, i = p["i"]!
                        let hours = cap / 1000.0 / i
                        func fmtH(_ h: Double) -> String {
                            if h >= 48 { return "\(SIFormat.sig(h / 24.0)) 天" }
                            if h >= 1 { return "\(SIFormat.sig(h)) 小时" }
                            return "\(SIFormat.sig(h * 60.0)) 分钟"
                        }
                        return .success([
                            ToolResult(label: "理论续航", tex: nil, value: fmtH(hours)),
                            ToolResult(label: "按 80% 可用容量估算", tex: nil, value: fmtH(hours * 0.8)),
                        ])
                    }
                )
            ]
        ),
        "decibel": ToolCalcDef(
            formulaLatex: #"20\log_{10}(V),\quad 10\log_{10}(P),\quad 0\,\mathrm{dBm} = 1\,\mathrm{mW}"#,
            variants: [
                ToolVariant(
                    id: "ratio",
                    label: "倍数 → dB",
                    inputs: [ToolInputDef(key: "x", label: "倍数", initial: "10")],
                    compute: { p in
                        let x = p["x"]!
                        return .success([
                            ToolResult(label: "当作电压比", tex: nil, value: "\(SIFormat.fixed(20.0 * log10(x), decimals: 2)) dB"),
                            ToolResult(label: "当作功率比", tex: nil, value: "\(SIFormat.fixed(10.0 * log10(x), decimals: 2)) dB"),
                        ])
                    }
                ),
                ToolVariant(
                    id: "db",
                    label: "dB → 倍数",
                    inputs: [ToolInputDef(key: "db", label: "分贝值", initial: "-3", anySign: true)],
                    compute: { p in
                        let db = p["db"]!
                        return .success([
                            ToolResult(label: "电压比", tex: nil, value: "\(SIFormat.sig(pow(10.0, db / 20.0), digits: 4)) 倍"),
                            ToolResult(label: "功率比", tex: nil, value: "\(SIFormat.sig(pow(10.0, db / 10.0), digits: 4)) 倍"),
                        ])
                    }
                ),
                ToolVariant(
                    id: "dbm",
                    label: "dBm → 功率",
                    inputs: [ToolInputDef(key: "dbm", label: "功率（dBm）", initial: "20", anySign: true)],
                    compute: { p in
                        let dbm = p["dbm"]!
                        let w = pow(10.0, dbm / 10.0) / 1000.0
                        return .success([
                            ToolResult(label: "功率", tex: nil, value: SIFormat.formatSI(w, unit: "W")),
                            ToolResult(label: "50 Ω 上的有效值电压", tex: nil, value: SIFormat.formatSI(sqrt(w * 50.0), unit: "V")),
                        ])
                    }
                ),
            ]
        ),
        "wavelength": ToolCalcDef(
            formulaLatex: #"\lambda = \frac{c}{f}"#,
            variants: [
                ToolVariant(
                    id: "wave",
                    label: "",
                    inputs: [ToolInputDef(key: "f", label: "频率", initial: "2.4G")],
                    compute: { p in
                        let f = p["f"]!
                        let lam = CircuitMath.speedOfLight / f
                        return .success([
                            ToolResult(label: "波长 λ", tex: nil, value: SIFormat.formatSI(lam, unit: "m")),
                            ToolResult(label: "半波长（偶极子总长）", tex: nil, value: SIFormat.formatSI(lam / 2.0, unit: "m")),
                            ToolResult(label: "四分之一波长（单极子）", tex: nil, value: SIFormat.formatSI(lam / 4.0, unit: "m")),
                        ])
                    }
                )
            ]
        ),
        "adc": ToolCalcDef(
            formulaLatex: #"1\,\mathrm{LSB} = \frac{V_{\mathrm{ref}}}{2^N}"#,
            variants: [
                ToolVariant(
                    id: "adc",
                    label: "",
                    inputs: [
                        ToolInputDef(key: "vref", label: "参考电压", initial: "3.3"),
                        ToolInputDef(key: "bits", label: "位数", initial: "12"),
                    ],
                    compute: { p in
                        let vref = p["vref"]!, bits = p["bits"]!
                        let n = min(32, max(1, Int(bits.rounded())))
                        let steps = pow(2.0, Double(n))
                        let nf = NumberFormatter()
                        nf.numberStyle = .decimal
                        let stepsStr = nf.string(from: NSNumber(value: steps)) ?? "\(Int(steps))"
                        return .success([
                            ToolResult(label: "台阶数", tex: nil, value: stepsStr),
                            ToolResult(label: "每个台阶（1 LSB）", tex: nil, value: SIFormat.formatSI(vref / steps, unit: "V")),
                        ])
                    }
                )
            ]
        ),
        "555": ToolCalcDef(
            formulaLatex: #"f = \frac{1.44}{(R_A + 2R_B) \times C}"#,
            variants: [
                ToolVariant(
                    id: "555",
                    label: "",
                    inputs: [
                        ToolInputDef(key: "ra", label: "RA", initial: "10k"),
                        ToolInputDef(key: "rb", label: "RB", initial: "47k"),
                        ToolInputDef(key: "c", label: "C", initial: "10u"),
                    ],
                    compute: { p in
                        let ra = p["ra"]!, rb = p["rb"]!, c = p["c"]!
                        let high = log(2.0) * (ra + rb) * c
                        let low = log(2.0) * rb * c
                        return .success([
                            ToolResult(label: "频率", tex: nil, value: SIFormat.formatSI(1.0 / (high + low), unit: "Hz")),
                            ToolResult(label: "高电平时间", tex: nil, value: SIFormat.formatSI(high, unit: "s")),
                            ToolResult(label: "低电平时间", tex: nil, value: SIFormat.formatSI(low, unit: "s")),
                            ToolResult(label: "占空比", tex: nil, value: "\(SIFormat.fixed((high / (high + low)) * 100.0, decimals: 1))%"),
                        ])
                    }
                )
            ]
        ),
    ]
}

private struct ToolCalculatorCard: View {
    let tool: ToolMeta
    let def: ToolCalcDef

    @State private var selectedVariantId: String
    @State private var fieldTexts: [String: String]

    init(tool: ToolMeta, def: ToolCalcDef) {
        self.tool = tool
        self.def = def
        _selectedVariantId = State(initialValue: def.variants[0].id)
        var initialTexts: [String: String] = [:]
        for v in def.variants {
            for inp in v.inputs {
                initialTexts["\(v.id).\(inp.key)"] = inp.initial
            }
        }
        _fieldTexts = State(initialValue: initialTexts)
    }

    private var currentVariant: ToolVariant {
        def.variants.first(where: { $0.id == selectedVariantId }) ?? def.variants[0]
    }

    private func resetInputs() {
        selectedVariantId = def.variants[0].id
        var initialTexts: [String: String] = [:]
        for v in def.variants {
            for inp in v.inputs {
                initialTexts["\(v.id).\(inp.key)"] = inp.initial
            }
        }
        fieldTexts = initialTexts
    }

    var body: some View {
        let variant = currentVariant
        var parsedValues: [String: Double] = [:]
        var badKeys: Set<String> = []
        for inp in variant.inputs {
            let txt = fieldTexts["\(variant.id).\(inp.key)"] ?? ""
            let val = SIFormat.parseSI(txt)
            if !val.isFinite || (!inp.anySign && val <= 0) {
                badKeys.insert(inp.key)
            } else {
                parsedValues[inp.key] = val
            }
        }

        let output: Result<[ToolResult], ToolComputeError>? = badKeys.isEmpty ? variant.compute(parsedValues) : nil

        return VStack(alignment: .leading, spacing: 10) {
            Text("输入框认识工程写法：4.7k、100n、2.4G、20mA、4k7 都可以。")
                .font(.footnote)
                .foregroundStyle(LabTheme.mutedForeground)

            LabCard(title: tool.title, onReset: resetInputs) {
                LabStage {
                    NativeMathView(latex: def.formulaLatex, fontSize: 18)
                        .frame(maxWidth: .infinity, alignment: .center)
                }

                LabControls {
                    if def.variants.count > 1 {
                        LabSegmented(
                            selection: $selectedVariantId,
                            options: def.variants.map { ($0.id, $0.label) }
                        )
                    }

                    LazyVGrid(
                        columns: [GridItem(.adaptive(minimum: 130, maximum: 260), spacing: 12)],
                        spacing: 12
                    ) {
                        ForEach(variant.inputs) { inp in
                            let key = "\(variant.id).\(inp.key)"
                            let isBad = badKeys.contains(inp.key)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(inp.label)
                                    .font(.caption)
                                    .foregroundStyle(isBad ? LabTheme.destructive : LabTheme.mutedForeground)
                                TextField(inp.initial, text: Binding(
                                    get: { fieldTexts[key] ?? "" },
                                    set: { fieldTexts[key] = $0 }
                                ))
                                .textFieldStyle(.plain)
                                .font(.body.monospacedDigit())
                                .keyboardType(.numbersAndPunctuation)
                                .autocorrectionDisabled()
                                .textInputAutocapitalization(.never)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 8)
                                .background(LabTheme.sunken)
                                .clipShape(RoundedRectangle(cornerRadius: LabTheme.innerRadius))
                                .overlay(
                                    RoundedRectangle(cornerRadius: LabTheme.innerRadius)
                                        .stroke(isBad ? LabTheme.destructive : LabTheme.inputBorder, lineWidth: 1)
                                )
                            }
                        }
                    }
                }

                switch output {
                case .success(let results):
                    LabReadouts {
                        ForEach(results) { res in
                            LabReadout(label: res.label, value: res.value)
                        }
                    }
                case .failure(let err):
                    LabNote(tone: .warn, text: err.message)
                case .none:
                    LabNote(tone: .bad, text: "请输入有效的正数工程数值（如 4.7k、100n）")
                }
            }
        }
    }
}
