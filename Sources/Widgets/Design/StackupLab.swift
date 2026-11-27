import SwiftUI

/// What a PCB is made of, seen from the side: two layers or four.
/// Mirrors `ohmwork/src/widgets/design/StackupLab.tsx`.
struct StackupLab: View {
    private enum Layers: String, Hashable {
        case two = "2"
        case four = "4"
    }

    private struct Callout {
        /// Vertical centre of the band this label points at.
        let at: CGFloat
        /// Baseline of the label text.
        let y: CGFloat
        let text: String
    }

    private static let xl: CGFloat = 16
    private static let xr: CGFloat = 180
    private static let copper = LabTheme.catAmber
    private static let mask = LabTheme.catGreen
    private static let fr4 = LabTheme.catGray

    private static let labels: [Layers: [Callout]] = [
        .two: [
            Callout(at: 33.5, y: 36, text: "阻焊（绿油）"),
            Callout(at: 41.5, y: 53.5, text: "顶层铜：走线和焊盘"),
            Callout(at: 97, y: 101, text: "FR-4 基材"),
            Callout(at: 152.5, y: 149, text: "底层铜"),
            Callout(at: 160.5, y: 176, text: "阻焊"),
        ],
        .four: [
            Callout(at: 33.5, y: 36, text: "阻焊（绿油）"),
            Callout(at: 41.5, y: 53.5, text: "L1 顶层：信号"),
            Callout(at: 54, y: 71, text: "半固化片"),
            Callout(at: 66.5, y: 88.5, text: "L2：地平面"),
            Callout(at: 97, y: 106, text: "FR-4 芯板"),
            Callout(at: 127.5, y: 123.5, text: "L3：电源平面"),
            Callout(at: 140, y: 141, text: "半固化片"),
            Callout(at: 152.5, y: 158.5, text: "L4 底层：信号"),
            Callout(at: 160.5, y: 176, text: "阻焊"),
        ],
    ]

    @State private var layers: Layers = .two

    private static func copperRect(_ x0: CGFloat, _ x1: CGFloat, _ y: CGFloat) -> SchematicElement {
        .box(x: x0, y: y, w: x1 - x0, h: 9, cornerRadius: 0, fill: copper, stroke: nil)
    }

    private static func buildElements(layers: Layers) -> [SchematicElement] {
        let four = layers == .four
        var els: [SchematicElement] = [
            // dielectric
            .box(x: xl, y: 46, w: xr - xl, h: 102, cornerRadius: 0, fill: fr4.opacity(0.2), stroke: nil),
            // solder mask, top and bottom; it also fills the gaps between outer traces
            .box(x: xl, y: 30, w: xr - xl, h: 16, cornerRadius: 0, fill: mask.opacity(0.6), stroke: nil),
            .box(x: xl, y: 148, w: xr - xl, h: 16, cornerRadius: 0, fill: mask.opacity(0.6), stroke: nil),
            // outer copper
            copperRect(20, 42, 37),
            copperRect(48, 80, 37),
            copperRect(96, 120, 37),
            copperRect(136, 166, 37),
            copperRect(48, 80, 148),
            copperRect(92, 160, 148),
        ]

        // inner planes with a clearance hole around the via
        if four {
            els.append(copperRect(xl, 50, 62))
            els.append(copperRect(78, xr, 62))
            els.append(copperRect(xl, 50, 123))
            els.append(copperRect(78, xr, 123))
        }

        // mask opening over the pad
        els.append(.box(x: 134, y: 30, w: 34, h: 7, cornerRadius: 0, fill: LabTheme.sunken, stroke: nil))
        // via: plated barrel and the drilled hole
        els.append(.box(x: 56, y: 37, w: 3, h: 120, cornerRadius: 0, fill: copper, stroke: nil))
        els.append(.box(x: 69, y: 37, w: 3, h: 120, cornerRadius: 0, fill: copper, stroke: nil))
        els.append(.box(x: 59, y: 30, w: 10, h: 134, cornerRadius: 0, fill: LabTheme.sunken, stroke: nil))
        // silkscreen ink on top of the mask
        els.append(.box(x: 22, y: 25.5, w: 22, h: 4.5, cornerRadius: 0, fill: LabTheme.background, stroke: LabTheme.mutedForeground, lineWidth: 0.75))

        // call-outs above
        var topLeaders = Path()
        topLeaders.move(to: CGPoint(x: 33, y: 18)); topLeaders.addLine(to: CGPoint(x: 33, y: 24))
        topLeaders.move(to: CGPoint(x: 64, y: 18)); topLeaders.addLine(to: CGPoint(x: 64, y: 28))
        topLeaders.move(to: CGPoint(x: 151, y: 18)); topLeaders.addLine(to: CGPoint(x: 151, y: 35))
        els.append(.customPath(path: topLeaders, stroke: LabTheme.faintForeground, lineWidth: 1))
        els.append(.label(x: 33, y: 14, text: "丝印"))
        els.append(.label(x: 64, y: 14, text: "过孔"))
        els.append(.label(x: 151, y: 14, text: "焊盘"))

        // layer names with leaders
        for c in labels[layers] ?? [] {
            var leader = Path()
            leader.move(to: CGPoint(x: xr + 2, y: c.at))
            leader.addLine(to: CGPoint(x: xr + 10, y: c.y - 4.5))
            els.append(.customPath(path: leader, stroke: LabTheme.faintForeground, lineWidth: 1))
            els.append(.label(x: xr + 14, y: c.y, text: c.text, anchor: .start))
        }

        return els
    }

    var body: some View {
        let four = layers == .four

        return LabCard(
            title: "PCB 的截面",
            hint: "切换双层板和四层板，看一块板子从上到下是怎么叠起来的。示意图不按比例。",
            onReset: { layers = .two }
        ) {
            LabStage {
                SchematicCanvas(width: 320, height: 190, elements: Self.buildElements(layers: layers))
                    .accessibilityLabel(four ? "四层板的截面：信号、地平面、电源平面、信号，一个过孔贯穿四层" : "双层板的截面：上下两层铜夹着 FR-4 基材，一个过孔连接两层")
            }

            LabControls {
                LabSegmented(
                    "层数",
                    selection: $layers,
                    options: [
                        (.two, "双层板"),
                        (.four, "四层板"),
                    ]
                )
            }

            LabReadouts {
                LabReadout(
                    label: "铜层",
                    value: four ? "4 层" : "2 层",
                    sub: four ? "信号 – 地 – 电源 – 信号" : "顶层和底层都走线"
                )
                LabReadout(label: "常见的总板厚", value: "1.6 mm")
                LabReadout(
                    label: "常用铜厚",
                    value: "1 oz ≈ 35 μm",
                    sub: four ? "内层有时用 0.5 oz" : nil
                )
            }

            LabNote(
                text: four
                    ? "四层板把中间两层整层铺成地和电源。每根信号线的正下方都有一片完整的地，电源也不用再到处拉线。下一课会讲这片地为什么这么重要。"
                    : "双层板最便宜，够用于大多数低速电路。走线和地都挤在这两层里，所以习惯上把底层尽量留给一整片地。"
            )
        }
    }
}
