import SwiftUI

/// A dipole of adjustable length: the standing wave of current on it, and the radiation pattern that current produces.
/// Mirrors `ohmwork/src/widgets/rf/DipolePatternLab.tsx`.
struct DipolePatternLab: View {
    private static let presets: [(Double, String)] = [
        (0.5, "0.5 λ"),
        (1.0, "1 λ"),
        (1.25, "1.25 λ"),
        (1.5, "1.5 λ"),
    ]

    // polar plot: 280 × 264, centre (140, 134), radius 100
    private static let cx: CGFloat = 140
    private static let cy: CGFloat = 134
    private static let radius: CGFloat = 100

    // current plot: 270 × 128, antenna on y = 66, one wavelength = 160 px
    private static let ax: CGFloat = 135
    private static let ay: CGFloat = 66
    private static let pxPerWavelength: CGFloat = 160

    @State private var length: Double = 0.5

    /// Far field of a thin centre-fed dipole with a sinusoidal current, θ measured
    /// from the wire: |cos(kL/2·cos θ) − cos(kL/2)| / sin θ, with kL/2 = π·L/λ.
    private static func field(_ length: Double, _ theta: Double) -> Double {
        let s = sin(theta)
        if abs(s) < 1e-6 { return 0 }
        let a = Double.pi * length
        return abs((cos(a * cos(theta)) - cos(a)) / s)
    }

    /// Peak direction, −3 dB width of the main lobe, and directivity by integrating the pattern over the sphere.
    private static func analyse(_ length: Double) -> (max: Double, peakDeg: Double, widthDeg: Double, dbi: Double) {
        let n = 1440
        let step = Double.pi / Double(n)
        var maxVal = 0.0
        var peak = Double.pi / 2.0
        var integral = 0.0
        for i in 0...n {
            let theta = Double(i) * step
            let f = field(length, theta)
            if i <= n / 2 && f > maxVal + 1e-9 {
                maxVal = f
                peak = theta
            }
            integral += (i == 0 || i == n ? 0.5 : 1.0) * f * f * sin(theta) * step
        }
        let half = maxVal * sqrt(0.5)
        var lo = peak
        var hi = peak
        while lo > 0 && field(length, lo) >= half { lo -= step }
        while hi < Double.pi && field(length, hi) >= half { hi += step }
        let directivity = integral > 0 ? (2.0 * maxVal * maxVal) / integral : 1.0
        return (
            max: maxVal > 0 ? maxVal : 1.0,
            peakDeg: (peak * 180.0) / Double.pi,
            widthDeg: ((hi - lo) * 180.0) / Double.pi,
            dbi: 10.0 * log10(directivity)
        )
    }

    private func currentFigure(length: Double) -> some View {
        let half = length / 2.0
        let currentMax = length >= 0.5 ? 1.0 : sin(Double.pi * length)
        let armPx = CGFloat(half) * Self.pxPerWavelength

        var curve = Path()
        let steps = 120
        for i in 0...steps {
            let z = -half + (length * Double(i)) / Double(steps)
            let amp = sin(CircuitMath.tau * (half - abs(z))) / currentMax
            let pt = CGPoint(x: Self.ax + CGFloat(z) * Self.pxPerWavelength, y: Self.ay - CGFloat(36.0 * amp))
            if i == 0 { curve.move(to: pt) } else { curve.addLine(to: pt) }
        }
        var fillArea = curve
        fillArea.addLine(to: CGPoint(x: Self.ax + armPx, y: Self.ay))
        fillArea.addLine(to: CGPoint(x: Self.ax - armPx, y: Self.ay))
        fillArea.closeSubpath()

        return VStack(spacing: 4) {
            GeometryReader { _ in
                Canvas { ctx, size in
                    let w: CGFloat = 270
                    let h: CGFloat = 128
                    let scale = min(size.width / w, size.height / h)
                    ctx.translateBy(x: (size.width - w * scale) / 2.0, y: (size.height - h * scale) / 2.0)
                    ctx.scaleBy(x: scale, y: scale)

                    RfKit.drawLabel(in: &ctx, x: Self.ax, y: 14, text: "馈电点", size: 12, color: LabTheme.mutedForeground)
                    ctx.fill(fillArea, with: .color(LabTheme.Trace.current.opacity(0.12)))
                    ctx.stroke(curve, with: .color(LabTheme.Trace.current), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))

                    var wire = Path()
                    wire.move(to: CGPoint(x: Self.ax - armPx, y: Self.ay))
                    wire.addLine(to: CGPoint(x: Self.ax - 3, y: Self.ay))
                    wire.move(to: CGPoint(x: Self.ax + 3, y: Self.ay))
                    wire.addLine(to: CGPoint(x: Self.ax + armPx, y: Self.ay))
                    ctx.stroke(wire, with: .color(LabTheme.foreground), style: StrokeStyle(lineWidth: 3, lineCap: .butt))

                    var dim = Path()
                    dim.move(to: CGPoint(x: Self.ax - armPx, y: 110))
                    dim.addLine(to: CGPoint(x: Self.ax + armPx, y: 110))
                    dim.move(to: CGPoint(x: Self.ax - armPx, y: 106))
                    dim.addLine(to: CGPoint(x: Self.ax - armPx, y: 114))
                    dim.move(to: CGPoint(x: Self.ax + armPx, y: 106))
                    dim.addLine(to: CGPoint(x: Self.ax + armPx, y: 114))
                    ctx.stroke(dim, with: .color(LabTheme.mutedForeground), style: StrokeStyle(lineWidth: 1.25, lineCap: .round))

                    RfKit.drawLabel(in: &ctx, x: Self.ax, y: 125, text: "L = \(SIFormat.fixed(length, decimals: 2)) λ", size: 12, color: LabTheme.mutedForeground)
                }
            }
            .aspectRatio(270.0 / 128.0, contentMode: .fit)
            .frame(maxWidth: 270)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("长 \(SIFormat.fixed(length, decimals: 2)) 个波长的偶极子上的电流分布")

            Text("电流分布。翻到下方的部分，电流方向相反。")
                .font(.caption)
                .foregroundStyle(LabTheme.mutedForeground)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 270)
        }
    }

    private func patternFigure(length: Double, maxField: Double, peakDeg: Double, broadside: Bool) -> some View {
        var pattern = Path()
        for deg in 0...360 {
            let theta = Double(deg) * Double.pi / 180.0
            let r = Self.radius * CGFloat(Self.field(length, theta) / maxField)
            let pt = CGPoint(x: Self.cx + r * CGFloat(cos(theta)), y: Self.cy - r * CGFloat(sin(theta)))
            if deg == 0 { pattern.move(to: pt) } else { pattern.addLine(to: pt) }
        }
        pattern.closeSubpath()

        let peaks: [Double] = broadside ? [90, 270] : [peakDeg, 180 - peakDeg, 180 + peakDeg, 360 - peakDeg]
        let peakText = Int(peakDeg.rounded())

        return VStack(spacing: 4) {
            GeometryReader { _ in
                Canvas { ctx, size in
                    let w: CGFloat = 280
                    let h: CGFloat = 264
                    let scale = min(size.width / w, size.height / h)
                    ctx.translateBy(x: (size.width - w * scale) / 2.0, y: (size.height - h * scale) / 2.0)
                    ctx.scaleBy(x: scale, y: scale)

                    var grid = Path()
                    for deg in [0, 30, 60, 90, 120, 150] {
                        let rad = Double(deg) * Double.pi / 180.0
                        let dx = Self.radius * CGFloat(cos(rad))
                        let dy = Self.radius * CGFloat(sin(rad))
                        grid.move(to: CGPoint(x: Self.cx - dx, y: Self.cy + dy))
                        grid.addLine(to: CGPoint(x: Self.cx + dx, y: Self.cy - dy))
                    }
                    for r in [25.0, 50.0, 75.0] {
                        grid.addEllipse(in: CGRect(x: Self.cx - r, y: Self.cy - r, width: r * 2, height: r * 2))
                    }
                    ctx.stroke(grid, with: .color(LabTheme.border), lineWidth: 1)

                    let outer = Path(ellipseIn: CGRect(x: Self.cx - Self.radius, y: Self.cy - Self.radius, width: Self.radius * 2, height: Self.radius * 2))
                    ctx.stroke(outer, with: .color(LabTheme.inputBorder), lineWidth: 1)

                    let halfR = Self.radius * CGFloat(sqrt(0.5))
                    let halfCircle = Path(ellipseIn: CGRect(x: Self.cx - halfR, y: Self.cy - halfR, width: halfR * 2, height: halfR * 2))
                    ctx.stroke(halfCircle, with: .color(LabTheme.mutedForeground), style: StrokeStyle(lineWidth: 1, dash: [3, 4]))

                    ctx.fill(pattern, with: .color(LabTheme.Trace.voltage.opacity(0.12)))
                    ctx.stroke(pattern, with: .color(LabTheme.Trace.voltage), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))

                    var dipole = Path()
                    dipole.move(to: CGPoint(x: Self.cx - 14, y: Self.cy))
                    dipole.addLine(to: CGPoint(x: Self.cx - 3, y: Self.cy))
                    dipole.move(to: CGPoint(x: Self.cx + 3, y: Self.cy))
                    dipole.addLine(to: CGPoint(x: Self.cx + 14, y: Self.cy))
                    ctx.stroke(dipole, with: .color(LabTheme.foreground), style: StrokeStyle(lineWidth: 3, lineCap: .butt))

                    for deg in peaks {
                        let rad = deg * Double.pi / 180.0
                        let px = Self.cx + Self.radius * CGFloat(cos(rad))
                        let py = Self.cy - Self.radius * CGFloat(sin(rad))
                        let dot = Path(ellipseIn: CGRect(x: px - 4, y: py - 4, width: 8, height: 8))
                        ctx.fill(dot, with: .color(LabTheme.Trace.voltage))
                        ctx.stroke(dot, with: .color(LabTheme.sunken), lineWidth: 1.5)
                    }

                    RfKit.drawLabel(in: &ctx, x: Self.cx, y: 21, text: "90°（垂直于天线）", size: 12, color: LabTheme.mutedForeground)
                    RfKit.drawLabel(in: &ctx, x: Self.cx, y: 254, text: "90°", size: 12, color: LabTheme.mutedForeground)
                    RfKit.drawLabel(in: &ctx, x: Self.cx + Self.radius + 6, y: Self.cy + 4, text: "0°", anchor: .start, size: 12, color: LabTheme.mutedForeground)
                    RfKit.drawLabel(in: &ctx, x: Self.cx - Self.radius - 6, y: Self.cy + 4, text: "180°", anchor: .end, size: 12, color: LabTheme.mutedForeground)
                }
            }
            .aspectRatio(280.0 / 264.0, contentMode: .fit)
            .frame(maxWidth: 280)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("长 \(SIFormat.fixed(length, decimals: 2)) 个波长的偶极子的方向图，最强方向与天线成 \(peakText) 度")

            Text("方向图：离中心越远，这个方向辐射越强。虚线圈是半功率（−3 dB）。")
                .font(.caption)
                .foregroundStyle(LabTheme.mutedForeground)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 280)
        }
    }

    var body: some View {
        let stats = Self.analyse(length)
        let broadside = stats.peakDeg > 89.5
        let peakText = Int(stats.peakDeg.rounded())

        let tone: LabNoteTone
        let note: String
        if !broadside {
            tone = .warn
            note = "主瓣分裂了：天线上方向相反的几段电流在垂直方向互相抵消，最强的方向歪到了 \(peakText)° 和 \(180 - peakText)°。天线不是越长越好。"
        } else if length > 1.02 {
            tone = .neutral
            note = "超过一个波长：天线上出现了方向相反的电流（曲线翻到下方的部分），方向图冒出旁瓣。1.25λ 附近垂直方向的增益最高，约 5.2 dBi，再长主瓣就要分裂。"
        } else if length >= 0.6 {
            tone = .neutral
            note = "天线加长，主瓣变扁变窄，增益升高。但接近一个波长时，馈电点正好落在电流的零点上，阻抗高达上千欧，很难直接接 50 Ω 的线。"
        } else if length > 0.4 {
            tone = .good
            note = "半波偶极子：电流在中间最大、两端为零，馈电点阻抗约 73 Ω，容易匹配。垂直于天线的方向最强，顺着天线的方向什么也收不到。"
        } else {
            tone = .warn
            note = "比半波短很多的「电小天线」：方向图几乎没变，理想增益也只低零点几 dB。代价在别处：辐射电阻只剩几欧到十几欧，还串着很大的容抗，难匹配、带宽窄，损耗吃掉大半功率。"
        }

        return LabCard(
            title: "偶极子的电流与方向图",
            hint: "拖动天线长度：上图是导线上的电流驻波，下图是它向各个方向辐射的强弱。",
            onReset: {
                length = 0.5
            }
        ) {
            LabStage {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .center, spacing: 28) {
                        currentFigure(length: length)
                        patternFigure(length: length, maxField: stats.max, peakDeg: stats.peakDeg, broadside: broadside)
                    }
                    .frame(maxWidth: .infinity)

                    VStack(spacing: 16) {
                        currentFigure(length: length)
                        patternFigure(length: length, maxField: stats.max, peakDeg: stats.peakDeg, broadside: broadside)
                    }
                    .frame(maxWidth: .infinity)
                }
            }

            LabControls {
                LabSlider(
                    label: "天线总长 L",
                    value: $length,
                    min: 0.1,
                    max: 1.5,
                    step: 0.01,
                    format: { "\(SIFormat.fixed($0, decimals: 2)) λ" }
                )

                VStack(alignment: .leading, spacing: 6) {
                    Text("常见长度")
                        .font(.caption)
                        .foregroundStyle(LabTheme.mutedForeground)

                    RfFlowLayout(spacing: 6) {
                        ForEach(Self.presets, id: \.0) { preset in
                            RfChipButton(title: preset.1, isSelected: length == preset.0) {
                                length = preset.0
                            }
                        }
                    }
                }
            }

            LabReadouts {
                LabReadout(
                    label: "最强方向（与天线的夹角）",
                    value: broadside ? "90°" : "\(peakText)° 和 \(180 - peakText)°",
                    color: LabTheme.Trace.voltage,
                    sub: broadside ? "垂直于天线" : "偏离了垂直方向"
                )
                LabReadout(
                    label: "主瓣宽度（−3 dB）",
                    value: "\(SIFormat.fixed(stats.widthDeg, decimals: 0))°"
                )
                LabReadout(
                    label: "增益（理想、无损耗）",
                    value: "\(SIFormat.fixed(stats.dbi, decimals: 2)) dBi",
                    sub: abs(length - 0.5) < 0.005 ? "半波偶极子的标准值" : nil
                )
            }

            LabNote(tone: tone, text: note)
        }
    }
}
