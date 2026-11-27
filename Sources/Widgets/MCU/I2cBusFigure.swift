import SwiftUI

private struct I2cChipItem {
    let spec: ChipSpec
    let label: String
    let sub: String
}

/// An I²C bus: every device hangs on the same two open-drain lines, which two resistors pull up.
/// Mirrors `ohmwork/src/widgets/mcu/I2cBusFigure.tsx`.
struct I2cBusFigure: View {
    private static let sdaY: CGFloat = 100
    private static let sclY: CGFloat = 130

    private static let chips: [I2cChipItem] = [
        I2cChipItem(spec: ChipSpec(x: 120, y: 190, w: 70, h: 60, top: ["SDA", "SCL"], pitch: 30), label: "主机", sub: "单片机"),
        I2cChipItem(spec: ChipSpec(x: 205, y: 190, w: 70, h: 60, top: ["SDA", "SCL"], pitch: 30), label: "从机", sub: "0x48"),
        I2cChipItem(spec: ChipSpec(x: 290, y: 190, w: 70, h: 60, top: ["SDA", "SCL"], pitch: 30), label: "从机", sub: "0x3C"),
    ]

    private static func buildElements() -> [SchematicElement] {
        var elements: [SchematicElement] = [
            .wire(points: [CGPoint(x: 30, y: 30), CGPoint(x: 60, y: 30)]),
            .rail(x: 45, y: 30, label: "3.3 V"),
            .resistor(x: 30, y: 60, rot: .r90),
            .resistor(x: 60, y: 60, rot: .r90, label: "上拉", value: "4.7 kΩ × 2"),
            .wire(points: [CGPoint(x: 60, y: 90), CGPoint(x: 60, y: sdaY), CGPoint(x: 320, y: sdaY)], color: LabTheme.Trace.second),
            .wire(points: [CGPoint(x: 30, y: 90), CGPoint(x: 30, y: sclY), CGPoint(x: 320, y: sclY)], color: LabTheme.Trace.voltage),
            .label(x: 320, y: sdaY - 6, text: "SDA", anchor: .end, color: LabTheme.Trace.second),
            .label(x: 320, y: sclY - 6, text: "SCL", anchor: .end, color: LabTheme.Trace.voltage),
        ]
        for item in chips {
            let pins = item.spec.pins()
            if let sda = pins["SDA"] {
                elements.append(.wire(points: [sda, CGPoint(x: sda.x, y: sdaY)], color: LabTheme.Trace.second))
                elements.append(.junction(x: sda.x, y: sdaY, color: LabTheme.Trace.second))
            }
            if let scl = pins["SCL"] {
                elements.append(.wire(points: [scl, CGPoint(x: scl.x, y: sclY)], color: LabTheme.Trace.voltage))
                elements.append(.junction(x: scl.x, y: sclY, color: LabTheme.Trace.voltage))
            }
            elements.append(.chip(spec: item.spec, label: item.label, sub: item.sub))
        }
        return elements
    }

    var body: some View {
        SchematicCanvas(width: 340, height: 230, elements: Self.buildElements())
            .padding(12)
            .background(LabTheme.sunken)
            .clipShape(RoundedRectangle(cornerRadius: LabTheme.cornerRadius))
            .overlay(
                RoundedRectangle(cornerRadius: LabTheme.cornerRadius)
                    .stroke(LabTheme.border, lineWidth: 1)
            )
            .accessibilityLabel("一个主机和两个从机并联在 SDA、SCL 两根线上，两根线各有一只上拉电阻接到 3.3 V")
    }
}
