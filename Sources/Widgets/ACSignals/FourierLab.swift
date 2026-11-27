import SwiftUI

private enum FourierShape: String, Hashable {
    case square, saw, triangle

    var displayName: String {
        switch self {
        case .square: return "方波"
        case .saw: return "锯齿波"
        case .triangle: return "三角波"
        }
    }

    var idealPoints: [(Double, Double)] {
        switch self {
        case .square:
            return [(0, 1), (0.5, 1), (0.5, -1), (1, -1), (1, 1), (1.5, 1), (1.5, -1), (2, -1)]
        case .saw:
            return [(0, 0), (0.5, 1), (0.5, -1), (1.5, 1), (1.5, -1), (2, 0)]
        case .triangle:
            return [(0, 0), (0.25, 1), (0.75, -1), (1.25, 1), (1.75, -1), (2, 0)]
        }
    }

    /// Mean square of the ideal wave (Parseval: each harmonic of amplitude b carries b²/2 of it).
    var meanSquare: Double {
        switch self {
        case .square: return 1.0
        case .saw: return 1.0 / 3.0
        case .triangle: return 1.0 / 3.0
        }
    }

    /// Fourier sine coefficient of the n-th harmonic, for a wave that swings between −1 and +1.
    func coeff(_ n: Int) -> Double {
        let odd = n % 2 == 1
        switch self {
        case .square:
            return odd ? 4.0 / (.pi * Double(n)) : 0.0
        case .saw:
            return ((odd ? 1.0 : -1.0) * 2.0) / (.pi * Double(n))
        case .triangle:
            guard odd else { return 0.0 }
            let sign = ((n - 1) / 2) % 2 == 0 ? 1.0 : -1.0
            return sign * (8.0 / (.pi * .pi * Double(n * n)))
        }
    }
}

private enum SpectrumScale: String, Hashable {
    case linear, db
}

/// The spectrum: one bar per harmonic. Harmonics above `upTo` are drawn faint: they are not in the sum.
private struct SpectrumBarsView: View {
    let amps: [Double]
    let upTo: Int
    let scale: SpectrumScale

    private let maxN = 30
    private let chartHeight: CGFloat = 210

    var body: some View {
        let db = scale == .db
        let lo: Double = db ? -60 : 0
        let hi: Double = db ? 5 : 1.4
        let yTicks: [Double] = db ? [-60, -40, -20, 0] : [0, 0.5, 1]
        let xTicks: [Int] = [1, 5, 10, 15, 20, 25, 30]

        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 16) {
                HStack(spacing: 6) {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(LabTheme.Trace.voltage)
                        .frame(width: 10, height: 10)
                    Text("已叠加的谐波")
                        .font(.caption)
                        .foregroundStyle(LabTheme.mutedForeground)
                }
                HStack(spacing: 6) {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(LabTheme.inputBorder)
                        .frame(width: 10, height: 10)
                    Text("还没加进来的")
                        .font(.caption)
                        .foregroundStyle(LabTheme.mutedForeground)
                }
            }

            Canvas { ctx, size in
                let w = max(100, size.width)
                let h = size.height
                let mLeft: CGFloat = 44
                let mRight: CGFloat = 14
                let mTop: CGFloat = 26
                let mBottom: CGFloat = 42
                let pw = max(40, w - mLeft - mRight)
                let ph = max(40, h - mTop - mBottom)
                let slot = pw / CGFloat(maxN)
                let barW = max(2, slot * 0.62)
                let base = mTop + ph

                let yOf: (Double) -> CGFloat = { v in
                    mTop + (1.0 - CGFloat((v - lo) / (hi - lo))) * ph
                }

                // Grid lines
                var grid = Path()
                for v in yTicks {
                    let py = yOf(v)
                    grid.move(to: CGPoint(x: mLeft, y: py))
                    grid.addLine(to: CGPoint(x: mLeft + pw, y: py))
                }
                ctx.stroke(grid, with: .color(LabTheme.border), lineWidth: 1)

                // Plot border
                ctx.stroke(
                    Path(CGRect(x: mLeft, y: mTop, width: pw, height: ph)),
                    with: .color(LabTheme.inputBorder),
                    lineWidth: 1
                )

                // X tick labels
                for n in xTicks {
                    let tx = mLeft + (CGFloat(n) - 0.5) * slot
                    let txt = Text("\(n)").font(.system(size: 11).monospacedDigit()).foregroundColor(LabTheme.faintForeground)
                    ctx.draw(txt, at: CGPoint(x: tx, y: base + 12), anchor: .center)
                }

                // Y tick labels
                for v in yTicks {
                    let txt = Text(SIFormat.sig(v)).font(.system(size: 11).monospacedDigit()).foregroundColor(LabTheme.faintForeground)
                    ctx.draw(txt, at: CGPoint(x: mLeft - 6, y: yOf(v)), anchor: .trailing)
                }

                // Axis titles
                let xTitle = Text("谐波次数 n（频率 = n × 基波频率）")
                    .font(.system(size: 11))
                    .foregroundColor(LabTheme.faintForeground)
                ctx.draw(xTitle, at: CGPoint(x: mLeft + pw / 2, y: h - 8), anchor: .center)

                let yTitle = Text(db ? "谐波幅度 (dB，波形峰值为 0 dB)" : "谐波幅度（波形峰值为 1）")
                    .font(.system(size: 11))
                    .foregroundColor(LabTheme.faintForeground)
                ctx.draw(yTitle, at: CGPoint(x: 4, y: 11), anchor: .leading)

                // Bars
                for (k, a) in amps.enumerated() {
                    let n = k + 1
                    let v = db ? (a > 0 ? CircuitMath.dbV(a) : -Double.infinity) : a
                    guard v > lo else { continue }
                    let top = yOf(min(v, hi))
                    let barRect = CGRect(
                        x: mLeft + (CGFloat(n) - 0.5) * slot - barW / 2.0,
                        y: top,
                        width: barW,
                        height: max(0, base - top)
                    )
                    let radius = min(2, barW / 2.0)
                    let color = n <= upTo ? LabTheme.Trace.voltage : LabTheme.inputBorder
                    ctx.fill(Path(roundedRect: barRect, cornerRadius: radius), with: .color(color))
                }

                // Cutoff vertical line
                let cutX = mLeft + CGFloat(upTo) * slot
                let cutLeft = cutX > mLeft + pw - 100
                var cutPath = Path()
                cutPath.move(to: CGPoint(x: cutX, y: mTop))
                cutPath.addLine(to: CGPoint(x: cutX, y: base))
                ctx.stroke(
                    cutPath,
                    with: .color(LabTheme.faintForeground),
                    style: StrokeStyle(lineWidth: 1.25, dash: [4, 4])
                )
                let cutText = Text("保留到第 \(upTo) 次")
                    .font(.system(size: 11).monospacedDigit())
                    .foregroundColor(LabTheme.faintForeground)
                ctx.draw(
                    cutText,
                    at: CGPoint(x: cutX + (cutLeft ? -6 : 6), y: mTop + 11),
                    anchor: cutLeft ? .trailing : .leading
                )
            }
            .frame(height: chartHeight)
            .accessibilityLabel("各次谐波幅度的柱状图")
        }
    }
}

/// Build a square, sawtooth or triangle wave out of sine waves, one harmonic at a time, and watch its spectrum.
struct FourierLab: View {
    @State private var shape: FourierShape = .square
    @State private var upTo: Int = 5
    @State private var scale: SpectrumScale = .linear

    private let maxN = 30
    private let samples = 800
    /// The readouts quote frequencies for a 1 kHz fundamental.
    private let f0: Double = 1000

    var body: some View {
        let amps = (1...maxN).map { abs(shape.coeff($0)) }
        var synth: [(Double, Double)] = []
        synth.reserveCapacity(samples + 1)
        for k in 0...samples {
            let x = (2.0 * Double(k)) / Double(samples)
            var y = 0.0
            for n in 1...upTo {
                let b = shape.coeff(n)
                if b != 0 {
                    y += b * sin(CircuitMath.tau * Double(n) * x)
                }
            }
            synth.append((x, y))
        }

        // which harmonics are actually in the sum (a square wave has no even ones)
        let included = amps.enumerated().compactMap { k, a in
            (a > 0 && k < upTo) ? k + 1 : nil
        }
        let last = included.last ?? 1
        let power = included.reduce(0.0) { sum, n in
            sum + (amps[n - 1] * amps[n - 1]) / 2.0
        }
        let error = sqrt(max(0.0, shape.meanSquare - power) / shape.meanSquare)
        let listed: String = {
            if included.count <= 4 {
                return "第 \(included.map(String.init).joined(separator: "、")) 次"
            }
            return "第 \(included.prefix(3).map(String.init).joined(separator: "、")) … \(last) 次"
        }()

        let note: String = {
            switch shape {
            case .square:
                if included.count == 1 {
                    return "只有基波：一个幅度约 1.27（4/π）的正弦波。它和方波频率相同，但一点棱角都没有。"
                } else if last < 10 {
                    return "加到第 \(last) 次谐波：边沿变陡了，平顶还在起伏。方波只有奇次谐波，偶数那几格是空的。"
                } else {
                    return "加到第 \(last) 次谐波：已经很像方波。跳变两侧的小尖峰大约是跳变高度的 9%，谐波再多它也不会消失，只会变窄。"
                }
            case .saw:
                if included.count == 1 {
                    return "只有基波。锯齿波的奇次、偶次谐波都有，幅度按 1/n 递减。"
                } else if last < 10 {
                    return "加到第 \(last) 次谐波：斜坡成形了，但跳变的地方还很圆。跳变越陡，需要的高次谐波越多。"
                } else {
                    return "加到第 \(last) 次谐波：斜坡已经很直。和方波一样，跳变两侧的小尖峰不会随着谐波增多而消失。"
                }
            case .triangle:
                if included.count == 1 {
                    return "只用基波就很像三角波了，差距只有 \(SIFormat.percent(error))。三角波没有跳变，谐波按 1/n² 衰减，高次谐波非常弱。"
                } else {
                    return "加到第 \(last) 次谐波，差距只剩 \(SIFormat.percent(error, decimals: 1))。三角波只有尖角、没有跳变，几个谐波就够了。"
                }
            }
        }()

        let upToBinding = Binding<Double>(
            get: { Double(upTo) },
            set: { upTo = max(1, min(maxN, Int($0.rounded()))) }
        )

        return LabCard(
            title: "用正弦波拼出一个波形",
            hint: "把谐波一个一个加进来，看上图的合成波形怎样逼近理想波形，下图的频谱里哪些柱子被点亮。",
            onReset: {
                shape = .square
                upTo = 5
                scale = .linear
            }
        ) {
            LabStage {
                VStack(spacing: 16) {
                    LabPlotView(
                        x: PlotAxis(min: 0, max: 2, label: "时间 (周期)", ticks: [0, 0.5, 1, 1.5, 2]),
                        y: PlotAxis(min: -1.5, max: 1.5, label: "电压 (V)", ticks: [-1, 0, 1]),
                        series: [
                            PlotSeries(points: shape.idealPoints, label: "理想的\(shape.displayName)", color: LabTheme.Trace.ref, dashed: true),
                            PlotSeries(points: synth, label: "\(included.count) 个正弦波之和", color: LabTheme.Trace.voltage)
                        ],
                        height: 230
                    )
                    SpectrumBarsView(amps: amps, upTo: upTo, scale: scale)
                }
            }
            LabControls {
                LabSegmented("目标波形", selection: $shape, options: [
                    (.square, "方波"),
                    (.saw, "锯齿波"),
                    (.triangle, "三角波")
                ])
                LabSlider(
                    label: "保留到第几次谐波",
                    value: upToBinding,
                    min: 1,
                    max: Double(maxN),
                    step: 1,
                    format: { v in "第 \(Int(v.rounded())) 次" },
                    color: LabTheme.Trace.voltage
                )
                LabSegmented("频谱的纵轴", selection: $scale, options: [
                    (.linear, "线性"),
                    (.db, "分贝")
                ])
            }
            LabReadouts {
                LabReadout(
                    label: "已叠加",
                    value: "\(included.count) 个正弦波",
                    color: LabTheme.Trace.voltage,
                    sub: listed
                )
                LabReadout(
                    label: "最高频率成分",
                    value: SIFormat.formatSI(Double(last) * f0, unit: "Hz"),
                    sub: "基波按 1 kHz 算"
                )
                LabReadout(
                    label: "和理想波形的差距",
                    value: SIFormat.percent(error, decimals: 1),
                    sub: "均方根误差"
                )
            }
            LabNote(text: note)
        }
    }
}
