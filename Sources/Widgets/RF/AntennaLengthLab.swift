import SwiftUI

/// Frequency -> how long to cut a half-wave dipole and a quarter-wave monopole.
/// Mirrors `ohmwork/src/widgets/rf/AntennaLengthLab.tsx`.
struct AntennaLengthLab: View {
    /// A real wire resonates a little short of the free-space figure (end effect, finite thickness).
    private static let shortening: Double = 0.95

    private static let presets: [(label: String, f: Double)] = [
        ("433 MHz", 433.92e6),
        ("868 MHz", 868e6),
        ("2.45 GHz", 2.45e9),
        ("5.8 GHz", 5.8e9),
    ]

    @State private var f: Double = 433.92e6

    private static func dipoleAndMonopolePaths() -> (arms: Path, feed: Path, dimDipole: Path, monoArm: Path, groundLine: Path, groundTicks: Path, dimMono: Path) {
        var arms = Path()
        arms.move(to: CGPoint(x: 70, y: 24))
        arms.addLine(to: CGPoint(x: 70, y: 78))
        arms.move(to: CGPoint(x: 70, y: 86))
        arms.addLine(to: CGPoint(x: 70, y: 140))

        var feed = Path()
        feed.move(to: CGPoint(x: 70, y: 78))
        feed.addLine(to: CGPoint(x: 48, y: 78))
        feed.move(to: CGPoint(x: 70, y: 86))
        feed.addLine(to: CGPoint(x: 48, y: 86))

        var dimDipole = Path()
        dimDipole.move(to: CGPoint(x: 94, y: 24))
        dimDipole.addLine(to: CGPoint(x: 94, y: 140))
        dimDipole.move(to: CGPoint(x: 90, y: 24))
        dimDipole.addLine(to: CGPoint(x: 98, y: 24))
        dimDipole.move(to: CGPoint(x: 90, y: 140))
        dimDipole.addLine(to: CGPoint(x: 98, y: 140))

        var monoArm = Path()
        monoArm.move(to: CGPoint(x: 200, y: 78))
        monoArm.addLine(to: CGPoint(x: 200, y: 136))

        var groundLine = Path()
        groundLine.move(to: CGPoint(x: 165, y: 140))
        groundLine.addLine(to: CGPoint(x: 235, y: 140))

        var groundTicks = Path()
        for gx in [171.0, 183.0, 195.0, 207.0, 219.0, 231.0] {
            groundTicks.move(to: CGPoint(x: gx, y: 140))
            groundTicks.addLine(to: CGPoint(x: gx - 6, y: 148))
        }

        var dimMono = Path()
        dimMono.move(to: CGPoint(x: 221, y: 78))
        dimMono.addLine(to: CGPoint(x: 221, y: 136))
        dimMono.move(to: CGPoint(x: 217, y: 78))
        dimMono.addLine(to: CGPoint(x: 225, y: 78))
        dimMono.move(to: CGPoint(x: 217, y: 136))
        dimMono.addLine(to: CGPoint(x: 225, y: 136))

        return (arms, feed, dimDipole, monoArm, groundLine, groundTicks, dimMono)
    }

    var body: some View {
        let wavelength = RfKit.c0 / f
        let dipole = (wavelength / 2.0) * Self.shortening
        let monopole = (wavelength / 4.0) * Self.shortening

        let whereText: String
        if monopole > 0.3 {
            whereText = "单极子要 \(RfKit.formatLength(monopole))，便携设备放不下，通常绕成线圈或加电感来缩短，代价是效率和带宽。"
        } else if monopole > 0.03 {
            whereText = "单极子 \(RfKit.formatLength(monopole))：做成外置的鞭状天线或弹簧天线正合适。"
        } else {
            whereText = "单极子只有 \(RfKit.formatLength(monopole))：可以直接画在 PCB 上，或者用一颗陶瓷天线。"
        }

        let paths = Self.dipoleAndMonopolePaths()

        return LabCard(
            title: "天线长度计算",
            hint: "选一个频率，看半波偶极子和四分之一波长单极子各要多长。",
            onReset: {
                f = 433.92e6
            }
        ) {
            LabStage {
                // 300 × 170. Dipole on x = 70: arms 24…78 and 86…140, fed in the gap.
                // Monopole on x = 200: 78…136 above a ground plane at y = 140.
                GeometryReader { _ in
                    Canvas { ctx, size in
                        let w: CGFloat = 300
                        let h: CGFloat = 170
                        let scale = min(size.width / w, size.height / h)
                        let ox = (size.width - w * scale) / 2.0
                        let oy = (size.height - h * scale) / 2.0
                        ctx.translateBy(x: ox, y: oy)
                        ctx.scaleBy(x: scale, y: scale)

                        let butt3 = StrokeStyle(lineWidth: 3, lineCap: .butt, lineJoin: .round)
                        let base = StrokeStyle(lineWidth: 1.75, lineCap: .round, lineJoin: .round)
                        let dimStyle = StrokeStyle(lineWidth: 1.25, lineCap: .round, lineJoin: .round)

                        RfKit.drawLabel(in: &ctx, x: 70, y: 14, text: "半波偶极子", size: 13)
                        ctx.stroke(paths.arms, with: .color(LabTheme.foreground), style: butt3)
                        ctx.stroke(paths.feed, with: .color(LabTheme.foreground), style: base)
                        RfKit.drawLabel(in: &ctx, x: 43, y: 86.5, text: "馈线", anchor: .end, size: 12, color: LabTheme.mutedForeground)
                        ctx.stroke(paths.dimDipole, with: .color(LabTheme.mutedForeground), style: dimStyle)
                        RfKit.drawLabel(in: &ctx, x: 102, y: 79, text: "总长", anchor: .start, size: 12, color: LabTheme.mutedForeground)
                        RfKit.drawLabel(in: &ctx, x: 102, y: 95, text: RfKit.formatLength(dipole), anchor: .start, size: 13, weight: .semibold, color: LabTheme.Trace.voltage)

                        RfKit.drawLabel(in: &ctx, x: 200, y: 14, text: "λ/4 单极子", size: 13)
                        ctx.stroke(paths.monoArm, with: .color(LabTheme.foreground), style: butt3)
                        ctx.stroke(paths.groundLine, with: .color(LabTheme.foreground), style: base)
                        ctx.stroke(paths.groundTicks, with: .color(LabTheme.mutedForeground), style: dimStyle)
                        ctx.stroke(paths.dimMono, with: .color(LabTheme.mutedForeground), style: dimStyle)
                        RfKit.drawLabel(in: &ctx, x: 229, y: 111.5, text: RfKit.formatLength(monopole), anchor: .start, size: 13, weight: .semibold, color: LabTheme.Trace.voltage)
                        RfKit.drawLabel(in: &ctx, x: 200, y: 164, text: "地平面（代替另一半）", size: 12, color: LabTheme.mutedForeground)
                    }
                }
                .aspectRatio(300.0 / 170.0, contentMode: .fit)
                .frame(maxWidth: 300 * 1.4)
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("半波偶极子总长 \(RfKit.formatLength(dipole))，四分之一波长单极子长 \(RfKit.formatLength(monopole))")
            }

            LabControls {
                LabSlider(
                    label: "工作频率",
                    value: $f,
                    min: 50e6,
                    max: 6e9,
                    format: { SIFormat.formatSI($0, unit: "Hz", digits: 5) },
                    log: true
                )

                VStack(alignment: .leading, spacing: 6) {
                    Text("常用频率")
                        .font(.caption)
                        .foregroundStyle(LabTheme.mutedForeground)

                    RfFlowLayout(spacing: 6) {
                        ForEach(Self.presets, id: \.label) { preset in
                            RfChipButton(title: preset.label, isSelected: f == preset.f) {
                                f = preset.f
                            }
                        }
                    }
                }
            }

            LabReadouts {
                LabReadout(label: "波长 λ", value: RfKit.formatLength(wavelength))
                LabReadout(
                    label: "半波偶极子总长",
                    value: RfKit.formatLength(dipole),
                    color: LabTheme.Trace.voltage,
                    sub: "0.95 × λ/2"
                )
                LabReadout(
                    label: "λ/4 单极子",
                    value: RfKit.formatLength(monopole),
                    color: LabTheme.Trace.voltage,
                    sub: "0.95 × λ/4"
                )
            }

            LabNote(text: "\(whereText)这是空气里一根细导线的长度；画在电路板上或包进塑料外壳后还要再短一些，最后以实测为准。")
        }
    }
}
