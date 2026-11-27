import SwiftUI

/// Static figure: the standard way a microcontroller pin drives a relay coil.
/// An NPN transistor switches the coil's low side; a diode across the coil
/// (cathode to the supply) gives the coil current somewhere to go at turn-off.
/// Mirrors `ohmwork/src/widgets/components/RelayDriverFigure.tsx`.
struct RelayDriverFigure: View {
    var body: some View {
        SchematicCanvas(width: 280, height: 226) {
            SchematicElement.rail(x: 160, y: 40, label: "5 V")
            SchematicElement.wire(points: [CGPoint(x: 160, y: 40), CGPoint(x: 160, y: 50)])
            SchematicElement.wire(points: [CGPoint(x: 100, y: 50), CGPoint(x: 160, y: 50)])
            SchematicElement.wire(points: [CGPoint(x: 100, y: 110), CGPoint(x: 160, y: 110)])
            SchematicElement.wire(points: [CGPoint(x: 160, y: 110), CGPoint(x: 160, y: 130)])
            SchematicElement.wire(points: [CGPoint(x: 160, y: 190), CGPoint(x: 160, y: 200)])
            SchematicElement.wire(points: [CGPoint(x: 50, y: 160), CGPoint(x: 56, y: 160)])
            SchematicElement.junction(x: 160, y: 50)
            SchematicElement.junction(x: 160, y: 110)
            SchematicElement.inductor(x: 160, y: 80, rot: .r90, label: "继电器线圈", value: "约 70 mA")
            SchematicElement.diode(x: 100, y: 80, rot: .r270, label: "续流二极管", value: "1N4148", labelSide: .left)
            SchematicElement.bjt(x: 146, y: 160, label: "S8050")
            SchematicElement.resistor(x: 86, y: 160, label: "1 kΩ")
            SchematicElement.port(x: 50, y: 160, label: "GPIO", side: .left)
            SchematicElement.ground(x: 160, y: 200)
        }
        .padding(12)
        .background(LabTheme.sunken)
        .clipShape(RoundedRectangle(cornerRadius: LabTheme.cornerRadius))
        .overlay(
            RoundedRectangle(cornerRadius: LabTheme.cornerRadius)
                .stroke(LabTheme.border, lineWidth: 1)
        )
        .accessibilityLabel("单片机引脚经过 1 kΩ 电阻驱动 NPN 三极管，三极管接在继电器线圈和地之间，线圈两端反向并联一只续流二极管")
    }
}
