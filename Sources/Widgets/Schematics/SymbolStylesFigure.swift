import SwiftUI

/// Static figure (340 × 110): the same 10 kΩ resistor in the two drawing standards
/// (ANSI zigzag on the left, GB / IEC rectangle on the right).
/// Mirrors `ohmwork/src/widgets/schematics/SymbolStylesFigure.tsx`.
struct SymbolStylesFigure: View {
    var body: some View {
        SchematicCanvas(width: 340, height: 110) {
            SchematicElement.wire(points: [CGPoint(x: 40, y: 60), CGPoint(x: 60, y: 60)])
            SchematicElement.wire(points: [CGPoint(x: 120, y: 60), CGPoint(x: 140, y: 60)])
            SchematicElement.resistor(x: 90, y: 60, label: "R1", value: "10k")
            SchematicElement.label(x: 90, y: 96, text: "美标（ANSI）", muted: true)

            SchematicElement.wire(points: [CGPoint(x: 200, y: 60), CGPoint(x: 220, y: 60)])
            SchematicElement.wire(points: [CGPoint(x: 280, y: 60), CGPoint(x: 300, y: 60)])
            SchematicElement.resistor(x: 250, y: 60, variant: .iec, label: "R1", value: "10k")
            SchematicElement.label(x: 250, y: 96, text: "国标 / IEC", muted: true)
        }
        .padding(12)
        .background(LabTheme.sunken)
        .clipShape(RoundedRectangle(cornerRadius: LabTheme.cornerRadius))
        .overlay(
            RoundedRectangle(cornerRadius: LabTheme.cornerRadius)
                .stroke(LabTheme.border, lineWidth: 1)
        )
        .accessibilityLabel("同一只 10 kΩ 电阻的两种画法：左边美标折线，右边国标和 IEC 的矩形")
    }
}
