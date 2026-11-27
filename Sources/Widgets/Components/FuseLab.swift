import Combine
import SwiftUI

/// A fuse between the supply and a load that can be made to draw too much.
/// Model: element and wire are each one thermal mass heated by I²R, so their
/// temperature rise follows dθ/dt = ((I / Ilimit)² − θ) / τ.
/// Mirrors `ohmwork/src/widgets/components/FuseLab.tsx`.
struct FuseLab: View {
    private static let vs: Double = 12
    private static let rated: Double = 2
    private static let minFusing: Double = 1.25 * 2
    private static let tauFuse: Double = 3
    private static let wireLimit: Double = 5
    private static let tauWire: Double = 6

    @State private var load: Double = 1.5
    @State private var fitted: Bool = true
    @State private var heat: Double = 0
    @State private var wire: Double = 0
    @State private var blown: Bool = false
    @State private var lastTick: Date? = nil

    private let ticker = Timer.publish(every: 1.0 / 60.0, on: .main, in: .common).autoconnect()

    var body: some View {
        let open = fitted && blown
        let i = open ? 0.0 : load
        let heatTarget = fitted ? pow(i / Self.minFusing, 2) : 0.0
        let wireTarget = pow(i / Self.wireLimit, 2)
        let moving = abs(heat - heatTarget) > 1e-3 || abs(wire - wireTarget) > 1e-3

        let willBlow = load > Self.minFusing
        let blowTime = willBlow ? -Self.tauFuse * log(1.0 - pow(Self.minFusing / load, 2)) : Double.infinity
        let blowText = blowTime < 1.0
            ? "约 \(SIFormat.fixed(blowTime, decimals: 2)) s"
            : "约 \(SIFormat.fixed(blowTime, decimals: 1)) s"
        let wireHot = wire >= 1.0
        let glow = CircuitMath.clamp(heat, min: 0, max: 1)

        let note: (tone: LabNoteTone, text: String) = {
            if !fitted {
                if load > Self.wireLimit {
                    return (
                        .bad,
                        "没装保险丝，\(SIFormat.formatSI(load, unit: "A")) 超过了这根导线能长期承受的 \(Int(Self.wireLimit)) A：导线越来越烫，绝缘皮软化、冒烟，再下去就是起火。保险丝防的就是这个。"
                    )
                } else {
                    return (
                        .warn,
                        "没装保险丝。眼下的电流导线还扛得住，可一旦负载短路，就没有任何东西能把电流切断。"
                    )
                }
            } else if blown {
                if load > Self.rated {
                    return (
                        .warn,
                        "保险丝熔断，电流归零：它牺牲自己，保住了导线和电源。负载还想要 \(SIFormat.formatSI(load, unit: "A"))，故障没排除就换新的，新保险丝照样会断。"
                    )
                } else {
                    return (
                        .warn,
                        "保险丝已经熔断，电流是 0。负载电流回到额定值以内了，现在可以更换保险丝。"
                    )
                }
            } else if load <= Self.rated {
                return (
                    .good,
                    "负载电流 \(SIFormat.formatSI(load, unit: "A")) 没超过额定值 \(Int(Self.rated)) A，保险丝一直通着也不会断。"
                )
            } else if !willBlow {
                return (
                    .warn,
                    "电流超过了额定值，但还没到熔断点：保险丝发烫，却可能一直不断。它不是精确的限流器，在额定值附近反应很慢。"
                )
            } else {
                return (
                    .warn,
                    "电流是额定值的 \(SIFormat.fixed(load / Self.rated, decimals: 1)) 倍，熔丝正在升温，从冷态算起\(blowText) 后熔断。电流越大，断得越快。"
                )
            }
        }()

        LabCard(
            title: "保险丝实验台",
            hint: "把负载电流往上拖，超过保险丝的额定值。熔断以后，再试试不装保险丝会怎样。",
            onReset: {
                load = 1.5
                fitted = true
                heat = 0
                wire = 0
                blown = false
                lastTick = nil
            }
        ) {
            LabStage {
                SchematicCanvas(width: 300, height: 186) {
                    // Wire warming glow
                    let wireOpacity = CircuitMath.clamp((wire - 0.25) / 0.75, min: 0, max: 1) * 0.55
                    if wireOpacity > 0.005 {
                        SchematicElement.customPath(
                            path: {
                                var p = Path()
                                p.move(to: CGPoint(x: 40, y: 70))
                                p.addLine(to: CGPoint(x: 40, y: 40))
                                p.addLine(to: CGPoint(x: 100, y: 40))
                                p.move(to: CGPoint(x: 160, y: 40))
                                p.addLine(to: CGPoint(x: 250, y: 40))
                                p.addLine(to: CGPoint(x: 250, y: 70))
                                p.move(to: CGPoint(x: 250, y: 130))
                                p.addLine(to: CGPoint(x: 250, y: 160))
                                p.addLine(to: CGPoint(x: 40, y: 160))
                                p.addLine(to: CGPoint(x: 40, y: 130))
                                return p
                            }(),
                            stroke: LabTheme.Trace.power.opacity(wireOpacity),
                            lineWidth: 7
                        )
                    }

                    SchematicElement.wire(points: [CGPoint(x: 40, y: 70), CGPoint(x: 40, y: 40), CGPoint(x: 100, y: 40)], current: i, scale: 5)
                    SchematicElement.wire(points: [CGPoint(x: 160, y: 40), CGPoint(x: 250, y: 40), CGPoint(x: 250, y: 70)], current: i, scale: 5)
                    SchematicElement.wire(points: [CGPoint(x: 250, y: 130), CGPoint(x: 250, y: 160), CGPoint(x: 40, y: 160), CGPoint(x: 40, y: 130)], current: i, scale: 5)

                    SchematicElement.battery(x: 40, y: 100, rot: .r90, label: "\(Int(Self.vs)) V")
                    SchematicElement.resistor(
                        x: 250, y: 100, rot: .r90,
                        label: "负载",
                        value: SIFormat.formatSI(Self.vs / load, unit: "Ω"),
                        labelSide: .left
                    )

                    if !fitted {
                        SchematicElement.wire(points: [CGPoint(x: 100, y: 40), CGPoint(x: 160, y: 40)])
                    } else if open {
                        SchematicElement.customPath(
                            path: {
                                var p = Path()
                                p.move(to: CGPoint(x: 100, y: 40))
                                p.addLine(to: CGPoint(x: 123, y: 40))
                                p.addLine(to: CGPoint(x: 125.5, y: 44))
                                p.move(to: CGPoint(x: 160, y: 40))
                                p.addLine(to: CGPoint(x: 137, y: 40))
                                p.addLine(to: CGPoint(x: 134.5, y: 44))
                                return p
                            }(),
                            stroke: LabTheme.foreground,
                            lineWidth: 1.75
                        )
                        SchematicElement.box(
                            x: 114, y: 33, w: 32, h: 14,
                            cornerRadius: 3,
                            fill: nil,
                            stroke: LabTheme.foreground,
                            lineWidth: 1.75
                        )
                        SchematicElement.label(x: 130, y: 66, text: "已熔断", color: LabTheme.Trace.power)
                    } else {
                        SchematicElement.wire(points: [CGPoint(x: 100, y: 40), CGPoint(x: 160, y: 40)])
                        SchematicElement.customPath(
                            path: {
                                var p = Path()
                                p.move(to: CGPoint(x: 116, y: 40))
                                p.addLine(to: CGPoint(x: 144, y: 40))
                                return p
                            }(),
                            stroke: LabTheme.Trace.power.opacity(glow),
                            lineWidth: 3.5
                        )
                        SchematicElement.box(
                            x: 114, y: 33, w: 32, h: 14,
                            cornerRadius: 3,
                            fill: nil,
                            stroke: LabTheme.foreground,
                            lineWidth: 1.75
                        )
                    }

                    SchematicElement.label(x: 130, y: 20, text: fitted ? "保险丝 \(Int(Self.rated)) A" : "没装保险丝")
                    SchematicElement.label(x: 145, y: 150, text: "I = \(SIFormat.formatSI(i, unit: "A"))", color: LabTheme.Trace.current)
                    SchematicElement.label(x: 145, y: 179, text: "导线最多长期承受 \(Int(Self.wireLimit)) A", muted: true)
                }
                .accessibilityLabel("12 V 电源经过\(fitted ? "一只 \(Int(Self.rated)) A 保险丝" : "一段导线")给负载供电")
            }

            LabControls {
                LabSlider(
                    label: "负载电流",
                    value: $load,
                    min: 0.5,
                    max: 10,
                    step: 0.1,
                    unit: "A",
                    color: LabTheme.Trace.current
                )

                VStack(alignment: .leading, spacing: 2) {
                    LabToggle(
                        label: "装上保险丝",
                        isOn: Binding(
                            get: { fitted },
                            set: { on in
                                fitted = on
                                if on {
                                    heat = 0
                                    blown = false
                                }
                            }
                        )
                    )
                    Text("关掉 = 用导线直接短接")
                        .font(.caption)
                        .foregroundStyle(LabTheme.mutedForeground)
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("熔断以后")
                        .font(.caption)
                        .foregroundStyle(LabTheme.mutedForeground)
                    Button {
                        heat = 0
                        blown = false
                    } label: {
                        Text("更换保险丝")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(open ? LabTheme.foreground : LabTheme.faintForeground)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(open ? LabTheme.background : LabTheme.sunken)
                            .clipShape(RoundedRectangle(cornerRadius: LabTheme.innerRadius))
                            .overlay(
                                RoundedRectangle(cornerRadius: LabTheme.innerRadius)
                                    .stroke(open ? LabTheme.inputBorder : LabTheme.border, lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)
                    .disabled(!open)
                }
            }

            LabReadouts {
                LabReadout(
                    label: "实际电流",
                    value: SIFormat.formatSI(i, unit: "A"),
                    color: LabTheme.Trace.current
                )
                LabReadout(
                    label: "保险丝",
                    value: !fitted ? "没装" : (blown ? "已熔断" : "完好"),
                    sub: (fitted && !blown) ? "熔丝温升 \(SIFormat.percent(glow))，到 100% 熔断" : nil
                )
                LabReadout(
                    label: "这个电流下多久熔断",
                    value: !fitted ? "—" : (willBlow ? blowText : "不会熔断")
                )
                LabReadout(
                    label: "导线温升",
                    value: SIFormat.percent(wire),
                    color: LabTheme.Trace.power,
                    sub: wireHot ? "超过上限，过热" : "100% 是上限"
                )
            }

            LabNote(tone: note.tone, text: note.text)
        }
        .onReceive(ticker) { now in
            guard moving else {
                lastTick = nil
                return
            }
            guard let prevDate = lastTick else {
                lastTick = now
                return
            }
            let dt = min(0.05, max(0, now.timeIntervalSince(prevDate)))
            lastTick = now
            heat = heat + (heatTarget - heat) * (1.0 - exp(-dt / Self.tauFuse))
            wire = wire + (wireTarget - wire) * (1.0 - exp(-dt / Self.tauWire))
            if fitted && heat >= 1.0 {
                blown = true
            }
        }
    }
}
