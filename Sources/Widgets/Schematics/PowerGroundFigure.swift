import SwiftUI

/// Static figure (340 × 124): a supply symbol and four kinds of ground, one per column.
/// Mirrors `ohmwork/src/widgets/schematics/PowerGroundFigure.tsx`.
struct PowerGroundFigure: View {
    private static let cols: [CGFloat] = [34, 102, 170, 238, 306]

    private static func buildElements() -> [SchematicElement] {
        let p = cols[0]
        let g = cols[1]
        let a = cols[2]
        let pg = cols[3]
        let c = cols[4]

        var elements: [SchematicElement] = [
            .rail(x: p, y: 50),
            .wire(points: [CGPoint(x: p, y: 50), CGPoint(x: p, y: 78)]),
            .label(x: p, y: 98, text: "3V3"),
            .label(x: p, y: 114, text: "3.3 V 电源", size: 12, muted: true),
        ]

        let grounds: [(x: CGFloat, name: String, sub: String)] = [
            (g, "GND", "通用地"),
            (a, "AGND", "模拟地"),
            (pg, "PGND", "功率地"),
        ]
        for item in grounds {
            elements.append(.wire(points: [CGPoint(x: item.x, y: 36), CGPoint(x: item.x, y: 60)]))
            elements.append(.ground(x: item.x, y: 60))
            elements.append(.label(x: item.x, y: 98, text: item.name))
            elements.append(.label(x: item.x, y: 114, text: item.sub, size: 12, muted: true))
        }

        elements.append(.wire(points: [CGPoint(x: c, y: 36), CGPoint(x: c, y: 68)]))
        var chassis = Path()
        chassis.move(to: CGPoint(x: c - 10, y: 68))
        chassis.addLine(to: CGPoint(x: c + 10, y: 68))
        chassis.move(to: CGPoint(x: c - 10, y: 68))
        chassis.addLine(to: CGPoint(x: c - 15, y: 76))
        chassis.move(to: CGPoint(x: c, y: 68))
        chassis.addLine(to: CGPoint(x: c - 5, y: 76))
        chassis.move(to: CGPoint(x: c + 10, y: 68))
        chassis.addLine(to: CGPoint(x: c + 5, y: 76))
        elements.append(.customPath(path: chassis, stroke: LabTheme.foreground, lineWidth: 1.75))
        elements.append(.label(x: c, y: 98, text: "机壳地"))
        elements.append(.label(x: c, y: 114, text: "接金属外壳", size: 12, muted: true))

        return elements
    }

    var body: some View {
        SchematicCanvas(width: 340, height: 124, elements: Self.buildElements())
            .padding(12)
            .background(LabTheme.sunken)
            .clipShape(RoundedRectangle(cornerRadius: LabTheme.cornerRadius))
            .overlay(
                RoundedRectangle(cornerRadius: LabTheme.cornerRadius)
                    .stroke(LabTheme.border, lineWidth: 1)
            )
            .accessibilityLabel("电源符号 3V3，以及 GND、AGND、PGND 和机壳地四种地符号")
    }
}
