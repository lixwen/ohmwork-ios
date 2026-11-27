import Combine
import SwiftUI

private enum SpiMode: Int, Hashable {
    case m0 = 0, m1 = 1, m2 = 2, m3 = 3
}

/// Eight cells, MSB on the left. Bits that arrived from the other side are tinted and take that side's colour.
private struct SpiShiftRegisterView: View {
    let title: String
    let value: Int
    let arrived: Int
    let ownColor: Color
    let otherColor: Color
    let caption: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(LabTheme.foreground)
                Spacer()
                Text(McuShared.hex(value))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(LabTheme.mutedForeground)
            }
            HStack(spacing: 4) {
                ForEach(0..<8, id: \.self) { j in
                    let foreign = j >= 8 - arrived
                    Text("\((value >> (7 - j)) & 1)")
                        .font(.subheadline.monospacedDigit().weight(.medium))
                        .foregroundStyle(foreign ? otherColor : ownColor)
                        .frame(maxWidth: .infinity)
                        .frame(height: 28)
                        .background(foreign ? LabTheme.muted : LabTheme.background)
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                        .overlay(
                            RoundedRectangle(cornerRadius: 4)
                                .stroke(LabTheme.border, lineWidth: 1)
                        )
                }
            }
            Text(caption)
                .font(.caption)
                .foregroundStyle(LabTheme.mutedForeground)
        }
    }
}

/// One byte exchanged over SPI: CS, SCK, MOSI and MISO in any of the four
/// modes, the sampling edges marked, and the two shift registers that swap
/// their contents one bit per clock.
/// Mirrors `ohmwork/src/widgets/mcu/SpiLab.tsx`.
struct SpiLab: View {
    private static let defaultMaster: Int = 0xa5
    private static let defaultSlave: Int = 0x3c
    /// Slots in the diagram: 0 idle · 1 CS low · 2–17 eight clock periods (two slots each) · 18 CS still low · 19 idle.
    private static let slotCount: Int = 20
    /// Animation speed of the cursor, slots per second.
    private static let speed: Double = 5.0
    private static let mosiColor = LabTheme.Trace.second
    private static let misoColor = LabTheme.Trace.third

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @State private var mode: SpiMode = .m0
    @State private var masterText: String = "A5"
    @State private var slaveText: String = "3C"
    /// Bits exchanged so far when the picture stands still.
    @State private var step: Int = 3
    /// Cursor position while the exchange is being played; nil when still.
    @State private var anim: Double? = nil
    @State private var lastTick: Date? = nil

    private let ticker = Timer.publish(every: 1.0 / 60.0, on: .main, in: .common).autoconnect()

    private static func buildWaves(mode: Int, master: Int, slave: Int) -> (
        cs: [TimingLevel],
        sck: [TimingLevel],
        mosi: [TimingLevel],
        miso: [TimingLevel],
        edges: [Int],
        spans: [TimingSpan],
        cpol: Int,
        cpha: Int
    ) {
        let cpol = (mode >> 1) & 1
        let cpha = mode & 1
        let active = 1 - cpol
        func bitOf(_ byte: Int, _ k: Int) -> TimingLevel {
            ((byte >> (7 - k)) & 1) == 1 ? .high : .low
        }

        var cs: [TimingLevel] = []
        var sck: [TimingLevel] = []
        var mosi: [TimingLevel] = []
        var miso: [TimingLevel] = []

        for slot in 0..<slotCount {
            let selected = slot >= 1 && slot <= 18
            cs.append(selected ? .low : .high)
            let sckBit = (slot >= 2 && slot <= 17 && slot % 2 == 0) ? active : cpol
            sck.append(sckBit == 1 ? .high : .low)

            var k = cpha == 1 ? (slot - 2) / 2 : (slot - 1) / 2
            if cpha == 1 && slot == 18 { k = 7 }
            // Note: integer division in Swift truncates toward zero, whereas Math.floor floors toward -inf;
            // adjust for negative slot offsets just like Math.floor:
            if cpha == 1 && slot < 2 { k = -1 }
            if cpha == 0 && slot < 1 { k = -1 }

            let live = selected && k >= 0 && k <= 7
            mosi.append(live ? bitOf(master, k) : .x)
            miso.append(!selected ? .z : (live ? bitOf(slave, k) : .x))
        }

        let edges = (0..<8).map { k in (cpha == 1 ? 3 : 2) + 2 * k }
        let spans = edges.enumerated().map { k, e in
            TimingSpan(from: e - 1, to: e + 1, label: "b\(7 - k)")
        }
        return (cs, sck, mosi, miso, edges, spans, cpol, cpha)
    }

    var body: some View {
        let masterParsed = McuShared.parseHex(masterText)
        let slaveParsed = McuShared.parseHex(slaveText)
        let master = masterParsed ?? Self.defaultMaster
        let slave = slaveParsed ?? Self.defaultSlave

        let waves = Self.buildWaves(mode: mode.rawValue, master: master, slave: slave)
        let k = anim.map { a in waves.edges.filter { Double($0) <= a }.count } ?? step
        let cursor: Double? = anim ?? (k == 0 ? 1.5 : (k >= 8 ? nil : Double(waves.edges[k - 1]) + 0.5))
        let masterNow = ((master << k) | (slave >> (8 - k))) & 0xff
        let slaveNow = ((slave << k) | (master >> (8 - k))) & 0xff
        let rising = waves.cpol == waves.cpha

        let tone: LabNoteTone
        var note: String
        if k == 0 {
            tone = .neutral
            note = "片选拉低，传输开始，时钟还没动。主机准备发 \(McuShared.hex(master))，从机准备回 \(McuShared.hex(slave))，都是高位先发。"
        } else if k < 8 {
            tone = .neutral
            note = "过了 \(k) 个采样沿：主机的高 \(k) 位已经移进从机，从机的高 \(k) 位也移进了主机。两边同时在发、同时在收。"
        } else {
            tone = .good
            note = "8 个时钟之后，两个寄存器的内容正好对调：主机收到 \(McuShared.hex(slave))，从机收到 \(McuShared.hex(master))。模式 \(mode.rawValue) 在\(rising ? "上升" : "下降")沿采样。"
        }

        var fixes: [String] = []
        if masterParsed == nil {
            fixes.append("主机字节不是 00–FF 的十六进制数，按 \(McuShared.hex(Self.defaultMaster)) 处理。")
        }
        if slaveParsed == nil {
            fixes.append("从机字节不是 00–FF 的十六进制数，按 \(McuShared.hex(Self.defaultSlave)) 处理。")
        }
        if !fixes.isEmpty {
            note = "\(fixes.joined())\(note)"
        }

        let kBinding = Binding<Double>(
            get: { Double(k) },
            set: { v in
                anim = nil
                step = Int(v.rounded())
            }
        )

        return LabCard(
            title: "SPI：一个字节的交换",
            hint: "切换四种模式，看时钟的空闲电平和采样沿（竖虚线）怎么变。拖动时钟数，看两个移位寄存器一位位交换。",
            onReset: {
                mode = .m0
                masterText = "A5"
                slaveText = "3C"
                step = 3
                anim = nil
            }
        ) {
            LabStage {
                VStack(alignment: .leading, spacing: 8) {
                    LabTimingView(
                        signals: [
                            TimingSignal(label: "CS", values: waves.cs, color: LabTheme.catGray),
                            TimingSignal(label: "SCK", values: waves.sck),
                            TimingSignal(label: "MOSI", values: waves.mosi, color: Self.mosiColor),
                            TimingSignal(label: "MISO", values: waves.miso, color: Self.misoColor),
                        ],
                        spans: waves.spans,
                        marks: waves.edges.map { TimingMark(at: Double($0), color: LabTheme.Trace.good) },
                        cursor: cursor
                    )
                    .accessibilityLabel("SPI 模式 \(mode.rawValue) 的时序图：主机发 \(McuShared.hex(master))，从机回 \(McuShared.hex(slave))")

                    Text("竖虚线是采样沿，两边都在这一刻读数据线。双线是「无所谓」，虚线是高阻。")
                        .font(.caption)
                        .foregroundStyle(LabTheme.mutedForeground)

                    Group {
                        if horizontalSizeClass == .regular {
                            HStack(alignment: .top, spacing: 20) {
                                SpiShiftRegisterView(
                                    title: "主机的移位寄存器",
                                    value: masterNow,
                                    arrived: k,
                                    ownColor: Self.mosiColor,
                                    otherColor: Self.misoColor,
                                    caption: "左端移出 → MOSI，MISO → 右端移入"
                                )
                                SpiShiftRegisterView(
                                    title: "从机的移位寄存器",
                                    value: slaveNow,
                                    arrived: k,
                                    ownColor: Self.misoColor,
                                    otherColor: Self.mosiColor,
                                    caption: "左端移出 → MISO，MOSI → 右端移入"
                                )
                            }
                        } else {
                            VStack(alignment: .leading, spacing: 14) {
                                SpiShiftRegisterView(
                                    title: "主机的移位寄存器",
                                    value: masterNow,
                                    arrived: k,
                                    ownColor: Self.mosiColor,
                                    otherColor: Self.misoColor,
                                    caption: "左端移出 → MOSI，MISO → 右端移入"
                                )
                                SpiShiftRegisterView(
                                    title: "从机的移位寄存器",
                                    value: slaveNow,
                                    arrived: k,
                                    ownColor: Self.misoColor,
                                    otherColor: Self.mosiColor,
                                    caption: "左端移出 → MISO，MOSI → 右端移入"
                                )
                            }
                        }
                    }
                    .padding(.top, 6)
                }
            }

            LabControls {
                LabSegmented("SPI 模式", selection: $mode, options: [
                    (.m0, "模式 0"),
                    (.m1, "1"),
                    (.m2, "2"),
                    (.m3, "3"),
                ])

                LabSlider(
                    label: "已经过的时钟数",
                    value: kBinding,
                    min: 0,
                    max: 8,
                    step: 1,
                    format: { v in "\(Int(v.rounded())) / 8" }
                )

                VStack(alignment: .leading, spacing: 6) {
                    Text("主机发送（十六进制）")
                        .font(.caption)
                        .foregroundStyle(LabTheme.mutedForeground)
                    HStack(spacing: 8) {
                        Text("0x")
                            .font(.subheadline.monospacedDigit())
                            .foregroundStyle(LabTheme.mutedForeground)
                        TextField("A5", text: $masterText)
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
                            .accessibilityLabel("主机发送的字节，十六进制")
                            .onChange(of: masterText) { _, newValue in
                                if newValue.count > 4 {
                                    masterText = String(newValue.prefix(4))
                                }
                            }

                        Button {
                            step = 8
                            anim = 0
                            lastTick = nil
                        } label: {
                            Text("交换一个字节")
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
                    Text("从机回应（十六进制）")
                        .font(.caption)
                        .foregroundStyle(LabTheme.mutedForeground)
                    HStack(spacing: 8) {
                        Text("0x")
                            .font(.subheadline.monospacedDigit())
                            .foregroundStyle(LabTheme.mutedForeground)
                        TextField("3C", text: $slaveText)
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
                            .accessibilityLabel("从机回应的字节，十六进制")
                            .onChange(of: slaveText) { _, newValue in
                                if newValue.count > 4 {
                                    slaveText = String(newValue.prefix(4))
                                }
                            }
                    }
                }
            }

            LabReadouts {
                LabReadout(
                    label: "模式",
                    value: "模式 \(mode.rawValue)",
                    sub: "CPOL = \(waves.cpol)，CPHA = \(waves.cpha)"
                )
                LabReadout(
                    label: "时钟空闲时",
                    value: waves.cpol == 1 ? "高电平" : "低电平"
                )
                LabReadout(
                    label: "采样沿",
                    value: rising ? "上升沿" : "下降沿",
                    color: LabTheme.Trace.good,
                    sub: "每个周期的第\(waves.cpha == 1 ? "二" : "一")个沿"
                )
                LabReadout(
                    label: "主机寄存器",
                    value: McuShared.hex(masterNow),
                    color: Self.mosiColor
                )
                LabReadout(
                    label: "从机寄存器",
                    value: McuShared.hex(slaveNow),
                    color: Self.misoColor
                )
            }

            LabNote(tone: tone, text: note)
        }
        .onReceive(ticker) { tickDate in
            guard let current = anim else {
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
            anim = next >= Double(Self.slotCount) ? nil : next
        }
    }
}
