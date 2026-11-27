import Combine
import SwiftUI

private enum I2cDirection: String, Hashable {
    case write = "w"
    case read = "r"
}

private struct I2cBit {
    let name: String
    let level: Int
    /// The slave drives SDA during this bit.
    var bySlave: Bool = false
}

/// One I²C transfer drawn bit by bit: start, 7-bit address, R/W, ACK, a data
/// byte, ACK, stop. Take the slave off the bus and the address goes
/// unanswered (NACK), so the master stops right there.
/// Mirrors `ohmwork/src/widgets/mcu/I2cFrameLab.tsx`.
struct I2cFrameLab: View {
    private static let defaultAddr: Int = 0x48
    private static let defaultData: Int = 0x5a
    /// Animation speed of the cursor, slots per second (one bit is three slots).
    private static let speed: Double = 10.0

    @State private var addrText: String = "48"
    @State private var dataText: String = "5A"
    @State private var dir: I2cDirection = .write
    @State private var online: Bool = true
    @State private var pos: Double? = nil
    @State private var lastTick: Date? = nil

    private let ticker = Timer.publish(every: 1.0 / 60.0, on: .main, in: .common).autoconnect()

    private static func buildFrame(addr: Int, read: Bool, data: Int, online: Bool) -> (bits: [I2cBit], scl: [TimingLevel], sda: [TimingLevel], spans: [TimingSpan]) {
        var bits: [I2cBit] = []
        for k in stride(from: 6, through: 0, by: -1) {
            bits.append(I2cBit(name: "A\(k)", level: (addr >> k) & 1))
        }
        bits.append(I2cBit(name: read ? "R" : "W", level: read ? 1 : 0))
        bits.append(online ? I2cBit(name: "ACK", level: 0, bySlave: true) : I2cBit(name: "NACK", level: 1))
        if online {
            for k in stride(from: 7, through: 0, by: -1) {
                bits.append(I2cBit(name: "D\(k)", level: (data >> k) & 1, bySlave: read))
            }
            bits.append(read ? I2cBit(name: "NACK", level: 1) : I2cBit(name: "ACK", level: 0, bySlave: true))
        }

        // idle, idle, START (SDA falls while SCL is high), then SCL goes low
        var scl: [TimingLevel] = [.high, .high, .high, .low]
        var sda: [TimingLevel] = [.high, .high, .low, .low]
        var spans: [TimingSpan] = [TimingSpan(from: 2, to: 4, label: "起始")]
        for b in bits {
            let from = scl.count
            scl.append(contentsOf: [.low, .high, .low])
            let lvl: TimingLevel = b.level == 1 ? .high : .low
            sda.append(contentsOf: [lvl, lvl, lvl])
            spans.append(TimingSpan(from: from, to: from + 3, label: b.name, highlight: b.bySlave))
        }
        // SDA is brought low while SCL is low, SCL rises, then STOP: SDA rises while SCL is high
        let stopFrom = scl.count
        scl.append(contentsOf: [.low, .high, .high, .high, .high])
        sda.append(contentsOf: [.low, .low, .high, .high, .high])
        spans.append(TimingSpan(from: stopFrom, to: stopFrom + 3, label: "停止"))
        return (bits, scl, sda, spans)
    }

    var body: some View {
        let addrParsed = McuShared.parseHex(addrText, max: 0x7f)
        let dataParsed = McuShared.parseHex(dataText, max: 0xff)
        let addr = addrParsed ?? Self.defaultAddr
        let data = dataParsed ?? Self.defaultData
        let read = dir == .read
        let built = Self.buildFrame(addr: addr, read: read, data: data, online: online)
        let bits = built.bits
        let scl = built.scl
        let sda = built.sda
        let spans = built.spans
        let n = scl.count
        let firstByte = (addr << 1) | (read ? 1 : 0)
        let reserved = addr < 0x08 || addr > 0x77

        var tone: LabNoteTone = .neutral
        var note: String
        if let p = pos {
            let idx = spans.firstIndex(where: { p >= Double($0.from) && p < Double($0.to) }) ?? -1
            let bit: I2cBit? = (idx >= 1 && idx <= bits.count) ? bits[idx - 1] : nil
            if idx < 0 {
                note = "总线空闲：SCL 和 SDA 都被上拉电阻拉在高电平。"
            } else if idx == 0 {
                note = "起始条件：SCL 还是高电平，SDA 先被拉低。所有从机开始听地址。"
            } else if let bit {
                if bit.name == "ACK" {
                    note = "应答位：从机把 SDA 拉低，表示「收到」。"
                } else if bit.name == "NACK" {
                    note = online
                        ? "主机不拉低 SDA（NACK）：这是它要读的最后一个字节。"
                        : "应答位：没人拉低 SDA，它停在高电平（NACK）。"
                } else if bit.name == "R" || bit.name == "W" {
                    note = "读写位 = \(bit.level)：主机要\(bit.level == 1 ? "读" : "写")。"
                } else if bit.name.hasPrefix("A") {
                    note = "地址位 \(bit.name) = \(bit.level)，高位先发。"
                } else {
                    note = "数据位 \(bit.name) = \(bit.level)，由\(bit.bySlave ? "从机" : "主机")送出。"
                }
            } else {
                note = "停止条件：SCL 先回到高电平，SDA 再升高。总线空出来了。"
            }
        } else if !online {
            tone = .bad
            note = "地址 \(McuShared.hex(addr)) 上没有从机：第 9 个时钟时没人拉低 SDA，上拉电阻让它留在高电平，这就是 NACK。主机发现后直接发停止条件，数据没有发出去。"
        } else if read {
            note = "读：地址后面的读写位是 1。从机应答后接管 SDA，送出 \(McuShared.hex(data))（带底色的位都由从机驱动）。主机收完最后一个字节回 NACK，意思是「不用再发了」。"
        } else {
            note = "写：主机发出地址 \(McuShared.hex(addr)) 和读写位 0，从机拉低 SDA 应答；主机再发数据 \(McuShared.hex(data))，从机再应答一次，最后是停止条件。"
        }

        if pos == nil {
            var fixes: [String] = []
            if addrParsed == nil {
                fixes.append("地址不是 00–7F 的十六进制数，按 \(McuShared.hex(Self.defaultAddr)) 处理。")
            }
            if dataParsed == nil {
                fixes.append("数据不是 00–FF 的十六进制数，按 \(McuShared.hex(Self.defaultData)) 处理。")
            }
            if !fixes.isEmpty {
                note = "\(fixes.joined())\(note)"
            } else if reserved && online {
                tone = .warn
                note = "\(McuShared.hex(addr)) 落在保留地址里（0x00–0x07 和 0x78–0x7F），普通器件不会用它。\(note)"
            }
        }

        return LabCard(
            title: "一次 I²C 传输",
            hint: "改地址、读写方向和数据，看两根线上的波形。再把从机拿掉试试。",
            onReset: {
                addrText = "48"
                dataText = "5A"
                dir = .write
                online = true
                pos = nil
            }
        ) {
            LabStage {
                VStack(alignment: .leading, spacing: 8) {
                    LabTimingView(
                        signals: [
                            TimingSignal(label: "SCL", values: scl),
                            TimingSignal(label: "SDA", values: sda, color: LabTheme.Trace.second),
                        ],
                        spans: spans,
                        cursor: pos,
                        minSlot: 9
                    )
                    .accessibilityLabel("I²C 时序图：向地址 \(McuShared.hex(addr)) \(read ? "读" : "写")一个字节")

                    Text("带底色的位由从机驱动 SDA。SDA 只在 SCL 为低时变化；只有起始和停止例外。")
                        .font(.caption)
                        .foregroundStyle(LabTheme.mutedForeground)
                }
            }

            LabControls {
                VStack(alignment: .leading, spacing: 6) {
                    Text("从机地址（7 位，十六进制）")
                        .font(.caption)
                        .foregroundStyle(LabTheme.mutedForeground)
                    HStack(spacing: 8) {
                        Text("0x")
                            .font(.subheadline.monospacedDigit())
                            .foregroundStyle(LabTheme.mutedForeground)
                        TextField("48", text: $addrText)
                            .font(.body.monospaced())
                            .textInputAutocapitalization(.characters)
                            .autocorrectionDisabled()
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .frame(width: 68)
                            .background(LabTheme.background)
                            .clipShape(RoundedRectangle(cornerRadius: LabTheme.innerRadius))
                            .overlay(
                                RoundedRectangle(cornerRadius: LabTheme.innerRadius)
                                    .stroke(LabTheme.inputBorder, lineWidth: 1)
                            )
                            .accessibilityLabel("从机地址，十六进制")
                            .onChange(of: addrText) { _, newValue in
                                if newValue.count > 4 {
                                    addrText = String(newValue.prefix(4))
                                }
                            }

                        Button {
                            pos = 0
                            lastTick = nil
                        } label: {
                            Text("发送一帧")
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(LabTheme.foreground)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(LabTheme.background)
                                .clipShape(RoundedRectangle(cornerRadius: LabTheme.innerRadius))
                                .overlay(
                                    RoundedRectangle(cornerRadius: LabTheme.innerRadius)
                                        .stroke(LabTheme.inputBorder, lineWidth: 1)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("数据字节（十六进制）")
                        .font(.caption)
                        .foregroundStyle(LabTheme.mutedForeground)
                    HStack(spacing: 8) {
                        Text("0x")
                            .font(.subheadline.monospacedDigit())
                            .foregroundStyle(LabTheme.mutedForeground)
                        TextField("5A", text: $dataText)
                            .font(.body.monospaced())
                            .textInputAutocapitalization(.characters)
                            .autocorrectionDisabled()
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .frame(width: 68)
                            .background(LabTheme.background)
                            .clipShape(RoundedRectangle(cornerRadius: LabTheme.innerRadius))
                            .overlay(
                                RoundedRectangle(cornerRadius: LabTheme.innerRadius)
                                    .stroke(LabTheme.inputBorder, lineWidth: 1)
                            )
                            .accessibilityLabel("数据字节，十六进制")
                            .onChange(of: dataText) { _, newValue in
                                if newValue.count > 4 {
                                    dataText = String(newValue.prefix(4))
                                }
                            }
                    }
                }

                LabSegmented("方向", selection: $dir, options: [
                    (.write, "主机写"),
                    (.read, "主机读"),
                ])

                VStack(alignment: .leading, spacing: 2) {
                    LabToggle(label: "从机在线", isOn: $online)
                    Text("关掉：这个地址上没有器件")
                        .font(.caption)
                        .foregroundStyle(LabTheme.mutedForeground)
                }
            }

            LabReadouts {
                LabReadout(
                    label: "7 位地址",
                    value: McuShared.hex(addr),
                    sub: "二进制 \(McuShared.bin(addr, width: 7))"
                )
                LabReadout(
                    label: "线上的第一个字节",
                    value: McuShared.hex(firstByte),
                    sub: "地址左移一位，末位是读写位"
                )
                LabReadout(
                    label: "数据",
                    value: online ? McuShared.hex(data) : "没发出",
                    color: LabTheme.Trace.second,
                    sub: online ? (read ? "从机 → 主机" : "主机 → 从机") : "地址没人应答"
                )
                LabReadout(
                    label: "SCL 脉冲",
                    value: "\(bits.count) 个",
                    sub: "100 kHz 时约 \(SIFormat.formatSI(Double(bits.count) / 100e3, unit: "s"))"
                )
            }

            LabNote(tone: tone, text: note)
        }
        .onReceive(ticker) { tickDate in
            guard let current = pos else {
                lastTick = nil
                return
            }
            guard let prev = lastTick else {
                lastTick = tickDate
                return
            }
            let dt = min(0.05, max(0, tickDate.timeIntervalSince(prev)))
            lastTick = tickDate
            let next = current + dt * Self.speed
            pos = next >= Double(n) ? nil : next
        }
    }
}
