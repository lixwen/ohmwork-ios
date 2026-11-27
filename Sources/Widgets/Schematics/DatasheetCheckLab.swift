import SwiftUI

/// Three design conditions against a teaching datasheet: absolute maximum,
/// recommended range, dropout, current and junction temperature.
/// Mirrors `ohmwork/src/widgets/schematics/DatasheetCheckLab.tsx`.
struct DatasheetCheckLab: View {
    private enum Basis: String, Hashable {
        case max, typ
    }

    private enum CheckStatus {
        case pass, warn, fail

        var label: String {
            switch self {
            case .pass: return "通过"
            case .warn: return "注意"
            case .fail: return "不通过"
            }
        }

        var color: Color {
            switch self {
            case .pass: return LabTheme.success
            case .warn: return LabTheme.warning
            case .fail: return LabTheme.destructive
            }
        }

        var iconName: String {
            switch self {
            case .pass: return "checkmark.circle"
            case .warn: return "exclamationmark.triangle"
            case .fail: return "xmark.circle"
            }
        }
    }

    private struct CheckItem {
        let title: String
        let status: CheckStatus
        let detail: String
    }

    private struct EvalResult {
        let vdo: Double
        let iq: Double
        let headroom: Double
        let vout: Double
        let p: Double
        let tj: Double
    }

    private static let absVinMax: Double = 15
    private static let absTjMax: Double = 150
    private static let recVinMin: Double = 4.75
    private static let recVinMax: Double = 12
    private static let recIoutMax: Double = 0.8
    private static let recTjMax: Double = 125
    private static let specVout: Double = 3.3
    private static let dropoutLowI: Double = 0.1
    private static let dropoutHighI: Double = 0.8
    private static let dropoutTyp: (Double, Double) = (1.0, 1.1)
    private static let dropoutMax: (Double, Double) = (1.15, 1.3)
    private static let iqTyp: Double = 0.005
    private static let iqMax: Double = 0.01
    private static let ilimMin: Double = 0.9
    private static let thetaJA: Double = 90

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @State private var vin: Double = 5
    @State private var iout: Double = 0.5
    @State private var ta: Double = 40
    @State private var basis: Basis = .max

    private static func dropoutAt(i: Double, basis: Basis) -> Double {
        let (a, b) = basis == .max ? dropoutMax : dropoutTyp
        let t = min(1.0, max(0.0, (i - dropoutLowI) / (dropoutHighI - dropoutLowI)))
        return a + (b - a) * t
    }

    private static func evaluate(vin: Double, iout: Double, ta: Double, basis: Basis) -> EvalResult {
        let vdo = dropoutAt(i: iout, basis: basis)
        let iq = basis == .max ? iqMax : iqTyp
        let headroom = vin - specVout - vdo
        let vout = max(0.0, min(specVout, vin - vdo))
        let p = max(0.0, vin - vout) * iout + vin * iq
        let tj = ta + p * thetaJA
        return EvalResult(vdo: vdo, iq: iq, headroom: headroom, vout: vout, p: p, tj: tj)
    }

    var body: some View {
        let r = Self.evaluate(vin: vin, iout: iout, ta: ta, basis: basis)
        let worst = Self.evaluate(vin: vin, iout: iout, ta: ta, basis: .max)
        let checks = buildChecks(r: r)

        let fails = checks.filter { $0.status == .fail }.count
        let warns = checks.filter { $0.status == .warn }.count
        let hidden = basis == .typ && (worst.headroom < 0 || worst.tj > Self.recTjMax) && r.headroom >= 0 && r.tj <= Self.recTjMax
        let tone: LabNoteTone = fails > 0 ? .bad : (warns > 0 || hidden ? .warn : .good)
        let note = buildNote(fails: fails, warns: warns, hidden: hidden, r: r)

        return LabCard(
            title: "对着数据手册查设计",
            hint: "拖动设计条件，下面五项检查会实时更新。再把「按哪个值设计」切到典型值，比较一下。",
            onReset: {
                vin = 5
                iout = 0.5
                ta = 40
                basis = .max
            }
        ) {
            LabStage {
                VStack(alignment: .leading, spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("OW1117-3.3 低压差线性稳压器")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(LabTheme.foreground)
                        Text("教学用的虚构器件，参数仿照 AMS1117 这一类芯片")
                            .font(.caption)
                            .foregroundStyle(LabTheme.mutedForeground)
                    }
                    datasheetGrid
                }
            }

            LabControls {
                LabSlider(label: "输入电压 VIN", value: $vin, min: 3, max: 18, step: 0.1, unit: "V", color: LabTheme.Trace.voltage)
                LabSlider(label: "负载电流 IOUT", value: $iout, min: 0, max: 1.2, step: 0.01, unit: "A", color: LabTheme.Trace.current)
                LabSlider(
                    label: "环境温度 TA",
                    value: $ta,
                    min: -40,
                    max: 85,
                    step: 1,
                    format: { "\(SIFormat.fixed($0, decimals: 0)) °C" }
                )
                LabSegmented(
                    "按哪个值设计",
                    selection: $basis,
                    options: [
                        (.max, "最大值（最坏情况）"),
                        (.typ, "典型值"),
                    ]
                )
            }

            Divider().overlay(LabTheme.border)
            VStack(spacing: 0) {
                ForEach(Array(checks.enumerated()), id: \.offset) { idx, item in
                    if idx > 0 {
                        Divider().overlay(LabTheme.border)
                    }
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: item.status.iconName)
                            .font(.subheadline)
                            .foregroundStyle(item.status.color)
                            .padding(.top, 2)
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text(item.title)
                                    .font(.footnote.weight(.medium))
                                    .foregroundStyle(LabTheme.foreground)
                                Text(item.status.label)
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(item.status.color)
                            }
                            Text(item.detail)
                                .font(.footnote)
                                .foregroundStyle(LabTheme.mutedForeground)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.vertical, 8)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 4)

            LabReadouts {
                LabReadout(
                    label: "稳压器发热 P",
                    value: SIFormat.formatSI(r.p, unit: "W"),
                    color: LabTheme.Trace.power,
                    sub: "(VIN − VOUT) × IOUT + VIN × IQ"
                )
                LabReadout(
                    label: "结温 TJ",
                    value: "\(SIFormat.fixed(r.tj, decimals: 0)) °C",
                    color: LabTheme.Trace.power
                )
                LabReadout(
                    label: "压差余量",
                    value: "\(SIFormat.fixed(r.headroom, decimals: 2)) V",
                    sub: "压差按 \(SIFormat.fixed(r.vdo, decimals: 2)) V 算"
                )
            }

            LabNote(tone: tone, text: note)
        }
    }

    @ViewBuilder
    private var datasheetGrid: some View {
        let cols = horizontalSizeClass == .regular
            ? [GridItem(.flexible(), spacing: 12, alignment: .top), GridItem(.flexible(), spacing: 12, alignment: .top)]
            : [GridItem(.flexible(), alignment: .top)]

        LazyVGrid(columns: cols, spacing: 12) {
            specTable(
                title: "极限参数（超过可能损坏）",
                head: ["参数", "最小", "最大"],
                rows: [
                    ["输入电压 VIN", "", "15 V"],
                    ["结温 TJ", "", "150 °C"],
                    ["存储温度", "−65 °C", "150 °C"],
                ]
            )
            specTable(
                title: "推荐工作条件",
                head: ["参数", "最小", "最大"],
                rows: [
                    ["输入电压 VIN", "4.75 V", "12 V"],
                    ["输出电流 IOUT", "0", "800 mA"],
                    ["结温 TJ", "−40 °C", "125 °C"],
                ]
            )
            specTable(
                title: "电气特性（TJ = 25 °C）",
                head: ["参数（条件）", "最小", "典型", "最大"],
                rows: [
                    ["输出电压（10 mA）", "3.267 V", "3.300 V", "3.333 V"],
                    ["压差（100 mA）", "", "1.00 V", "1.15 V"],
                    ["压差（800 mA）", "", "1.10 V", "1.30 V"],
                    ["静态电流", "", "5 mA", "10 mA"],
                    ["限流", "0.9 A", "1.2 A", ""],
                ]
            )
            specTable(
                title: "热特性",
                head: ["参数（条件）", "典型"],
                rows: [
                    ["热阻 θJA（SOT-223，标准测试板）", "90 °C/W"],
                ]
            )
        }
    }

    private func specTable(title: String, head: [String], rows: [[String]]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption.weight(.medium))
                .foregroundStyle(LabTheme.mutedForeground)
            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    ForEach(Array(head.enumerated()), id: \.offset) { idx, h in
                        Text(h)
                            .font(.caption)
                            .foregroundStyle(LabTheme.faintForeground)
                            .frame(maxWidth: idx == 0 ? .infinity : nil, alignment: idx == 0 ? .leading : .trailing)
                            .frame(minWidth: idx == 0 ? nil : 48, alignment: .trailing)
                    }
                }
                .padding(.vertical, 5)

                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    Divider().overlay(LabTheme.border)
                    HStack(spacing: 8) {
                        ForEach(Array(row.enumerated()), id: \.offset) { ci, cell in
                            Text(cell)
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(LabTheme.foreground)
                                .frame(maxWidth: ci == 0 ? .infinity : nil, alignment: ci == 0 ? .leading : .trailing)
                                .frame(minWidth: ci == 0 ? nil : 48, alignment: .trailing)
                        }
                    }
                    .padding(.vertical, 5)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 3)
            .background(LabTheme.background)
            .clipShape(RoundedRectangle(cornerRadius: LabTheme.innerRadius))
            .overlay(
                RoundedRectangle(cornerRadius: LabTheme.innerRadius)
                    .stroke(LabTheme.border, lineWidth: 1)
            )
        }
    }

    private func buildChecks(r: EvalResult) -> [CheckItem] {
        let vinLimitDetail = vin > Self.absVinMax
            ? "输入 \(SIFormat.fixed(vin, decimals: 1)) V 超过极限 15 V，芯片可能当场损坏。"
            : "输入 \(SIFormat.fixed(vin, decimals: 1)) V，离极限还有 \(SIFormat.fixed(Self.absVinMax - vin, decimals: 1)) V。"

        let recRangeDetail: String
        if vin > Self.recVinMax {
            recRangeDetail = "超出推荐范围：芯片不一定坏，但手册不保证它的各项指标。"
        } else if vin < Self.recVinMin {
            recRangeDetail = "低于推荐下限：手册不保证输出能稳在 3.3 V。"
        } else {
            recRangeDetail = "在推荐范围内，电气特性表里的数字都算数。"
        }

        let dropoutDetail = r.headroom >= 0
            ? "输入比 3.3 V 高 \(SIFormat.fixed(vin - Self.specVout, decimals: 2)) V，\(basis == .max ? "最坏" : "典型")压差 \(SIFormat.fixed(r.vdo, decimals: 2)) V，还剩 \(SIFormat.fixed(r.headroom, decimals: 2)) V 余量。"
            : "需要至少 \(SIFormat.fixed(Self.specVout + r.vdo, decimals: 2)) V 输入，输出只能跟到约 \(SIFormat.fixed(r.vout, decimals: 2)) V。"

        let ioutStatus: CheckStatus = iout >= Self.ilimMin ? .fail : (iout > Self.recIoutMax ? .warn : .pass)
        let ioutDetail: String
        if iout >= Self.ilimMin {
            ioutDetail = "\(SIFormat.formatSI(iout, unit: "A")) 到了限流的最小值 0.9 A：有的芯片会开始限流，输出电压往下掉。按典型值 1.2 A 设计是在赌运气。"
        } else if iout > Self.recIoutMax {
            ioutDetail = "\(SIFormat.formatSI(iout, unit: "A")) 超出推荐范围，但还没到限流的最小值 0.9 A。"
        } else {
            ioutDetail = "\(SIFormat.formatSI(iout, unit: "A"))，在推荐范围内。"
        }

        let tjStatus: CheckStatus = r.tj > Self.absTjMax ? .fail : (r.tj > Self.recTjMax ? .warn : .pass)
        let tjSuffix: String
        if r.tj > Self.absTjMax {
            tjSuffix = "超过极限参数里的 150 °C：会触发过热保护，甚至损坏。"
        } else if r.tj > Self.recTjMax {
            tjSuffix = "超出推荐范围，寿命缩短，离极限很近。"
        } else {
            tjSuffix = "余量 \(SIFormat.fixed(Self.recTjMax - r.tj, decimals: 0)) °C。"
        }
        let tjDetail = "TJ = \(SIFormat.fixed(ta, decimals: 0)) °C + \(SIFormat.fixed(r.p, decimals: 2)) W × 90 °C/W ≈ \(SIFormat.fixed(r.tj, decimals: 0)) °C。\(tjSuffix)"

        return [
            CheckItem(title: "输入电压 ≤ 极限参数 15 V", status: vin > Self.absVinMax ? .fail : .pass, detail: vinLimitDetail),
            CheckItem(title: "输入电压在推荐范围 4.75–12 V 内", status: (vin < Self.recVinMin || vin > Self.recVinMax) ? .warn : .pass, detail: recRangeDetail),
            CheckItem(title: "压差够不够（按\(basis == .max ? "最大值" : "典型值")）", status: r.headroom >= 0 ? .pass : .fail, detail: dropoutDetail),
            CheckItem(title: "输出电流 ≤ 推荐的 800 mA", status: ioutStatus, detail: ioutDetail),
            CheckItem(title: "结温 ≤ 推荐的 125 °C", status: tjStatus, detail: tjDetail),
        ]
    }

    private func buildNote(fails: Int, warns: Int, hidden: Bool, r: EvalResult) -> String {
        if hidden {
            return "按典型值算，压差和结温看着都够。但典型值不保证：切回「最大值」，同样的条件就不够了。设计要按最坏情况。"
        }
        if fails > 0 {
            return "\(fails) 项不通过\(warns > 0 ? "，\(warns) 项要注意" : "")。这个设计不能用：降低输入电压、减小电流，或者换一颗更合适的稳压器。"
        }
        if warns > 0 {
            return "没有硬伤，但 \(warns) 项超出了推荐范围。手册只在推荐范围内保证性能，量产前要留出余量。"
        }
        if basis == .max {
            let marginNote = r.tj > Self.recTjMax - 10
                ? "，不过结温只剩 \(SIFormat.fixed(Self.recTjMax - r.tj, decimals: 0)) °C 余量，夏天机箱里会更热"
                : ""
            return "按最坏情况算，全部通过\(marginNote)。"
        }
        return "按典型值算全部通过。最好再切到「最大值」核对一遍。"
    }
}
