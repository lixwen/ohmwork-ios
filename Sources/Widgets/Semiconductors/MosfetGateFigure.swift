import SwiftUI

/// Static picture: the usual N-MOS low-side switch for a motor, with gate
/// resistor, pull-down and flyback diode.
/// Mirrors `ohmwork/src/widgets/semiconductors/MosfetGateFigure.tsx`.
struct MosfetGateFigure: View {
    var body: some View {
        SchematicCanvas(width: 330, height: 216) {
            SchematicElement.wire(points: [CGPoint(x: 60, y: 120), CGPoint(x: 90, y: 120)])
            SchematicElement.wire(points: [CGPoint(x: 150, y: 120), CGPoint(x: 180, y: 120)])
            SchematicElement.wire(points: [CGPoint(x: 165, y: 120), CGPoint(x: 165, y: 130)])
            SchematicElement.wire(points: [CGPoint(x: 165, y: 190), CGPoint(x: 224, y: 190)])
            SchematicElement.wire(points: [CGPoint(x: 224, y: 150), CGPoint(x: 224, y: 190)])
            SchematicElement.wire(points: [CGPoint(x: 224, y: 30), CGPoint(x: 270, y: 30)])
            SchematicElement.wire(points: [CGPoint(x: 224, y: 90), CGPoint(x: 270, y: 90)])
            SchematicElement.junction(x: 165, y: 120)
            SchematicElement.junction(x: 224, y: 190)
            SchematicElement.junction(x: 224, y: 30)
            SchematicElement.junction(x: 224, y: 90)
            SchematicElement.rail(x: 224, y: 30, label: "12 V")
            SchematicElement.meter(x: 224, y: 60, rot: .r90, letter: "M", label: "电机", labelSide: .left)
            SchematicElement.diode(x: 270, y: 60, rot: .r270, label: "续流", value: "二极管")
            SchematicElement.mosfet(x: 210, y: 120, label: "N-MOS")
            SchematicElement.ground(x: 224, y: 190)
            SchematicElement.resistor(x: 120, y: 120, label: "Rg", value: "100 Ω")
            SchematicElement.resistor(x: 165, y: 160, rot: .r90, label: "下拉", value: "10 kΩ", labelSide: .left)
            SchematicElement.port(x: 60, y: 120, label: "引脚", side: .left)
        }
        .padding(12)
        .background(LabTheme.sunken)
        .clipShape(RoundedRectangle(cornerRadius: LabTheme.cornerRadius))
        .overlay(
            RoundedRectangle(cornerRadius: LabTheme.cornerRadius)
                .stroke(LabTheme.border, lineWidth: 1)
        )
        .accessibilityLabel("N 沟道 MOSFET 低边开关驱动电机：栅极串联电阻、下拉电阻和续流二极管")
    }
}
