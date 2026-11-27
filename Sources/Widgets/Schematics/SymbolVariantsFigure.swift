import SwiftUI

/// Static figure (340 × 178): one part, several drawings (plain MOSFET vs body-diode MOSFET,
/// and a dual op-amp split into U1A and U1B units).
/// Mirrors `ohmwork/src/widgets/schematics/SymbolVariantsFigure.tsx`.
struct SymbolVariantsFigure: View {
    var body: some View {
        SchematicCanvas(width: 340, height: 178) {
            SchematicElement.mosfet(x: 40, y: 80, label: "Q1", value: "AO3400")
            SchematicElement.label(x: 47, y: 168, text: "简化画法", size: 12, muted: true)

            SchematicElement.mosfet(x: 150, y: 80)
            SchematicElement.diode(x: 186, y: 80, rot: .r270)
            SchematicElement.wire(points: [CGPoint(x: 164, y: 50), CGPoint(x: 186, y: 50)])
            SchematicElement.wire(points: [CGPoint(x: 164, y: 110), CGPoint(x: 186, y: 110)])
            SchematicElement.label(x: 198, y: 77, text: "Q1", anchor: .start)
            SchematicElement.label(x: 198, y: 92, text: "AO3400", anchor: .start, muted: true)
            SchematicElement.label(x: 160, y: 168, text: "带体二极管", size: 12, muted: true)

            SchematicElement.opAmp(x: 295, y: 45)
            SchematicElement.label(x: 294, y: 49.5, text: "U1A", size: 12)
            SchematicElement.opAmp(x: 295, y: 115)
            SchematicElement.label(x: 294, y: 119.5, text: "U1B", size: 12)
            SchematicElement.label(x: 295, y: 168, text: "双运放 LM358", size: 12, muted: true)
        }
        .padding(12)
        .background(LabTheme.sunken)
        .clipShape(RoundedRectangle(cornerRadius: LabTheme.cornerRadius))
        .overlay(
            RoundedRectangle(cornerRadius: LabTheme.cornerRadius)
                .stroke(LabTheme.border, lineWidth: 1)
        )
        .accessibilityLabel("同一个器件的几种画法：MOSFET 画不画体二极管，一颗双运放拆成 U1A 和 U1B 两个单元")
    }
}
