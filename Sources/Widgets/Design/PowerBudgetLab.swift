import SwiftUI

/// Duty-cycled loads on a small battery: who eats the average current, and how long the cell lasts.
/// Mirrors `ohmwork/src/widgets/design/PowerBudgetLab.tsx`.
struct PowerBudgetLab: View {
    private static let mcuRun = 5e-3
    private static let mcuSleep = 2e-6
    private static let sensorRun = 1e-3
    private static let sensorIdle = 0.2e-6
    private static let oledRun = 15e-3
    private static let oledIdle = 10e-6
    private static let radioRun = 80e-3
    private static let radioIdle = 5e-6
    private static let ledRun = 2e-3

    private struct BatteryOption: Hashable, Identifiable {
        let id: String
        let label: String
        let name: String
        let mah: Double
        let pulse: Double
    }

    private static let batteries: [BatteryOption] = [
        // a coin cell's internal resistance (ten ohms and up) limits the pulse it can deliver
        BatteryOption(id: "cr2032", label: "CR2032 纽扣电池（约 220 mAh）", name: "CR2032", mah: 220, pulse: 15e-3),
        BatteryOption(id: "aa", label: "两节 5 号电池（约 2500 mAh）", name: "两节 5 号电池", mah: 2500, pulse: .infinity),
        BatteryOption(id: "18650", label: "18650 锂电池（约 2600 mAh）", name: "18650", mah: 2600, pulse: .infinity),
    ]

    private enum LoadId: String, Hashable {
        case mcu, sensor, oled, radio, led
    }

    private struct LoadRow: Identifiable {
        let id: LoadId
        let name: String
        let on: Bool
        /// Share of the average current spent working / idling, in amps.
        let work: Double
        let idle: Double
        /// Current while working, for the peak.
        let peak: Double
    }

    @State private var period: Double = 60
    @State private var tOn: Double = 0.2
    @State private var battery: String = "cr2032"
    @State private var sleep: Bool = true
    @State private var sensor: Bool = true
    @State private var oled: Bool = false
    @State private var radio: Bool = false
    @State private var led: Bool = false

    private static func duration(_ hours: Double) -> String {
        if hours < 1 { return "\(SIFormat.sig(hours * 60, digits: 2)) 分钟" }
        if hours < 72 { return "\(SIFormat.sig(hours, digits: 3)) 小时" }
        let days = hours / 24
        if days < 730 { return "\(SIFormat.sig(days, digits: 3)) 天" }
        return "\(SIFormat.sig(days / 365, digits: 3)) 年"
    }

    private static func fmtPeriod(_ s: Double) -> String {
        if s < 60 { return "\(SIFormat.sig(s, digits: 3)) s" }
        if s < 3600 { return "\(SIFormat.sig(s / 60, digits: 3)) 分钟" }
        return "\(SIFormat.sig(s / 3600, digits: 3)) 小时"
    }

    var body: some View {
        let d = min(1.0, tOn / period)
        let rows: [LoadRow] = [
            LoadRow(
                id: .mcu,
                name: "单片机",
                on: true,
                work: sleep ? Self.mcuRun * d : Self.mcuRun,
                idle: sleep ? Self.mcuSleep * (1 - d) : 0,
                peak: Self.mcuRun
            ),
            LoadRow(
                id: .sensor,
                name: "温湿度传感器",
                on: sensor,
                work: Self.sensorRun * d,
                idle: Self.sensorIdle * (1 - d),
                peak: Self.sensorRun
            ),
            LoadRow(
                id: .oled,
                name: "OLED 屏幕",
                on: oled,
                work: Self.oledRun * d,
                idle: Self.oledIdle * (1 - d),
                peak: Self.oledRun
            ),
            LoadRow(
                id: .radio,
                name: "无线模块",
                on: radio,
                work: Self.radioRun * d,
                idle: Self.radioIdle * (1 - d),
                peak: Self.radioRun
            ),
            LoadRow(
                id: .led,
                name: "电源指示灯",
                on: led,
                work: Self.ledRun,
                idle: 0,
                peak: Self.ledRun
            ),
        ]

        let active = rows.filter(\.on)
        let avg = active.reduce(0.0) { $0 + $1.work + $1.idle }
        let peak = active.reduce(0.0) { $0 + $1.peak }
        let idleShare = avg > 0 ? active.reduce(0.0) { $0 + $1.idle } / avg : 0
        let cell = Self.batteries.first { $0.id == battery } ?? Self.batteries[0]
        let hours = avg > 0 ? cell.mah / (avg * 1000) : .infinity
        let top = active.reduce(active[0]) { best, r in
            (r.work + r.idle > best.work + best.idle) ? r : best
        }
        let share = SIFormat.percent(avg > 0 ? (top.work + top.idle) / avg : 0)

        let (tone, note) = buildNote(
            hours: hours,
            peak: peak,
            cell: cell,
            top: top,
            share: share,
            idleShare: idleShare
        )

        return LabCard(
            title: "温湿度记录器的功耗预算",
            hint: "开关各个模块，调唤醒间隔和每次工作多久，看平均电流和续航怎么变。电流取的是典型量级。",
            onReset: {
                period = 60
                tOn = 0.2
                battery = "cr2032"
                sleep = true
                sensor = true
                oled = false
                radio = false
                led = false
            }
        ) {
            LabStage {
                ShareBars(rows: rows, total: avg)
            }

            LabControls {
                LabSlider(
                    label: "每隔多久醒来一次",
                    value: $period,
                    min: 1,
                    max: 3600,
                    format: Self.fmtPeriod,
                    log: true
                )
                LabSlider(
                    label: "每次醒来工作多久",
                    value: $tOn,
                    min: 0.01,
                    max: 5,
                    unit: "s",
                    log: true
                )

                VStack(alignment: .leading, spacing: 5) {
                    Text("电池")
                        .font(.caption)
                        .foregroundStyle(LabTheme.mutedForeground)
                    Menu {
                        ForEach(Self.batteries) { opt in
                            Button {
                                battery = opt.id
                            } label: {
                                if opt.id == battery {
                                    Label(opt.label, systemImage: "checkmark")
                                } else {
                                    Text(opt.label)
                                }
                            }
                        }
                    } label: {
                        HStack {
                            Text(cell.label)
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
                }

                switchWithHint(label: "单片机空闲时休眠", hint: "运行 5 mA，休眠 2 μA", isOn: $sleep)
                switchWithHint(label: "温湿度传感器", hint: "测量 1 mA，待机 0.2 μA", isOn: $sensor)
                switchWithHint(label: "OLED 屏幕（醒来时点亮）", hint: "点亮 15 mA，熄灭 10 μA", isOn: $oled)
                switchWithHint(label: "无线模块（醒来时联网）", hint: "收发 80 mA，休眠 5 μA（Wi-Fi 的量级）", isOn: $radio)
                switchWithHint(label: "电源指示灯（常亮）", hint: "2 mA，一直亮着", isOn: $led)
            }

            LabReadouts {
                LabReadout(
                    label: "醒着的时间占比",
                    value: SIFormat.percent(d, decimals: d < 0.1 ? 2 : 0)
                )
                LabReadout(
                    label: "平均电流",
                    value: SIFormat.formatSI(avg, unit: "A"),
                    color: LabTheme.Trace.current
                )
                LabReadout(
                    label: "醒来时的峰值电流",
                    value: SIFormat.formatSI(peak, unit: "A")
                )
                LabReadout(
                    label: "续航（\(cell.name)）",
                    value: Self.duration(hours),
                    sub: "留三成余量：\(Self.duration(hours * 0.7))"
                )
            }

            LabNote(tone: tone, text: note)
        }
    }

    private func switchWithHint(label: String, hint: String, isOn: Binding<Bool>) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            LabToggle(label: label, isOn: isOn)
            Text(hint)
                .font(.caption)
                .foregroundStyle(LabTheme.mutedForeground)
        }
    }

    private func buildNote(
        hours: Double,
        peak: Double,
        cell: BatteryOption,
        top: LoadRow,
        share: String,
        idleShare: Double
    ) -> (LabNoteTone, String) {
        var tone: LabNoteTone = hours >= 365 * 24 ? .good : .neutral
        var note: String

        if peak > cell.pulse {
            tone = .bad
            note = "醒来时的峰值电流有 \(SIFormat.formatSI(peak, unit: "A"))。纽扣电池的内阻有十几欧以上，一般只供得出十几毫安的脉冲；电流再大，电压就被拉垮，单片机直接复位。要么换电池，要么关掉大电流的模块。"
        } else if top.id == .mcu && !sleep {
            tone = .warn
            note = "单片机一直醒着，光它自己就要 5 mA，占平均电流的 \(share)。让它在两次测量之间休眠，是电池供电设计的第一步。"
        } else if top.id == .led {
            tone = .warn
            note = "一颗常亮的指示灯要 2 mA，是单片机休眠电流的 1000 倍，占了平均电流的 \(share)。电池供电的板子上，指示灯只在需要时闪一下。"
        } else if top.id == .radio {
            note = "无线模块每次只工作 \(SIFormat.formatSI(tOn, unit: "s"))，却占了平均电流的 \(share)。攒几次数据再一起发，或者缩短每次联网的时间，续航马上变长。"
        } else if top.id == .oled {
            note = "屏幕点亮时要 15 mA，占平均电流的 \(share)。平时让它熄灭，有人按键时再亮几秒。"
        } else if idleShare > 0.5 {
            note = "现在大半的电花在待机上（占 \(SIFormat.percent(idleShare))）。再拉长唤醒间隔也省不了多少，该盯的是每个器件的待机电流，还有稳压器自己的静态电流。"
        } else {
            note = "耗电最多的是\(top.name)醒着的那 \(SIFormat.formatSI(tOn, unit: "s"))，占平均电流的 \(share)。把唤醒间隔拉长，或者让每次工作更快结束，续航还能再涨。"
        }

        if tone != .bad && hours > 5 * 365 * 24 {
            note += " 算出来超过 5 年：到这个程度，电池的自放电和寿命才是瓶颈，实际撑不了这么久。"
        }
        return (tone, note)
    }

    private struct ShareBars: View {
        let rows: [LoadRow]
        let total: Double

        private let rowH: CGFloat = 38

        var body: some View {
            let top = rows.reduce(rows[0]) { best, r in
                (r.on && r.work + r.idle > best.work + best.idle) ? r : best
            }

            VStack(alignment: .leading, spacing: 8) {
                Canvas { ctx, size in
                    let w = max(200, size.width)
                    for (i, r) in rows.enumerated() {
                        let y = CGFloat(i) * rowH
                        let sum = r.on ? r.work + r.idle : 0
                        let workW = total > 0 ? w * CGFloat((r.on ? r.work : 0) / total) : 0
                        let idleW = total > 0 ? w * CGFloat((r.on ? r.idle : 0) / total) : 0

                        ctx.drawLayer { layer in
                            if !r.on { layer.opacity = 0.45 }

                            let leftStr = r.name + (r.on && r.id == top.id ? " · 最多" : "")
                            let leftTxt = Text(leftStr)
                                .font(.footnote)
                                .foregroundColor(LabTheme.foreground)
                            layer.draw(leftTxt, at: CGPoint(x: 0, y: y + 10), anchor: .leading)

                            let rightStr = r.on
                                ? "\(SIFormat.formatSI(sum, unit: "A")) · \(SIFormat.percent(total > 0 ? sum / total : 0))"
                                : "没装"
                            let rightTxt = Text(rightStr)
                                .font(.caption.monospacedDigit())
                                .foregroundColor(LabTheme.mutedForeground)
                            layer.draw(rightTxt, at: CGPoint(x: w, y: y + 10), anchor: .trailing)

                            let track = Path(roundedRect: CGRect(x: 0, y: y + 21, width: w, height: 9), cornerRadius: 2)
                            layer.fill(track, with: .color(LabTheme.border))

                            if workW > 0 {
                                let barW = max(1.5, workW)
                                let workPath = Path(roundedRect: CGRect(x: 0, y: y + 21, width: barW, height: 9), cornerRadius: 2)
                                layer.fill(workPath, with: .color(LabTheme.Trace.current))
                            }
                            if idleW > 0 {
                                let barW = max(1.5, min(idleW, max(0, w - workW)))
                                let idlePath = Path(roundedRect: CGRect(x: workW, y: y + 21, width: barW, height: 9), cornerRadius: 2)
                                layer.fill(idlePath, with: .color(LabTheme.Trace.current.opacity(0.4)))
                            }
                        }
                    }
                }
                .frame(height: CGFloat(rows.count) * rowH)
                .accessibilityLabel("各模块占平均电流的比例")

                HStack(spacing: 16) {
                    HStack(spacing: 6) {
                        RoundedRectangle(cornerRadius: 2)
                            .fill(LabTheme.Trace.current)
                            .frame(width: 16, height: 8)
                        Text("工作时花掉的")
                            .font(.caption)
                            .foregroundStyle(LabTheme.mutedForeground)
                    }
                    HStack(spacing: 6) {
                        RoundedRectangle(cornerRadius: 2)
                            .fill(LabTheme.Trace.current.opacity(0.4))
                            .frame(width: 16, height: 8)
                        Text("待机时花掉的")
                            .font(.caption)
                            .foregroundStyle(LabTheme.mutedForeground)
                    }
                }
            }
            .frame(maxWidth: 560)
        }
    }
}
