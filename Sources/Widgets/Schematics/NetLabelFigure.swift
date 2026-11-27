import SwiftUI

/// Static figure (340 × 150): the same connection drawn twice (direct wire vs named net flags).
/// Mirrors `ohmwork/src/widgets/schematics/NetLabelFigure.tsx`.
struct NetLabelFigure: View {
    private static let rows: [CGFloat] = [45, 125]

    private static func leftSpec(y: CGFloat) -> ChipSpec {
        ChipSpec(x: 50, y: y, w: 60, h: 30, right: ["PB7"])
    }

    private static func rightSpec(y: CGFloat) -> ChipSpec {
        ChipSpec(x: 290, y: y, w: 60, h: 30, left: ["SDA"])
    }

    private static func buildElements() -> [SchematicElement] {
        var elements: [SchematicElement] = []
        for y in rows {
            elements.append(.chip(spec: leftSpec(y: y)))
            elements.append(.chip(spec: rightSpec(y: y)))
            elements.append(.label(x: 50, y: y - 23, text: "U1", bold: true))
            elements.append(.label(x: 290, y: y - 23, text: "U2", bold: true))
        }

        let a = rows[0]
        let b = rows[1]
        let a1 = leftSpec(y: a).pins()
        let a2 = rightSpec(y: a).pins()
        let b1 = leftSpec(y: b).pins()
        let b2 = rightSpec(y: b).pins()

        if let pb7 = a1["PB7"], let sda = a2["SDA"] {
            elements.append(.wire(points: [pb7, sda]))
        }
        elements.append(.label(x: 170, y: 37, text: "直接画线", size: 12, muted: true))

        if let pb7 = b1["PB7"] {
            elements.append(.wire(points: [pb7, CGPoint(x: 104, y: b)]))
        }
        elements.append(contentsOf: SchematicsKit.netFlag(x: 104, y: b, name: "SDA"))
        if let sda = b2["SDA"] {
            elements.append(.wire(points: [CGPoint(x: 236, y: b), sda]))
        }
        elements.append(contentsOf: SchematicsKit.netFlag(x: 236, y: b, name: "SDA", side: .left))
        elements.append(.label(x: 170, y: 104, text: "用同名的网络标号", size: 12, muted: true))
        return elements
    }

    var body: some View {
        SchematicCanvas(width: 340, height: 150, elements: Self.buildElements())
            .padding(12)
            .background(LabTheme.sunken)
            .clipShape(RoundedRectangle(cornerRadius: LabTheme.cornerRadius))
            .overlay(
                RoundedRectangle(cornerRadius: LabTheme.cornerRadius)
                    .stroke(LabTheme.border, lineWidth: 1)
            )
            .accessibilityLabel("单片机的 PB7 和传感器的 SDA 脚：上面用一根导线相连，下面各挂一个名为 SDA 的网络标号，两种画法电气上一样")
    }
}
