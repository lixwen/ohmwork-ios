import Combine
import SwiftUI

private enum UartBaud: String, Hashable {
    case b9600 = "9600"
    case b115200 = "115200"

    var numericValue: Double {
        self == .b9600 ? 9600 : 115200
    }
}

private enum UartParity: String, Hashable {
    case none, even, odd
}

private struct UartFrameBit {
    let name: String
    let level: Int
}

private struct UartSample {
    let at: Double
    let level: Int
    let ok: Bool
}

/// One UART frame on the wire: idle high, start bit, eight data bits (LSB
/// first), optional parity, stop bit. The receiver runs its own clock from the
/// start edge; a baud-rate mismatch moves its sample points a little more with
/// every bit, until late bits are read from the neighbouring slot.
/// Mirrors `ohmwork/src/widgets/mcu/UartFrameLab.tsx`.
struct UartFrameLab: View {
    private static let idle: Int = 2
    /// Animation speed of the "send" cursor, bits per second.
    private static let speed: Double = 3.0
    private static let defaultChar: String = "A"

    @State private var text: String = defaultChar
    @State private var baud: UartBaud = .b9600
    @State private var parity: UartParity = .none
    @State private var drift: Double = 2
    /// Cursor position in slots while a frame is being "sent"; nil shows the whole frame.
    @State private var pos: Double? = nil
    @State private var lastTick: Date? = nil

    private let ticker = Timer.publish(every: 1.0 / 60.0, on: .main, in: .common).autoconnect()

    private static func charName(_ code: Int) -> String {
        if code == 0x20 { return "空格" }
        guard let scalar = UnicodeScalar(code) else { return "'\(defaultChar)'" }
        return "'\(Character(scalar))'"
    }

    private static func buildFrame(byte: Int, parity: UartParity) -> [UartFrameBit] {
        var bits: [UartFrameBit] = [UartFrameBit(name: "起始", level: 0)]
        var ones = 0
        for k in 0..<8 {
            let level = (byte >> k) & 1
            ones += level
            bits.append(UartFrameBit(name: "D\(k)", level: level))
        }
        if parity != .none {
            let pLevel = ((parity == .even ? ones : ones + 1) % 2)
            bits.append(UartFrameBit(name: "校验", level: pLevel))
        }
        bits.append(UartFrameBit(name: "停止", level: 1))
        return bits
    }

    private static func buildSamples(frame: [UartFrameBit], drift: Double) -> [UartSample] {
        let rate = 1.0 + drift / 100.0
        return frame.indices.map { k in
            let at = (Double(k) + 0.5) / rate
            let slot = Int(floor(at))
            let level = slot < frame.count ? frame[slot].level : 1
            return UartSample(at: at, level: level, ok: slot == k)
        }
    }

    var body: some View {
        let scalars = Array(text.unicodeScalars)
        let typed = scalars.count == 1 ? Int(scalars[0].value) : -1
        let valid = typed >= 0x20 && typed <= 0x7e
        let defaultByte = Int(Self.defaultChar.unicodeScalars.first!.value)
        let byte = valid ? typed : defaultByte

        let frame = Self.buildFrame(byte: byte, parity: parity)
        let n = Self.idle + frame.count + Self.idle
        let samples = Self.buildSamples(frame: frame, drift: drift)

        let rxByte = (0..<8).reduce(0) { acc, k in
            acc | (samples[k + 1].level << k)
        }
        let framingError = samples[samples.count - 1].level == 0
        let firstBad = samples.firstIndex(where: { !$0.ok })
        let lastShift = abs(samples[samples.count - 1].at - (Double(frame.count) - 0.5))

        let tx: [TimingLevel] = [.high, .high] + frame.map { $0.level == 1 ? .high : .low } + [.high, .high]
        let rx: [TimingLevel] = [.high, .high] + samples.map { $0.level == 1 ? .high : .low } + [.high, .high]

        let spans: [TimingSpan] = [
            TimingSpan(from: 0, to: Self.idle, label: "空闲")
        ] + frame.enumerated().map { k, b in
            TimingSpan(from: Self.idle + k, to: Self.idle + k + 1, label: b.name, highlight: !samples[k].ok)
        } + [
            TimingSpan(from: n - Self.idle, to: n, label: "空闲")
        ]

        let marks: [TimingMark] = samples.map { s in
            TimingMark(at: min(Double(n), Double(Self.idle) + s.at), color: s.ok ? LabTheme.Trace.good : LabTheme.Trace.power)
        }

        let bitTime = 1.0 / baud.numericValue
        let sending: UartFrameBit? = pos.flatMap { p in
            let idx = Int(floor(p)) - Self.idle
            return (idx >= 0 && idx < frame.count) ? frame[idx] : nil
        }

        let tone: LabNoteTone
        var note: String
        if pos != nil {
            tone = .neutral
            if let sending {
                note = "正在发送「\(sending.name)」：TX 线是\(sending.level == 1 ? "高" : "低")电平，保持 \(SIFormat.formatSI(bitTime, unit: "s"))。"
            } else {
                note = "线路空闲：TX 保持高电平。"
            }
        } else if let firstBad {
            tone = .bad
            let mismatchSuffix = rxByte == byte
                ? "（这个字符碰巧没读错，换一个就会错）"
                : "，而不是 \(McuShared.hex(byte))"
            let framingSuffix = framingError ? "，停止位还读成了 0，报帧错误" : ""
            note = "偏差 \(SIFormat.sig(abs(drift)))%：误差一位位累积，从「\(frame[firstBad].name)」起，采样点滑进了相邻的位。接收端读到 \(McuShared.hex(rxByte))\(mismatchSuffix)\(framingSuffix)。"
        } else if drift == 0 {
            tone = .good
            note = "两边波特率完全一致：每个采样点（竖虚线）都落在一位的正中间。"
        } else {
            tone = .good
            note = "接收端\(drift > 0 ? "快" : "慢") \(SIFormat.sig(abs(drift)))%：采样点一位比一位\(drift > 0 ? "提前" : "滞后")，到停止位累计偏了 \(SIFormat.fixed(lastShift, decimals: 2)) 位，还在位内，读到的仍是 \(McuShared.hex(byte))。"
        }
        if !valid && pos == nil {
            note = "输入框里不是可打印的 ASCII 字符，按 \(Self.defaultChar) 发送。\(note)"
        }

        return LabCard(
            title: "一帧串口数据",
            hint: "上面一行是 TX 线上的波形，下面一行是接收端读到的每一位。拖动波特率偏差，看采样点（竖虚线）怎么跑偏。",
            onReset: {
                text = Self.defaultChar
                baud = .b9600
                parity = .none
                drift = 2
                pos = nil
            }
        ) {
            LabStage {
                VStack(alignment: .leading, spacing: 8) {
                    LabTimingView(
                        signals: [
                            TimingSignal(label: "TX", values: tx),
                            TimingSignal(label: "读到", values: rx, color: LabTheme.Trace.second),
                        ],
                        spans: spans,
                        marks: marks,
                        cursor: pos,
                        minSlot: 28
                    )
                    .accessibilityLabel("串口帧时序图：字符 \(Self.charName(byte))，TX 线和接收端读到的位")

                    Text("竖虚线是接收端的采样时刻。带底色的位，采样点已经落到别的位上。")
                        .font(.caption)
                        .foregroundStyle(LabTheme.mutedForeground)
                }
            }

            LabControls {
                VStack(alignment: .leading, spacing: 6) {
                    Text("要发送的字符")
                        .font(.caption)
                        .foregroundStyle(LabTheme.mutedForeground)
                    HStack(spacing: 10) {
                        TextField("A", text: $text)
                            .font(.body.monospaced())
                            .multilineTextAlignment(.center)
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.never)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .frame(width: 64)
                            .background(LabTheme.background)
                            .clipShape(RoundedRectangle(cornerRadius: LabTheme.innerRadius))
                            .overlay(
                                RoundedRectangle(cornerRadius: LabTheme.innerRadius)
                                    .stroke(LabTheme.inputBorder, lineWidth: 1)
                            )
                            .accessibilityLabel("要发送的字符")
                            .onChange(of: text) { _, newValue in
                                if newValue.count > 1, let last = newValue.last {
                                    text = String(last)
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

                LabSegmented("波特率", selection: $baud, options: [
                    (.b9600, "9600"),
                    (.b115200, "115200"),
                ])

                LabSegmented("校验位", selection: $parity, options: [
                    (.none, "无"),
                    (.even, "偶校验"),
                    (.odd, "奇校验"),
                ])

                LabSlider(
                    label: "接收端波特率偏差",
                    value: $drift,
                    min: -10,
                    max: 10,
                    step: 0.5,
                    format: { v in "\(v > 0 ? "+" : "")\(SIFormat.sig(v))%" }
                )
            }

            LabReadouts {
                LabReadout(
                    label: "发送",
                    value: "\(Self.charName(byte)) = \(McuShared.hex(byte))",
                    sub: "二进制 \(McuShared.bin(byte))，低位先发"
                )
                LabReadout(
                    label: "每位时长",
                    value: SIFormat.formatSI(bitTime, unit: "s"),
                    sub: "一帧 \(frame.count) 位，\(SIFormat.formatSI(Double(frame.count) * bitTime, unit: "s"))"
                )
                LabReadout(
                    label: "接收端读到",
                    value: "\(McuShared.hex(rxByte))\((rxByte >= 0x20 && rxByte <= 0x7e) ? " \(Self.charName(rxByte))" : "")",
                    color: LabTheme.Trace.second,
                    sub: framingError ? "帧错误：停止位不是 1" : (rxByte == byte ? "和发送的一致" : "读错了")
                )
                LabReadout(
                    label: "停止位处的偏移",
                    value: "\(SIFormat.fixed(lastShift, decimals: 2)) 位",
                    sub: "超过 0.5 位就采错"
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
