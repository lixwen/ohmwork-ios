import SwiftUI

/// A link budget you can drag: everything in dB adds up to the received power, compared against what the receiver needs.
/// Mirrors `ohmwork/src/widgets/rf/LinkBudgetLab.tsx`.
struct LinkBudgetLab: View {
    private struct ReceiverSpec: Identifiable {
        let id: String
        let label: String
        let name: String
        let dbm: Double
    }

    private static let receivers: [ReceiverSpec] = [
        ReceiverSpec(id: "wifi", label: "Wi-Fi 高速率：约 −75 dBm", name: "Wi-Fi", dbm: -75),
        ReceiverSpec(id: "ble", label: "蓝牙 BLE：约 −95 dBm", name: "BLE", dbm: -95),
        ReceiverSpec(id: "zigbee", label: "Zigbee：约 −100 dBm", name: "Zigbee", dbm: -100),
        ReceiverSpec(id: "lora", label: "LoRa SF12：约 −137 dBm", name: "LoRa SF12", dbm: -137),
    ]

    private static let bands: [(String, String)] = [
        ("433", "433"),
        ("868", "868"),
        ("2400", "2400"),
        ("5800", "5800"),
    ]

    private static let dMin: Double = 1
    private static let dMax: Double = 20_000

    @State private var tx: Double = 0
    @State private var gt: Double = 0
    @State private var gr: Double = 0
    @State private var band: String = "2400"
    @State private var distance: Double = 10
    @State private var extra: Double = 0
    @State private var receiverId: String = "ble"

    /// Free-space path loss in dB, distance in metres, frequency in MHz.
    private static func fspl(metres: Double, mhz: Double) -> Double {
        20.0 * log10(metres / 1000.0) + 20.0 * log10(mhz) + 32.44
    }

    private static func formatDistance(_ metres: Double) -> String {
        if metres >= 999.5 { return "\(SIFormat.sig(metres / 1000.0, digits: 3)) km" }
        if metres >= 0.995 { return "\(SIFormat.sig(metres, digits: 3)) m" }
        return "\(SIFormat.sig(metres * 100.0, digits: 2)) cm"
    }

    var body: some View {
        let mhz = Double(band) ?? 2400.0
        let receiver = Self.receivers.first(where: { $0.id == receiverId }) ?? Self.receivers[1]
        let eirp = tx + gt
        let received: (Double) -> Double = { metres in
            eirp + gr - Self.fspl(metres: metres, mhz: mhz) - extra
        }
        let loss = Self.fspl(metres: distance, mhz: mhz)
        let pr = received(distance)
        let margin = pr - receiver.dbm
        let reach = 1000.0 * pow(10.0, (eirp + gr - extra - receiver.dbm - 32.44 - 20.0 * log10(mhz)) / 20.0)

        let tone: LabNoteTone
        let note: String
        if margin < 0 {
            tone = .bad
            note = "接收功率 \(RfKit.formatDb(pr, unit: "dBm")) 比灵敏度还低 \(SIFormat.fixed(-margin, decimals: 1)) dB：收不到。缩短距离、加大功率、换高增益天线，或者换一种更灵敏（也更慢）的技术。"
        } else if margin < 10 {
            tone = .warn
            note = "余量只有 \(SIFormat.fixed(margin, decimals: 1)) dB：纸面上能通，但有人走过、关一扇门就可能掉线。实际设计至少留 10–20 dB 的衰落余量。"
        } else {
            tone = .good
            let farHint = reach > Self.dMax ? "不过几十公里外的「理论最远」只在毫无遮挡时成立，地面上先撞上的是地形和地球曲率。" : ""
            note = "余量 \(SIFormat.fixed(margin, decimals: 1)) dB，链路可靠。余量可以拿来换距离：每 6 dB 能让自由空间里的距离翻一倍。\(farHint)"
        }

        let refLines: [PlotRefLine] = (reach >= Self.dMin && reach <= Self.dMax)
            ? [PlotRefLine(x: reach, label: "理论最远 \(Self.formatDistance(reach))")]
            : []

        return LabCard(
            title: "链路预算计算器",
            hint: "拖动距离和额外损耗，看接收功率什么时候跌到灵敏度以下。",
            onReset: {
                tx = 0
                gt = 0
                gr = 0
                band = "2400"
                distance = 10
                extra = 0
                receiverId = "ble"
            }
        ) {
            LabStage {
                LabPlotView(
                    x: PlotAxis(min: Self.dMin, max: Self.dMax, label: "距离 (m)", log: true),
                    y: PlotAxis(min: -160, max: 40, label: "接收功率 (dBm)"),
                    series: [
                        PlotSeries(fn: received, label: "接收功率", color: LabTheme.Trace.voltage),
                        PlotSeries(
                            fn: { _ in receiver.dbm },
                            label: "\(receiver.name) 灵敏度 \(SIFormat.fixed(receiver.dbm, decimals: 0)) dBm",
                            color: LabTheme.Trace.ref,
                            dashed: true
                        ),
                    ],
                    markers: [
                        PlotMarker(x: distance, y: pr, label: RfKit.formatDb(pr, unit: "dBm"), color: LabTheme.Trace.voltage)
                    ],
                    lines: refLines,
                    height: 240
                )
            }

            LabControls {
                LabSlider(
                    label: "发射功率",
                    value: $tx,
                    min: -10,
                    max: 30,
                    step: 1,
                    format: { "\(SIFormat.fixed($0, decimals: 0)) dBm（\(SIFormat.formatSI(pow(10.0, $0 / 10.0) / 1000.0, unit: "W"))）" },
                    color: LabTheme.Trace.voltage
                )
                LabSlider(label: "距离", value: $distance, min: Self.dMin, max: Self.dMax, unit: "m", log: true)
                LabSlider(label: "发射天线增益", value: $gt, min: -5, max: 12, step: 0.5, unit: "dBi")
                LabSlider(label: "接收天线增益", value: $gr, min: -5, max: 12, step: 0.5, unit: "dBi")
                LabSlider(label: "额外损耗（墙、人体、馈线）", value: $extra, min: 0, max: 60, step: 1, unit: "dB", color: LabTheme.Trace.power)
                LabSegmented("频率（MHz）", selection: $band, options: Self.bands)

                VStack(alignment: .leading, spacing: 6) {
                    Text("接收机灵敏度（典型量级）")
                        .font(.caption)
                        .foregroundStyle(LabTheme.mutedForeground)

                    Menu {
                        ForEach(Self.receivers) { spec in
                            Button {
                                receiverId = spec.id
                            } label: {
                                if spec.id == receiverId {
                                    Label(spec.label, systemImage: "checkmark")
                                } else {
                                    Text(spec.label)
                                }
                            }
                        }
                    } label: {
                        HStack {
                            Text(receiver.label)
                                .font(.subheadline)
                                .foregroundStyle(LabTheme.foreground)
                            Spacer()
                            Image(systemName: "chevron.up.chevron.down")
                                .font(.caption2)
                                .foregroundStyle(LabTheme.faintForeground)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(LabTheme.background)
                        .clipShape(RoundedRectangle(cornerRadius: 7))
                        .overlay(
                            RoundedRectangle(cornerRadius: 7)
                                .stroke(LabTheme.inputBorder, lineWidth: 1)
                        )
                    }
                }
            }

            LabReadouts {
                LabReadout(label: "EIRP", value: RfKit.formatDb(eirp, unit: "dBm"), sub: "发射功率 + 发射天线增益")
                LabReadout(label: "自由空间路径损耗", value: RfKit.formatDb(loss))
                LabReadout(label: "接收功率", value: RfKit.formatDb(pr, unit: "dBm"), color: LabTheme.Trace.voltage)
                LabReadout(
                    label: "链路余量",
                    value: RfKit.formatDb(margin),
                    sub: "接收功率 − 灵敏度（\(SIFormat.fixed(receiver.dbm, decimals: 0)) dBm）"
                )
                LabReadout(label: "理论最远距离", value: Self.formatDistance(reach), sub: "自由空间，余量为 0")
            }

            LabNote(tone: tone, text: note)
        }
    }
}
