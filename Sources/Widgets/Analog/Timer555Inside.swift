import SwiftUI

/// Simplified inside of a 555, for a static figure:
/// a 5k–5k–5k divider makes 2/3 and 1/3 VCC, two comparators watch pins 6 and 2,
/// an RS latch remembers the state, a transistor discharges pin 7.
/// Mirrors `ohmwork/src/widgets/analog/Timer555Inside.tsx`.
struct Timer555Inside: View {
    // RS latch body (250, 126), 50 × 110: R (211, 86), S (211, 166), Q (289, 86), Q̄ (250, 195)
    private static let latch = ChipSpec(
        x: 250,
        y: 126,
        w: 50,
        h: 110,
        left: ["R", "S"],
        right: ["Q", ""],
        bottom: ["Q"],
        pitch: 80
    )
    private static let pin = latch.pins()

    private static var qBarPath: Path {
        var p = Path()
        p.move(to: CGPoint(x: 245.5, y: 166.5))
        p.addLine(to: CGPoint(x: 254.5, y: 166.5))
        return p
    }

    var body: some View {
        let rPin = Self.pin["R"] ?? CGPoint(x: 211, y: 86)
        let sPin = Self.pin["S"] ?? CGPoint(x: 211, y: 166)
        let qBarPin = Self.pin["Q"] ?? CGPoint(x: 250, y: 195)

        SchematicCanvas(width: 340, height: 290) {
            SchematicElement.rail(x: 50, y: 30, label: "8 电源")
            SchematicElement.resistor(x: 50, y: 60, rot: .r90, value: "5 kΩ", labelSide: .left)
            SchematicElement.wire(points: [CGPoint(x: 50, y: 90), CGPoint(x: 50, y: 110)])
            SchematicElement.resistor(x: 50, y: 140, rot: .r90, value: "5 kΩ", labelSide: .left)
            SchematicElement.wire(points: [CGPoint(x: 50, y: 170), CGPoint(x: 50, y: 190)])
            SchematicElement.resistor(x: 50, y: 220, rot: .r90, value: "5 kΩ", labelSide: .left)
            SchematicElement.ground(x: 50, y: 250)
            SchematicElement.label(x: 68, y: 266, text: "1 地", anchor: .start, muted: true)

            SchematicElement.junction(x: 50, y: 100)
            SchematicElement.wire(points: [CGPoint(x: 50, y: 100), CGPoint(x: 110, y: 100)])
            SchematicElement.label(x: 82, y: 115, text: "2/3", muted: true)
            SchematicElement.junction(x: 50, y: 180)
            SchematicElement.wire(points: [CGPoint(x: 50, y: 180), CGPoint(x: 110, y: 180)])
            SchematicElement.label(x: 82, y: 195, text: "1/3", muted: true)

            SchematicElement.wire(points: [CGPoint(x: 86, y: 72), CGPoint(x: 110, y: 72)])
            SchematicElement.port(x: 86, y: 72, label: "6 阈值", side: .top)
            SchematicElement.opAmp(x: 150, y: 86, plusOnTop: true, label: "比较器 A")
            SchematicElement.wire(points: [CGPoint(x: 194, y: 86), rPin])

            SchematicElement.wire(points: [CGPoint(x: 86, y: 152), CGPoint(x: 110, y: 152)])
            SchematicElement.port(x: 86, y: 152, label: "2 触发", side: .top)
            SchematicElement.opAmp(x: 150, y: 166, label: "比较器 B")
            SchematicElement.wire(points: [CGPoint(x: 194, y: 166), sPin])

            SchematicElement.chip(spec: Self.latch, label: "RS", sub: "触发器")
            // the bar that turns the bottom pin's "Q" into Q̄
            SchematicElement.customPath(path: Self.qBarPath, stroke: LabTheme.foreground, lineWidth: 1.25)
            SchematicElement.wire(points: [CGPoint(x: 289, y: 86), CGPoint(x: 316, y: 86)])
            SchematicElement.port(x: 316, y: 86, label: "3 输出", side: .top)

            SchematicElement.wire(points: [qBarPin, CGPoint(x: 250, y: 232), CGPoint(x: 256, y: 232)])
            SchematicElement.bjt(x: 286, y: 232)
            SchematicElement.wire(points: [CGPoint(x: 300, y: 202), CGPoint(x: 300, y: 190), CGPoint(x: 316, y: 190)])
            SchematicElement.port(x: 316, y: 190, label: "7 放电", side: .top)
            SchematicElement.ground(x: 300, y: 262)
        }
        .padding(12)
        .background(LabTheme.sunken)
        .clipShape(RoundedRectangle(cornerRadius: LabTheme.cornerRadius))
        .overlay(
            RoundedRectangle(cornerRadius: LabTheme.cornerRadius)
                .stroke(LabTheme.border, lineWidth: 1)
        )
        .accessibilityLabel("555 内部的简化框图：分压电阻、两个比较器、RS 触发器和放电管")
    }
}
