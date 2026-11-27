import Combine
import SwiftUI

private struct RfBand: Identifiable {
    let id: String
    let chip: String?
    /// 0: licensed services (upper row). 1: licence-free bands (lower row).
    let row: Int
    let ranges: [(Double, Double)]
    let jump: Double
    let note: String
}

private struct ItuBand {
    let to: Double
    let code: String
    let name: String
    let note: String
}

/// Frequency -> wavelength -> antenna size, on a map of who uses which part of the spectrum.
/// Mirrors `ohmwork/src/widgets/rf/WavelengthLab.tsx`.
struct WavelengthLab: View {
    private static let fMin: Double = 1e5
    private static let fMax: Double = 1e11
    private static let decades: Double = 6
    private static let nearFactor: Double = 1.015

    private static let licensedColor = LabTheme.catPurple
    private static let freeColor = LabTheme.catTeal

    private static let bands: [RfBand] = [
        RfBand(
            id: "mw",
            chip: "中波广播",
            row: 0,
            ranges: [(526.5e3, 1606.5e3)],
            jump: 1e6,
            note: "中波广播（526.5–1606.5 kHz）：调幅电台。波长几百米，能贴着地面绕过山丘，夜里还会被电离层反射到上千公里外。"
        ),
        RfBand(
            id: "nfc",
            chip: "NFC",
            row: 1,
            ranges: [(13.553e6, 13.567e6)],
            jump: 13.56e6,
            note: "13.56 MHz：NFC 和公交卡、门禁卡。波长 22 m，读卡距离却只有几厘米，靠的是两个线圈之间的磁场耦合，不是辐射出去的电磁波。"
        ),
        RfBand(
            id: "fm",
            chip: "调频广播",
            row: 0,
            ranges: [(87.5e6, 108e6)],
            jump: 98e6,
            note: "调频广播（87.5–108 MHz）：波长约 3 m，基本只能传到看得见的范围，所以每座城市都有自己的发射塔。"
        ),
        RfBand(
            id: "433",
            chip: "433 MHz",
            row: 1,
            ranges: [(433.05e6, 434.79e6)],
            jump: 433.92e6,
            note: "433 MHz 免许可频段（433.05–434.79 MHz）：车钥匙、遥控插座、无线门铃。绕射好，但整段只有 1.74 MHz 宽，传不快。"
        ),
        RfBand(
            id: "868",
            chip: "868 MHz",
            row: 1,
            ranges: [(863e6, 870e6)],
            jump: 868e6,
            note: "868 MHz（863–870 MHz）：欧洲的免许可频段，LoRa 和无线抄表在用。中国的 LoRa 设备多用 470–510 MHz。"
        ),
        RfBand(
            id: "915",
            chip: "915 MHz",
            row: 1,
            ranges: [(902e6, 928e6)],
            jump: 915e6,
            note: "915 MHz（902–928 MHz）：美洲的免许可频段，LoRa、Z-Wave 在用。在中国和欧洲，这一段分给了别的业务，不能随便用。"
        ),
        RfBand(
            id: "gnss",
            chip: "GPS L1",
            row: 0,
            ranges: [(1559e6, 1610e6)],
            jump: 1575.42e6,
            note: "卫星导航 L1（1575.42 MHz）：GPS L1 和北斗 B1C 都以它为中心。卫星在两万公里外，信号到地面时比噪声还弱，要靠扩频才能捞出来。"
        ),
        RfBand(
            id: "cell",
            chip: "蜂窝",
            row: 0,
            ranges: [
                (703e6, 960e6),
                (1710e6, 2200e6),
                (2300e6, 2400e6),
                (2496e6, 2690e6),
                (3300e6, 4200e6),
                (4400e6, 5000e6),
            ],
            jump: 1.8e9,
            note: "蜂窝移动通信（2G–5G）：各国分配不同，大致集中在 700–960 MHz、1.7–2.7 GHz 和 3.3–5 GHz。运营商买下执照，独占使用。"
        ),
        RfBand(
            id: "2g4",
            chip: "2.4 GHz",
            row: 1,
            ranges: [(2400e6, 2483.5e6)],
            jump: 2.45e9,
            note: "2.4 GHz 免许可频段（2400–2483.5 MHz）：全球通用。Wi-Fi、蓝牙、Zigbee、无线鼠标和微波炉，都挤在这 83.5 MHz 里。"
        ),
        RfBand(
            id: "wifi5",
            chip: "5 GHz Wi-Fi",
            row: 1,
            ranges: [(5150e6, 5850e6)],
            jump: 5.5e9,
            note: "5 GHz Wi-Fi（5150–5850 MHz，各国开放的子段不同）：可用带宽是 2.4 GHz 频段的好几倍，更快也更清净，但穿墙更差。"
        ),
        RfBand(
            id: "mmw",
            chip: "5G 毫米波",
            row: 0,
            ranges: [(24.25e9, 29.5e9)],
            jump: 28e9,
            note: "5G 毫米波（24.25–29.5 GHz 一带）：单个信道就有几百 MHz 宽，速率极高，但一堵墙、一棵树就能挡住。"
        ),
        RfBand(
            id: "60g",
            chip: nil,
            row: 1,
            ranges: [(57e9, 66e9)],
            jump: 60e9,
            note: "60 GHz 免许可频段（57–66 GHz）：WiGig 和手势、存在检测雷达。氧气会吸收这个频率，又穿不了墙，基本只在一个房间里用。"
        ),
        RfBand(
            id: "radar",
            chip: nil,
            row: 0,
            ranges: [(76e9, 81e9)],
            jump: 77e9,
            note: "车载毫米波雷达（76–81 GHz）：波长不到 4 mm，一整排天线可以直接做在芯片封装上。"
        ),
    ]

    private static let ituBands: [ItuBand] = [
        ItuBand(to: 3e5, code: "LF", name: "低频（长波）", note: "低频（长波）：波长上千米，沿地面能传几千公里，用于导航和授时。可用带宽极小，传不了多少数据。"),
        ItuBand(to: 3e6, code: "MF", name: "中频（中波）", note: "中频：除了中波广播，还有航海通信和业余无线电。波长几百米，天线只能是铁塔或长线。"),
        ItuBand(to: 3e7, code: "HF", name: "高频（短波）", note: "高频（短波）：能被电离层反射回地面，一跳上千公里。短波广播、远洋通信、业余无线电在用。"),
        ItuBand(to: 3e8, code: "VHF", name: "甚高频", note: "甚高频：对讲机、航空通信、调频广播。电离层不再反射，基本按视距传播。"),
        ItuBand(to: 3e9, code: "UHF", name: "特高频", note: "特高频：电视、对讲机、手机、Wi-Fi、蓝牙都在这里。天线只有几厘米到几十厘米，穿墙绕射还过得去，是最拥挤的一段。"),
        ItuBand(to: 3e10, code: "SHF", name: "超高频", note: "超高频（厘米波）：卫星电视、雷达、点对点微波。带宽充裕，但几乎只走直线，怕遮挡。"),
        ItuBand(to: .infinity, code: "EHF", name: "极高频（毫米波）", note: "极高频（毫米波）：带宽极大，但雨、墙甚至树叶都会明显削弱信号，只适合短距离或对准了的波束。"),
    ]
    private static let ituEdges: [Double] = [fMin, 3e5, 3e6, 3e7, 3e8, 3e9, 3e10, fMax]
    private static let ticks = ["100 kHz", "1 MHz", "10 MHz", "100 MHz", "1 GHz", "10 GHz", "100 GHz"]

    @State private var f: Double = 2.45e9
    @State private var playing: Bool = true
    @State private var t: Double = 0
    @State private var lastTick: Date? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let ticker = Timer.publish(every: 1.0 / 60.0, on: .main, in: .common).autoconnect()

    private static func findBand(_ f: Double) -> (band: RfBand, inside: Bool)? {
        let order = bands.filter { $0.row == 1 } + bands.filter { $0.row == 0 }
        if let inside = order.first(where: { b in b.ranges.contains { f >= $0.0 && f <= $0.1 } }) {
            return (inside, true)
        }
        if let near = order.first(where: { b in b.ranges.contains { f >= $0.0 / nearFactor && f <= $0.1 * nearFactor } }) {
            return (near, false)
        }
        return nil
    }

    private static func antennaSize(_ quarter: Double) -> String {
        if quarter >= 100 { return "上百米的铁塔" }
        if quarter >= 10 { return "几十米高的塔" }
        if quarter >= 1 { return "几米长的拉杆" }
        if quarter >= 0.1 { return "一根小棒" }
        if quarter >= 0.01 { return "能画在电路板上" }
        if quarter >= 0.001 { return "指甲盖上能放一排" }
        return "能做进芯片封装"
    }

    private func drawTravellingWave(ctx: inout GraphicsContext, width w: CGFloat, wavelength: Double) {
        let span = pow(10.0, ceil(log10(wavelength)))
        let cycles = span / wavelength
        let x0: CGFloat = 16
        let pw = w - 32
        let lpx = pw / CGFloat(cycles)
        let shift = CGFloat(t * 0.12) * pw
        let n = 240

        RfKit.drawLabel(
            in: &ctx,
            x: x0,
            y: 12,
            text: "一个波长 λ = \(RfKit.formatLength(wavelength))",
            anchor: .start,
            size: 12,
            color: LabTheme.mutedForeground
        )

        var bracket = Path()
        bracket.move(to: CGPoint(x: x0, y: 22))
        bracket.addLine(to: CGPoint(x: x0 + lpx, y: 22))
        bracket.move(to: CGPoint(x: x0, y: 18))
        bracket.addLine(to: CGPoint(x: x0, y: 26))
        bracket.move(to: CGPoint(x: x0 + lpx, y: 18))
        bracket.addLine(to: CGPoint(x: x0 + lpx, y: 26))
        ctx.stroke(bracket, with: .color(LabTheme.mutedForeground), lineWidth: 1.25)

        var zeroLine = Path()
        zeroLine.move(to: CGPoint(x: x0, y: 52))
        zeroLine.addLine(to: CGPoint(x: x0 + pw, y: 52))
        ctx.stroke(zeroLine, with: .color(LabTheme.border), lineWidth: 1)

        var wave = Path()
        for i in 0...n {
            let x = pw * CGFloat(i) / CGFloat(n)
            let y = 52.0 - 18.0 * sin(CircuitMath.tau * Double(x - shift) / Double(lpx))
            let pt = CGPoint(x: x0 + x, y: CGFloat(y))
            if i == 0 {
                wave.move(to: pt)
            } else {
                wave.addLine(to: pt)
            }
        }
        ctx.stroke(wave, with: .color(LabTheme.Trace.voltage), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))

        var ruler = Path()
        ruler.move(to: CGPoint(x: x0, y: 82))
        ruler.addLine(to: CGPoint(x: x0 + pw, y: 82))
        for i in 0...10 {
            let x = x0 + (pw * CGFloat(i)) / 10.0
            ruler.move(to: CGPoint(x: x, y: 82))
            ruler.addLine(to: CGPoint(x: x, y: i % 5 == 0 ? 88 : 85))
        }
        ctx.stroke(ruler, with: .color(LabTheme.inputBorder), lineWidth: 1)

        RfKit.drawLabel(in: &ctx, x: x0, y: 101, text: "0", anchor: .start, size: 12, color: LabTheme.faintForeground)
        RfKit.drawLabel(in: &ctx, x: x0 + pw / 2, y: 101, text: RfKit.formatLength(span / 2.0), anchor: .middle, size: 12, color: LabTheme.faintForeground)
        RfKit.drawLabel(in: &ctx, x: x0 + pw, y: 101, text: RfKit.formatLength(span), anchor: .end, size: 12, color: LabTheme.faintForeground)
    }

    private func drawSpectrumStrip(ctx: inout GraphicsContext, width w: CGFloat, activeId: String?) {
        let ituIndex = Self.ituBands.firstIndex(where: { f < $0.to }) ?? (Self.ituBands.count - 1)
        let x0: CGFloat = 16
        let pw = w - 32
        let fx: (Double) -> CGFloat = { hz in
            x0 + CGFloat(log10(hz / Self.fMin) / Self.decades) * pw
        }
        let sparse = pw < 420
        let cx = fx(f)

        // ITU band names
        for (i, b) in Self.ituBands.enumerated() {
            let mid = (fx(Self.ituEdges[i]) + fx(Self.ituEdges[i + 1])) / 2.0
            RfKit.drawLabel(
                in: &ctx,
                x: mid,
                y: 13,
                text: b.code,
                anchor: .middle,
                size: 12,
                weight: i == ituIndex ? .semibold : .regular,
                color: i == ituIndex ? LabTheme.foreground : LabTheme.faintForeground
            )
        }

        // ITU dividers
        var dividers = Path()
        for edge in Self.ituEdges.dropFirst().dropLast() {
            let ex = fx(edge)
            dividers.move(to: CGPoint(x: ex, y: 3))
            dividers.addLine(to: CGPoint(x: ex, y: 56))
        }
        ctx.stroke(dividers, with: .color(LabTheme.border), lineWidth: 1)

        // Background tracks
        ctx.fill(Path(roundedRect: CGRect(x: x0, y: 20, width: pw, height: 14), cornerRadius: 2), with: .color(LabTheme.muted))
        ctx.fill(Path(roundedRect: CGRect(x: x0, y: 38, width: pw, height: 14), cornerRadius: 2), with: .color(LabTheme.muted))

        // Service allocations
        for b in Self.bands {
            let col = b.row == 0 ? Self.licensedColor : Self.freeColor
            let alpha: Double = b.id == activeId ? 1.0 : 0.4
            for (lo, hi) in b.ranges {
                let bw = max(3, fx(hi) - fx(lo))
                let bx = (fx(lo) + fx(hi)) / 2.0 - bw / 2.0
                let by: CGFloat = b.row == 0 ? 20 : 38
                ctx.fill(
                    Path(roundedRect: CGRect(x: bx, y: by, width: bw, height: 14), cornerRadius: 1.5),
                    with: .color(col.opacity(alpha))
                )
            }
        }

        // Frequency axis
        var axis = Path()
        axis.move(to: CGPoint(x: x0, y: 56))
        axis.addLine(to: CGPoint(x: x0 + pw, y: 56))
        for (i, text) in Self.ticks.enumerated() {
            let x = x0 + (pw * CGFloat(i)) / CGFloat(Self.decades)
            let labelled = !sparse || i % 2 == 0
            axis.move(to: CGPoint(x: x, y: 56))
            axis.addLine(to: CGPoint(x: x, y: labelled ? 61 : 59))
            if labelled {
                let lx = i == 0 ? x - 6 : (i == Int(Self.decades) ? x + 6 : x)
                let anchor: TextAnchor = i == 0 ? .start : (i == Int(Self.decades) ? .end : .middle)
                RfKit.drawLabel(in: &ctx, x: lx, y: 74, text: text, anchor: anchor, size: 12, color: LabTheme.faintForeground)
            }
        }
        ctx.stroke(axis, with: .color(LabTheme.inputBorder), lineWidth: 1)

        // Cursor line + triangle
        var cursorLine = Path()
        cursorLine.move(to: CGPoint(x: cx, y: 18))
        cursorLine.addLine(to: CGPoint(x: cx, y: 56))
        ctx.stroke(cursorLine, with: .color(LabTheme.foreground), style: StrokeStyle(lineWidth: 1.5, lineCap: .round))

        var tri = Path()
        tri.move(to: CGPoint(x: cx - 4, y: 16))
        tri.addLine(to: CGPoint(x: cx + 4, y: 16))
        tri.addLine(to: CGPoint(x: cx, y: 22))
        tri.closeSubpath()
        ctx.fill(tri, with: .color(LabTheme.foreground))
        ctx.stroke(tri, with: .color(LabTheme.foreground), style: StrokeStyle(lineWidth: 1, lineJoin: .round))
    }

    var body: some View {
        let wavelength = RfKit.c0 / f
        let hit = Self.findBand(f)
        let itu = Self.ituBands.first(where: { f < $0.to }) ?? Self.ituBands[Self.ituBands.count - 1]
        let span = pow(10.0, ceil(log10(wavelength)))
        let noteText = hit.map { "\($0.inside ? "" : "当前频率紧挨着这一段。")\($0.band.note)" } ?? itu.note

        return LabCard(
            title: "频率、波长与频谱",
            hint: "拖动频率，或者点一个常见频段：看波长怎么变，这个频率被谁占着。",
            onReset: {
                f = 2.45e9
            },
            isPlaying: playing,
            onTogglePlay: {
                playing.toggle()
                lastTick = nil
            }
        ) {
            LabStage {
                VStack(alignment: .leading, spacing: 14) {
                    RfCanvas(
                        height: 104,
                        accessibilityLabelText: "一列向右传播的电磁波，波长 \(RfKit.formatLength(wavelength))，画面宽 \(RfKit.formatLength(span))"
                    ) { ctx, width, _ in
                        drawTravellingWave(ctx: &ctx, width: width, wavelength: wavelength)
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        RfCanvas(
                            height: 78,
                            accessibilityLabelText: "100 kHz 到 100 GHz 的无线电频谱：上排是需要执照的业务，下排是免许可频段，竖线是当前频率"
                        ) { ctx, width, _ in
                            drawSpectrumStrip(ctx: &ctx, width: width, activeId: hit?.band.id)
                        }

                        HStack(spacing: 16) {
                            HStack(spacing: 6) {
                                Circle().fill(Self.licensedColor).frame(width: 8, height: 8)
                                Text("上排：需要执照的业务")
                                    .font(.caption)
                                    .foregroundStyle(LabTheme.mutedForeground)
                            }
                            HStack(spacing: 6) {
                                Circle().fill(Self.freeColor).frame(width: 8, height: 8)
                                Text("下排：免许可频段")
                                    .font(.caption)
                                    .foregroundStyle(LabTheme.mutedForeground)
                            }
                        }
                    }
                }
            }

            LabControls {
                LabSlider(
                    label: "频率 f",
                    value: $f,
                    min: Self.fMin,
                    max: Self.fMax,
                    format: { SIFormat.formatSI($0, unit: "Hz", digits: 6) },
                    log: true
                )

                VStack(alignment: .leading, spacing: 6) {
                    Text("跳到常见频段")
                        .font(.caption)
                        .foregroundStyle(LabTheme.mutedForeground)

                    RfFlowLayout(spacing: 6) {
                        ForEach(Self.bands.filter { $0.chip != nil }) { band in
                            RfChipButton(
                                title: band.chip ?? "",
                                dotColor: band.row == 0 ? Self.licensedColor : Self.freeColor,
                                isSelected: hit?.band.id == band.id
                            ) {
                                f = band.jump
                            }
                        }
                    }
                }
            }

            LabReadouts {
                LabReadout(
                    label: "波长 λ = c/f",
                    value: RfKit.formatLength(wavelength),
                    color: LabTheme.Trace.voltage
                )
                LabReadout(
                    label: "λ/4 天线",
                    value: RfKit.formatLength(wavelength / 4.0),
                    sub: Self.antennaSize(wavelength / 4.0)
                )
                LabReadout(
                    label: "λ/10",
                    value: RfKit.formatLength(wavelength / 10.0),
                    sub: "导线比这长就按射频对待"
                )
                LabReadout(
                    label: "所在频段",
                    value: itu.code,
                    sub: itu.name
                )
            }

            LabNote(text: noteText)
        }
        .onReceive(ticker) { tickDate in
            guard playing, !reduceMotion else {
                lastTick = nil
                return
            }
            guard let prev = lastTick else {
                lastTick = tickDate
                return
            }
            let dt = min(0.05, max(0, tickDate.timeIntervalSince(prev)))
            lastTick = tickDate
            t += dt
        }
    }
}
