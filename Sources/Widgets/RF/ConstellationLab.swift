import SwiftUI

/// A constellation diagram with noise: ideal points, what the receiver actually sees, and which symbols it gets wrong.
/// Mirrors `ohmwork/src/widgets/rf/ConstellationLab.tsx`.
struct ConstellationLab: View {
    private enum Scheme: String, Hashable {
        case bpsk, qpsk, qam16

        var displayName: String {
            switch self {
            case .bpsk: return "BPSK"
            case .qpsk: return "QPSK"
            case .qam16: return "16-QAM"
            }
        }
    }

    private struct ConstellationPoint {
        let i: Double
        let q: Double
        let bits: String
    }

    private struct NoiseDraw {
        let pick: Double
        let ni: Double
        let nq: Double
    }

    private static let count: Int = 240
    private static let size: CGFloat = 270
    private static let mid: CGFloat = 135
    private static let unit: CGFloat = 72
    private static let edge: CGFloat = 120

    private static let schemeOptions: [(Scheme, String)] = [
        (.bpsk, "BPSK"),
        (.qpsk, "QPSK"),
        (.qam16, "16-QAM"),
    ]

    /// 240 symbols with unit-variance Gaussian noise, drawn once from a fixed seed.
    private static let draws: [NoiseDraw] = {
        let rand = RfKit.seeded(20251)
        return (0..<count).map { _ in
            let pick = rand()
            let r = sqrt(-2.0 * log(1.0 - rand()))
            let angle = 2.0 * Double.pi * rand()
            return NoiseDraw(pick: pick, ni: r * cos(angle), nq: r * sin(angle))
        }
    }()

    @State private var scheme: Scheme = .qam16
    @State private var snrDb: Double = 18

    private static func constellation(_ scheme: Scheme) -> [ConstellationPoint] {
        switch scheme {
        case .bpsk:
            return [
                ConstellationPoint(i: -1, q: 0, bits: "0"),
                ConstellationPoint(i: 1, q: 0, bits: "1"),
            ]
        case .qpsk:
            let a = sqrt(0.5)
            var out: [ConstellationPoint] = []
            for si in [1.0, -1.0] {
                for sq in [1.0, -1.0] {
                    out.append(ConstellationPoint(
                        i: si * a,
                        q: sq * a,
                        bits: "\(si < 0 ? 1 : 0)\(sq < 0 ? 1 : 0)"
                    ))
                }
            }
            return out
        case .qam16:
            let levels = [-3.0, -1.0, 1.0, 3.0]
            let gray = ["00", "01", "11", "10"]
            let a = 1.0 / sqrt(10.0)
            var out: [ConstellationPoint] = []
            for (x, li) in levels.enumerated() {
                for (y, lq) in levels.enumerated() {
                    out.append(ConstellationPoint(i: li * a, q: lq * a, bits: gray[x] + gray[y]))
                }
            }
            return out
        }
    }

    private static func boundaries(_ scheme: Scheme) -> (i: [Double], q: [Double]) {
        switch scheme {
        case .bpsk: return ([0], [])
        case .qpsk: return ([0], [0])
        case .qam16:
            let b = 2.0 / sqrt(10.0)
            return ([-b, 0, b], [-b, 0, b])
        }
    }

    /// Complementary error function (Abramowitz–Stegun 7.1.26, good to 1.5e-7) for x ≥ 0.
    private static func erfcApprox(_ x: Double) -> Double {
        let t = 1.0 / (1.0 + 0.3275911 * x)
        let poly = 0.254829592 + t * (-0.284496736 + t * (1.421413741 + t * (-1.453152027 + t * 1.061405429)))
        return t * poly * exp(-x * x)
    }

    private static func tail(_ x: Double) -> Double {
        0.5 * erfcApprox(x / sqrt(2.0))
    }

    /// Symbol error rate over additive white Gaussian noise; snr is Es/N0 as a plain ratio.
    private static func symbolErrorRate(_ scheme: Scheme, snr: Double) -> Double {
        switch scheme {
        case .bpsk:
            return tail(sqrt(2.0 * snr))
        case .qpsk:
            let p = 1.0 - tail(sqrt(snr))
            return 1.0 - p * p
        case .qam16:
            let p = 1.0 - 1.5 * tail(sqrt(snr / 5.0))
            return 1.0 - p * p
        }
    }

    var body: some View {
        let ideal = Self.constellation(scheme)
        let lines = Self.boundaries(scheme)
        let snr = pow(10.0, snrDb / 10.0)
        let sigma = sqrt(1.0 / (2.0 * snr))

        let received: [(x: CGFloat, y: CGFloat, wrong: Bool)] = Self.draws.map { d in
            let sent = min(ideal.count - 1, Int(floor(d.pick * Double(ideal.count))))
            let iVal = ideal[sent].i + sigma * d.ni
            let qVal = ideal[sent].q + sigma * d.nq
            var nearest = 0
            var best = Double.infinity
            for (k, pt) in ideal.enumerated() {
                let dist = (pt.i - iVal) * (pt.i - iVal) + (pt.q - qVal) * (pt.q - qVal)
                if dist < best {
                    best = dist
                    nearest = k
                }
            }
            return (
                x: Self.mid + CGFloat(iVal) * Self.unit,
                y: Self.mid - CGFloat(qVal) * Self.unit,
                wrong: nearest != sent
            )
        }

        let errors = received.filter(\.wrong).count
        let ser = Self.symbolErrorRate(scheme, snr: snr)
        let bitsPerSymbol = Int(round(log2(Double(ideal.count))))

        let tone: LabNoteTone
        let note: String
        if errors == 0 && ser < 1e-3 {
            tone = .good
            note = "\(scheme.displayName)：每团点云都离判决边界（虚线）很远，接收机几乎不会认错。信噪比还有富余，可以换点更密的调制来提速。"
        } else if ser < 0.02 {
            tone = .warn
            note = "\(scheme.displayName)：点云的边缘碰到了判决边界，偶尔有点落进邻居的格子，接收机就把它认成别的符号（红叉）。零星的错误还能靠纠错编码救回来。"
        } else {
            tone = .bad
            note = "\(scheme.displayName)：相邻的点云已经重叠，接收机分不清发的是哪个点，成片判错。要么提高信噪比，要么退回点更少的调制方式。"
        }

        return LabCard(
            title: "星座图与噪声",
            hint: "把信噪比往下拖，看点云什么时候糊成一片；再换一种调制方式比一比。",
            onReset: {
                scheme = .qam16
                snrDb = 18
            }
        ) {
            LabStage {
                VStack(spacing: 10) {
                    GeometryReader { _ in
                        Canvas { ctx, canvasSize in
                            let s = min(canvasSize.width / Self.size, canvasSize.height / Self.size)
                            ctx.translateBy(x: (canvasSize.width - Self.size * s) / 2.0, y: (canvasSize.height - Self.size * s) / 2.0)
                            ctx.scaleBy(x: s, y: s)

                            let plotRect = CGRect(x: Self.mid - Self.edge, y: Self.mid - Self.edge, width: Self.edge * 2, height: Self.edge * 2)
                            ctx.stroke(Path(plotRect), with: .color(LabTheme.inputBorder), lineWidth: 1)

                            var axes = Path()
                            axes.move(to: CGPoint(x: Self.mid - Self.edge, y: Self.mid))
                            axes.addLine(to: CGPoint(x: Self.mid + Self.edge, y: Self.mid))
                            axes.move(to: CGPoint(x: Self.mid, y: Self.mid - Self.edge))
                            axes.addLine(to: CGPoint(x: Self.mid, y: Self.mid + Self.edge))
                            ctx.stroke(axes, with: .color(LabTheme.inputBorder), lineWidth: 1)

                            var boundPath = Path()
                            for b in lines.i {
                                let bx = Self.mid + CGFloat(b) * Self.unit
                                boundPath.move(to: CGPoint(x: bx, y: Self.mid - Self.edge))
                                boundPath.addLine(to: CGPoint(x: bx, y: Self.mid + Self.edge))
                            }
                            for b in lines.q {
                                let by = Self.mid - CGFloat(b) * Self.unit
                                boundPath.move(to: CGPoint(x: Self.mid - Self.edge, y: by))
                                boundPath.addLine(to: CGPoint(x: Self.mid + Self.edge, y: by))
                            }
                            ctx.stroke(boundPath, with: .color(LabTheme.mutedForeground), style: StrokeStyle(lineWidth: 1.25, dash: [4, 4]))

                            // Clipped received symbols
                            ctx.drawLayer { clipped in
                                clipped.clip(to: Path(plotRect))
                                var wrongPath = Path()
                                for r in received {
                                    if r.wrong {
                                        wrongPath.move(to: CGPoint(x: r.x - 3, y: r.y - 3))
                                        wrongPath.addLine(to: CGPoint(x: r.x + 3, y: r.y + 3))
                                        wrongPath.move(to: CGPoint(x: r.x + 3, y: r.y - 3))
                                        wrongPath.addLine(to: CGPoint(x: r.x - 3, y: r.y + 3))
                                    } else {
                                        let dot = Path(ellipseIn: CGRect(x: r.x - 2, y: r.y - 2, width: 4, height: 4))
                                        clipped.fill(dot, with: .color(LabTheme.Trace.current.opacity(0.6)))
                                    }
                                }
                                clipped.stroke(wrongPath, with: .color(LabTheme.Trace.power), style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
                            }

                            // Ideal constellation points and bit labels
                            for pt in ideal {
                                let px = Self.mid + CGFloat(pt.i) * Self.unit
                                let py = Self.mid - CGFloat(pt.q) * Self.unit
                                let dot = Path(ellipseIn: CGRect(x: px - 4.5, y: py - 4.5, width: 9, height: 9))
                                ctx.fill(dot, with: .color(LabTheme.foreground))
                                ctx.stroke(dot, with: .color(LabTheme.sunken), lineWidth: 1.5)

                                let ly = py + 14
                                let halo = Text(pt.bits).font(.system(size: 12, weight: .medium).monospacedDigit()).foregroundColor(LabTheme.sunken)
                                for (dx, dy) in [(-1.5, 0.0), (1.5, 0.0), (0.0, -1.5), (0.0, 1.5), (-1.1, -1.1), (1.1, -1.1), (-1.1, 1.1), (1.1, 1.1)] {
                                    ctx.draw(halo, at: CGPoint(x: px + dx, y: ly + dy), anchor: .center)
                                }
                                let txt = Text(pt.bits).font(.system(size: 12, weight: .medium).monospacedDigit()).foregroundColor(LabTheme.foreground)
                                ctx.draw(txt, at: CGPoint(x: px, y: ly), anchor: .center)
                            }

                            RfKit.drawLabel(in: &ctx, x: Self.mid + Self.edge - 6, y: Self.mid - 6, text: "I", anchor: .end, size: 12, color: LabTheme.mutedForeground)
                            RfKit.drawLabel(in: &ctx, x: Self.mid + 6, y: Self.mid - Self.edge + 14, text: "Q", anchor: .start, size: 12, color: LabTheme.mutedForeground)
                        }
                    }
                    .aspectRatio(1, contentMode: .fit)
                    .frame(maxWidth: Self.size)
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(scheme.displayName) 星座图：\(ideal.count) 个理想点，以及信噪比 \(SIFormat.sig(snrDb)) dB 时接收到的 \(Self.count) 个带噪声的点")

                    RfFlowLayout(spacing: 14) {
                        HStack(spacing: 6) {
                            Circle().fill(LabTheme.foreground).frame(width: 8, height: 8)
                            Text("理想位置和它代表的比特").font(.caption).foregroundStyle(LabTheme.mutedForeground)
                        }
                        HStack(spacing: 6) {
                            Circle().fill(LabTheme.Trace.current).frame(width: 6, height: 6)
                            Text("收到的点").font(.caption).foregroundStyle(LabTheme.mutedForeground)
                        }
                        HStack(spacing: 6) {
                            Path { p in
                                p.move(to: CGPoint(x: 1, y: 1))
                                p.addLine(to: CGPoint(x: 7, y: 7))
                                p.move(to: CGPoint(x: 7, y: 1))
                                p.addLine(to: CGPoint(x: 1, y: 7))
                            }
                            .stroke(LabTheme.Trace.power, style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
                            .frame(width: 8, height: 8)
                            Text("判错的点").font(.caption).foregroundStyle(LabTheme.mutedForeground)
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
            }

            LabControls {
                LabSegmented("调制方式", selection: $scheme, options: Self.schemeOptions)
                LabSlider(label: "信噪比", value: $snrDb, min: 0, max: 30, step: 0.5, unit: "dB")
            }

            LabReadouts {
                LabReadout(
                    label: "每个符号携带",
                    value: "\(bitsPerSymbol) 比特",
                    sub: "\(ideal.count) 个点"
                )
                LabReadout(
                    label: "这 \(Self.count) 个符号里判错",
                    value: "\(errors) 个",
                    color: LabTheme.Trace.power
                )
                LabReadout(
                    label: "理论误符号率",
                    value: ser >= 1e-4 ? SIFormat.percent(ser, decimals: ser < 0.01 ? 2 : 1) : "低于 0.01%"
                )
            }

            LabNote(tone: tone, text: note)
        }
    }
}
