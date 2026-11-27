import SwiftUI

/// Return current in a ground plane: spread out at low frequency, under the trace at high frequency, forced around a slot.
/// Mirrors `ohmwork/src/widgets/design/ReturnPathLab.tsx`.
struct ReturnPathLab: View {
    /*
     * Where does the return current flow in a ground plane? A qualitative sketch,
     * not a field solver. The share that hugs the trace follows the usual
     * "inductive part of an impedance" curve,
     *
     *   s = x / √(1 + x²),   x = f / f_c,   f_c ≈ 30 kHz
     */
    private static let fc: Double = 30e3
    private static let planeColor = LabTheme.catAmber.opacity(0.14)

    private struct ArcPath {
        let k: Int
        let points: [CGPoint]
    }

    private static let arcs: [ArcPath] = (-3...3).map { k in
        let pts = (0...20).map { n -> CGPoint in
            let t = Double(n) / 20.0
            return CGPoint(
                x: 260.0 - 200.0 * t,
                y: 170.0 + 40.0 * Double(k) * t * (1.0 - t)
            )
        }
        return ArcPath(k: k, points: pts)
    }

    private static let underTracePath: Path = {
        var p = Path()
        p.move(to: CGPoint(x: 260, y: 158))
        p.addLine(to: CGPoint(x: 260, y: 60))
        p.addLine(to: CGPoint(x: 60, y: 60))
        p.addLine(to: CGPoint(x: 60, y: 158))
        return p
    }()

    private static let aroundSlotPath: Path = {
        var p = Path()
        p.move(to: CGPoint(x: 260, y: 158))
        p.addLine(to: CGPoint(x: 260, y: 60))
        p.addLine(to: CGPoint(x: 208, y: 60))
        p.addLine(to: CGPoint(x: 172, y: 112))
        p.addLine(to: CGPoint(x: 160, y: 124))
        p.addLine(to: CGPoint(x: 148, y: 112))
        p.addLine(to: CGPoint(x: 112, y: 60))
        p.addLine(to: CGPoint(x: 60, y: 60))
        p.addLine(to: CGPoint(x: 60, y: 158))
        return p
    }()

    private static let extraLoopPath: Path = {
        var p = Path()
        p.move(to: CGPoint(x: 208, y: 60))
        p.addLine(to: CGPoint(x: 172, y: 112))
        p.addLine(to: CGPoint(x: 160, y: 124))
        p.addLine(to: CGPoint(x: 148, y: 112))
        p.addLine(to: CGPoint(x: 112, y: 60))
        p.closeSubpath()
        return p
    }()

    @State private var f: Double = 1000
    @State private var slot: Bool = false

    private static func buildElements(s: Double, direct: Double, slot: Bool) -> [SchematicElement] {
        var els: [SchematicElement] = [
            .box(x: 10, y: 10, w: 300, h: 200, cornerRadius: 6, fill: planeColor, stroke: LabTheme.border, lineWidth: 1.5),
        ]

        // low-frequency return: fans out around the straight line from B back to A
        if direct > 0.02 {
            for a in arcs {
                let weight = 1.0 - 0.18 * Double(abs(a.k))
                let alpha = 0.2 + 0.8 * direct * weight
                els.append(
                    .wire(
                        points: a.points,
                        current: direct * weight,
                        scale: 1,
                        color: LabTheme.Trace.current.opacity(alpha),
                        width: 1.5,
                        dotColor: LabTheme.Trace.current.opacity(alpha)
                    )
                )
            }
        }

        // high-frequency return: a band in the plane right under the trace
        if s > 0.02 && slot {
            els.append(.customPath(path: extraLoopPath, fill: LabTheme.destructive.opacity(0.18 * s)))
        }
        if s > 0.02 {
            els.append(
                .customPath(
                    path: slot ? aroundSlotPath : underTracePath,
                    stroke: LabTheme.Trace.current.opacity(0.12 + 0.48 * s),
                    lineWidth: 12
                )
            )
        }
        if slot {
            els.append(.box(x: 156, y: 10, w: 8, h: 96, cornerRadius: 0, fill: LabTheme.sunken, stroke: LabTheme.mutedForeground, lineWidth: 1))
        }

        // the signal trace on the top layer, current flowing A -> B
        els.append(
            .wire(
                points: [CGPoint(x: 60, y: 158), CGPoint(x: 60, y: 60), CGPoint(x: 260, y: 60), CGPoint(x: 260, y: 158)],
                current: 1,
                scale: 1,
                width: 2.5
            )
        )
        els.append(.box(x: 48, y: 158, w: 24, h: 24, cornerRadius: 3, fill: LabTheme.background, stroke: LabTheme.foreground, lineWidth: 1.5))
        els.append(.box(x: 248, y: 158, w: 24, h: 24, cornerRadius: 3, fill: LabTheme.background, stroke: LabTheme.foreground, lineWidth: 1.5))
        els.append(.label(x: 60, y: 174.5, text: "A", bold: true))
        els.append(.label(x: 260, y: 174.5, text: "B", bold: true))
        els.append(.label(x: 42, y: 174.5, text: "驱动", anchor: .end, muted: true))
        els.append(.label(x: 278, y: 174.5, text: "接收", anchor: .start, muted: true))
        els.append(.label(x: 105, y: 50, text: "信号线（顶层）"))
        els.append(.label(x: 302, y: 30, text: "地平面（整层铜）", anchor: .end, muted: true))
        if slot {
            els.append(.label(x: 170, y: 46, text: "开槽", anchor: .start, muted: true))
        }
        if slot && s > 0.5 {
            els.append(.label(x: 132, y: 122, text: "回路变大", anchor: .end, color: LabTheme.destructive))
        }

        return els
    }

    var body: some View {
        let x = f / Self.fc
        let s = x / sqrt(1.0 + x * x)
        let direct = 1.0 - s

        let whereText = s < 0.2 ? "散开，走直线" : (s < 0.8 ? "两条路都有" : (slot ? "被槽逼着绕路" : "紧贴信号线下方"))
        let (tone, note) = buildNote(s: s)

        return LabCard(
            title: "回流电流走哪条路",
            hint: "拖动频率，看地平面里的回流电流从「散开走直线」变成「贴着信号线走」；再在地平面上开一条槽。定性示意，不是场仿真。",
            onReset: {
                f = 1000
                slot = false
            }
        ) {
            LabStage {
                VStack(spacing: 8) {
                    SchematicCanvas(width: 320, height: 220, elements: Self.buildElements(s: s, direct: direct, slot: slot))
                        .accessibilityLabel("俯视图：信号线在顶层从 A 绕一个弯到 B，回流电流在下面的地平面里从 B 流回 A")

                    HStack(spacing: 16) {
                        HStack(spacing: 6) {
                            Rectangle()
                                .fill(LabTheme.foreground)
                                .frame(width: 16, height: 2)
                            Text("信号线里的电流（去）")
                                .font(.caption)
                                .foregroundStyle(LabTheme.mutedForeground)
                        }
                        HStack(spacing: 6) {
                            Capsule()
                                .fill(LabTheme.Trace.current.opacity(0.6))
                                .frame(width: 16, height: 6)
                            Text("地平面里的回流电流（回）")
                                .font(.caption)
                                .foregroundStyle(LabTheme.mutedForeground)
                        }
                    }
                }
            }

            LabControls {
                LabSlider(label: "信号频率", value: $f, min: 100, max: 1e8, unit: "Hz", log: true)
                VStack(alignment: .leading, spacing: 2) {
                    LabToggle(label: "地平面上开一条槽", isOn: $slot)
                    Text("槽正好横在信号线下面")
                        .font(.caption)
                        .foregroundStyle(LabTheme.mutedForeground)
                }
            }

            LabReadouts {
                LabReadout(label: "信号频率", value: SIFormat.formatSI(f, unit: "Hz"))
                LabReadout(
                    label: "贴着信号线回流的比例（示意）",
                    value: SIFormat.percent(s),
                    color: LabTheme.Trace.current
                )
                LabReadout(label: "回流电流怎么走", value: whereText)
            }

            LabNote(tone: tone, text: note)
        }
    }

    private func buildNote(s: Double) -> (LabNoteTone, String) {
        if s < 0.2 {
            return (
                .neutral,
                "\(SIFormat.formatSI(f, unit: "Hz")) 算低频。对它来说地平面就是一大片电阻，回流电流散开，沿 A、B 之间最短的直线回去。\(slot ? "这条槽没挡在直线上，几乎没有影响。" : "")"
            )
        }
        if s < 0.8 {
            return (
                slot ? .warn : .neutral,
                "过渡区：一部分电流还在走直线，另一部分已经往信号线下面挤。频率越高，电感说了算的成分越多。\(slot ? "往信号线下面挤的那部分，被槽挡住了去路。" : "")"
            )
        }
        if !slot {
            return (
                .good,
                "\(SIFormat.formatSI(f, unit: "Hz")) 算高频。电流挑电感最小的路走，也就是回路面积最小的路：回流电流紧贴在信号线正下方，像影子一样跟着它。"
            )
        }
        return (
            .bad,
            "高频回流过不了槽，只能绕到槽的尽头再折回来。多出来的这一圈就是一副环形天线：往外辐射，也把外面的干扰收进来；旁边一起绕路的信号还会互相串扰。高速线不要跨过地平面上的槽和分割。"
        )
    }
}
