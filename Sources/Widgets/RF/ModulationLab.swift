import SwiftUI

/// One baseband, five ways to put it on a carrier: the top plot is the message, the bottom plot is what goes to the antenna.
/// Mirrors `ohmwork/src/widgets/rf/ModulationLab.tsx`.
struct ModulationLab: View {
    private enum Mode: String, Hashable {
        case am, fm, ask, fsk, bpsk
    }

    private static let window: Double = 8 // ms
    private static let carrier: Double = 3 // kHz
    private static let toneFreq: Double = 0.25 // kHz
    private static let bitRate: Double = 1 // kbit/s
    private static let samplesCount: Int = 1600
    private static let initialBits: [Int] = [1, 0, 1, 1, 0, 0, 1, 0]
    private static let timeTicks: [Double] = [0, 1, 2, 3, 4, 5, 6, 7, 8]

    private static let modeOptions: [(Mode, String)] = [
        (.am, "AM"),
        (.fm, "FM"),
        (.ask, "ASK"),
        (.fsk, "FSK"),
        (.bpsk, "BPSK"),
    ]

    @State private var mode: Mode = .am
    @State private var bits: [Int] = initialBits
    @State private var amDepth: Double = 0.6
    @State private var fmDev: Double = 1.5
    @State private var askDepth: Double = 1.0
    @State private var fskDev: Double = 1.0
    @State private var pskShift: Double = 180.0

    private func computeWaveforms() -> (wave: [(Double, Double)], envelope: [(Double, Double)]) {
        var wave: [(Double, Double)] = []
        var envelope: [(Double, Double)] = []
        wave.reserveCapacity(Self.samplesCount + 1)
        if mode == .am { envelope.reserveCapacity(Self.samplesCount + 1) }

        let dt = Self.window / Double(Self.samplesCount)
        var phase = 0.0
        for i in 0...Self.samplesCount {
            let t = Double(i) * dt
            let bit = bits[min(bits.count - 1, Int(floor(t * Self.bitRate)))]
            let tone = sin(CircuitMath.tau * Self.toneFreq * t)
            let y: Double
            switch mode {
            case .am:
                let a = 1.0 + amDepth * tone
                y = a * cos(CircuitMath.tau * Self.carrier * t)
                envelope.append((t, abs(a)))
            case .fm:
                y = cos(CircuitMath.tau * Self.carrier * t + (fmDev / Self.toneFreq) * (1.0 - cos(CircuitMath.tau * Self.toneFreq * t)))
            case .ask:
                y = (bit == 1 ? 1.0 : 1.0 - askDepth) * cos(CircuitMath.tau * Self.carrier * t)
            case .fsk:
                y = cos(phase)
                phase += CircuitMath.tau * (Self.carrier + (bit == 1 ? fskDev : -fskDev)) * dt
            case .bpsk:
                y = cos(CircuitMath.tau * Self.carrier * t + (bit == 1 ? 0.0 : (pskShift * Double.pi) / 180.0))
            }
            wave.append((t, y))
        }
        return (wave, envelope)
    }

    private func modeReadoutsAndNote() -> (readouts: [(label: String, value: String, sub: String?)], tone: LabNoteTone, note: String) {
        switch mode {
        case .am:
            let readouts: [(String, String, String?)] = [
                ("调制深度", SIFormat.percent(amDepth), nil),
                ("占用带宽", SIFormat.formatSI(2.0 * Self.toneFreq * 1000.0, unit: "Hz"), "2 × 基带频率"),
            ]
            if amDepth == 0 {
                return (readouts, .warn, "调制深度 0：载波的幅度纹丝不动，什么信息也没带上。")
            } else if amDepth > 1 {
                return (readouts, .bad, "过调制：深度超过 100%，包络碰到零以后翻了上去，接收机检出来的不再是原来的正弦，声音会失真。")
            } else {
                return (readouts, .neutral, "调幅：载波的幅度跟着基带起伏，虚线画出的包络就是原来的信号。接收机用一只二极管检出包络就能还原，但幅度上的任何干扰也会原样混进去。")
            }

        case .fm:
            let readouts: [(String, String, String?)] = [
                ("瞬时频率", "\(SIFormat.fixed(Self.carrier - fmDev, decimals: 2))–\(SIFormat.fixed(Self.carrier + fmDev, decimals: 2)) kHz", nil),
                ("调制指数 β", SIFormat.fixed(fmDev / Self.toneFreq, decimals: 1), "Δf ÷ 基带频率"),
                ("占用带宽", SIFormat.formatSI(2.0 * (fmDev + Self.toneFreq) * 1000.0, unit: "Hz"), "2 × (Δf + 基带频率)"),
            ]
            if fmDev == 0 {
                return (readouts, .warn, "频偏 0：只剩一个纯载波，什么信息也没带上。")
            } else {
                return (readouts, .neutral, "调频：幅度始终不变，基带高的地方波挤得密，低的地方拉得疏。幅度上的干扰可以直接削掉，所以比调幅抗噪声；代价是频偏越大，占的带宽越宽。")
            }

        case .ask:
            let readouts: [(String, String, String?)] = [
                ("发 0 时的幅度", SIFormat.percent(1.0 - askDepth), nil),
                ("每个符号", "1 比特", nil),
                ("占用带宽", SIFormat.formatSI(2.0 * Self.bitRate * 1000.0, unit: "Hz"), "约 2 × 比特率"),
            ]
            if askDepth == 0 {
                return (readouts, .bad, "调制深度 0：发 0 和发 1 的波形一模一样，接收机分不出来。")
            } else if askDepth == 1 {
                return (readouts, .neutral, "深度 100% 的 ASK 就是 OOK：发 1 时有载波，发 0 时干脆不发。433 MHz 遥控器几乎都这么做，电路最简单，发 0 时还不耗电。")
            } else {
                return (readouts, .neutral, "ASK：发 0 时幅度降到 \(SIFormat.percent(1.0 - askDepth))。两种幅度差得越少，越容易被噪声搅混。")
            }

        case .fsk:
            let h = (2.0 * fskDev) / Self.bitRate
            let readouts: [(String, String, String?)] = [
                ("发 0 / 发 1 的频率", "\(SIFormat.fixed(Self.carrier - fskDev, decimals: 2)) / \(SIFormat.fixed(Self.carrier + fskDev, decimals: 2)) kHz", nil),
                ("调制指数 h", SIFormat.fixed(h, decimals: 1), "2Δf ÷ 比特率"),
                ("占用带宽", SIFormat.formatSI(2.0 * (fskDev + Self.bitRate) * 1000.0, unit: "Hz"), "约 2 × (Δf + 比特率)"),
            ]
            if fskDev == 0 {
                return (readouts, .bad, "频偏 0：两个频率重合，发 0 和发 1 没有区别。")
            } else if h <= 0.7 {
                return (readouts, .neutral, "调制指数 h = \(SIFormat.fixed(h, decimals: 1))：两个频率只差一点，肉眼几乎看不出，接收机却分得清，占的带宽也小。蓝牙的 GFSK 就取 h ≈ 0.5。")
            } else {
                return (readouts, .neutral, "FSK：发 1 用高一点的频率，发 0 用低一点的，幅度不变。频偏越大越好分辨，占的带宽也越宽。")
            }

        case .bpsk:
            let readouts: [(String, String, String?)] = [
                ("相位差", "\(SIFormat.fixed(pskShift, decimals: 0))°", nil),
                ("每个符号", "1 比特", nil),
                ("占用带宽", SIFormat.formatSI(2.0 * Self.bitRate * 1000.0, unit: "Hz"), "约 2 × 比特率"),
            ]
            if pskShift == 0 {
                return (readouts, .bad, "相位差 0：发 0 和发 1 的波形一模一样，接收机分不出来。")
            } else if pskShift == 180 {
                return (readouts, .good, "BPSK：发 0 时把载波倒过来（相位差 180°）。两种波形正好相反，是两个符号能拉开的最大距离，所以最抗噪声。看比特交界处波形的突然翻转。")
            } else {
                return (readouts, .warn, "相位差只有 \(SIFormat.fixed(pskShift, decimals: 0))°：两种波形比较像，同样的噪声下比 180° 的 BPSK 更容易判错。")
            }
        }
    }

    @ViewBuilder
    private func modeSlider() -> some View {
        switch mode {
        case .am:
            LabSlider(label: "调制深度", value: $amDepth, min: 0, max: 1.5, step: 0.05, format: { SIFormat.percent($0) }, color: LabTheme.Trace.voltage)
        case .fm:
            LabSlider(label: "频偏 Δf", value: $fmDev, min: 0, max: 2, step: 0.05, format: { SIFormat.formatSI($0 * 1000.0, unit: "Hz") }, color: LabTheme.Trace.voltage)
        case .ask:
            LabSlider(label: "调制深度", value: $askDepth, min: 0, max: 1, step: 0.05, format: { SIFormat.percent($0) }, color: LabTheme.Trace.voltage)
        case .fsk:
            LabSlider(label: "频偏 Δf", value: $fskDev, min: 0, max: 2, step: 0.05, format: { SIFormat.formatSI($0 * 1000.0, unit: "Hz") }, color: LabTheme.Trace.voltage)
        case .bpsk:
            LabSlider(label: "0 和 1 的相位差", value: $pskShift, min: 0, max: 180, step: 5, unit: "°", color: LabTheme.Trace.voltage)
        }
    }

    var body: some View {
        let digital = mode == .ask || mode == .fsk || mode == .bpsk
        let computed = computeWaveforms()
        let bitSteps: [(Double, Double)] = bits.enumerated().map { (Double($0.offset), Double($0.element)) } + [(Double(bits.count), Double(bits.last ?? 0))]
        let info = modeReadoutsAndNote()

        let modulatedSeries: [PlotSeries] = {
            var arr = [PlotSeries(points: computed.wave, label: "已调波形", color: LabTheme.Trace.voltage, width: 1.5)]
            if mode == .am {
                arr.append(PlotSeries(points: computed.envelope, label: "包络", color: LabTheme.Trace.ref, dashed: true, width: 1.5))
                arr.append(PlotSeries(points: computed.envelope.map { ($0.0, -$0.1) }, color: LabTheme.Trace.ref, dashed: true, width: 1.5))
            }
            return arr
        }()

        return LabCard(
            title: "调制实验台",
            hint: "换一种调制方式，拖动深度或频偏：上图是要传的信息，下图是送上天线的波形。",
            onReset: {
                mode = .am
                bits = Self.initialBits
                amDepth = 0.6
                fmDev = 1.5
                askDepth = 1.0
                fskDev = 1.0
                pskShift = 180.0
            }
        ) {
            LabStage {
                VStack(alignment: .leading, spacing: 12) {
                    if digital {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("要发送的 8 个比特（点一下翻转）")
                                .font(.caption)
                                .foregroundStyle(LabTheme.mutedForeground)
                            HStack(spacing: 5) {
                                ForEach(0..<bits.count, id: \.self) { i in
                                    let b = bits[i]
                                    Button {
                                        bits[i] = 1 - b
                                    } label: {
                                        Text("\(b)")
                                            .font(.subheadline.monospacedDigit().weight(.medium))
                                            .foregroundStyle(b == 1 ? LabTheme.foreground : LabTheme.mutedForeground)
                                            .frame(maxWidth: .infinity)
                                            .frame(height: 30)
                                            .background(LabTheme.background)
                                            .clipShape(RoundedRectangle(cornerRadius: 6))
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 6)
                                                    .stroke(b == 1 ? LabTheme.foreground : LabTheme.inputBorder, lineWidth: b == 1 ? 1.25 : 1)
                                            )
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel("第 \(i + 1) 位，现在是 \(b)，点击翻转")
                                }
                            }
                            .padding(.leading, 46)
                            .padding(.trailing, 14)
                        }
                    }

                    LabPlotView(
                        x: PlotAxis(min: 0, max: Self.window, label: "时间 (ms)", ticks: Self.timeTicks),
                        y: digital
                            ? PlotAxis(min: -0.3, max: 1.3, ticks: [0, 1])
                            : PlotAxis(min: -1.3, max: 1.3, ticks: [-1, 0, 1]),
                        series: [
                            digital
                                ? PlotSeries(points: bitSteps, label: "基带：比特流", color: LabTheme.Trace.second, step: true)
                                : PlotSeries(fn: { t in sin(CircuitMath.tau * Self.toneFreq * t) }, label: "基带：250 Hz 正弦", color: LabTheme.Trace.second)
                        ],
                        height: digital ? 136 : 150
                    )
                    .accessibilityLabel("基带信号随时间的波形")

                    LabPlotView(
                        x: PlotAxis(min: 0, max: Self.window, label: "时间 (ms)", ticks: Self.timeTicks),
                        y: mode == .am
                            ? PlotAxis(min: -2.6, max: 2.6, ticks: [-2, -1, 0, 1, 2])
                            : PlotAxis(min: -1.3, max: 1.3, ticks: [-1, 0, 1]),
                        series: modulatedSeries,
                        height: 190
                    )
                    .accessibilityLabel("已调波形随时间的变化")
                }
            }

            LabControls {
                LabSegmented("调制方式", selection: $mode, options: Self.modeOptions)
                modeSlider()
            }

            LabReadouts {
                LabReadout(
                    label: "载波",
                    value: SIFormat.formatSI(Self.carrier * 1000.0, unit: "Hz"),
                    sub: "为了看清，放慢了很多"
                )
                ForEach(info.readouts, id: \.label) { r in
                    LabReadout(label: r.label, value: r.value, sub: r.sub)
                }
            }

            LabNote(tone: info.tone, text: info.note)
        }
    }
}
