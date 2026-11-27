import SwiftUI

/// UART wiring between two devices: TX crosses over to RX, grounds are joined.
/// Mirrors `ohmwork/src/widgets/mcu/UartWiringFigure.tsx`.
struct UartWiringFigure: View {
    private static let mcu = ChipSpec(x: 70, y: 75, w: 90, h: 90, right: ["TX", "RX", "GND"])
    private static let module = ChipSpec(x: 250, y: 75, w: 90, h: 90, left: ["TX", "RX", "GND"])

    var body: some View {
        let a = Self.mcu.pins()
        let b = Self.module.pins()

        return SchematicCanvas(width: 320, height: 135) {
            if let aTx = a["TX"], let bRx = b["RX"] {
                SchematicElement.wire(
                    points: [aTx, CGPoint(x: 150, y: 55), CGPoint(x: 170, y: 75), bRx],
                    color: LabTheme.Trace.voltage
                )
            }
            if let aRx = a["RX"], let bTx = b["TX"] {
                SchematicElement.wire(
                    points: [aRx, CGPoint(x: 150, y: 75), CGPoint(x: 170, y: 55), bTx],
                    color: LabTheme.Trace.second
                )
            }
            if let aGnd = a["GND"], let bGnd = b["GND"] {
                SchematicElement.wire(points: [aGnd, bGnd])
            }
            SchematicElement.label(x: 160, y: 112, text: "共地", muted: true)
            SchematicElement.chip(spec: Self.mcu, label: "单片机")
            SchematicElement.chip(spec: Self.module, label: "模块")
        }
        .padding(12)
        .background(LabTheme.sunken)
        .clipShape(RoundedRectangle(cornerRadius: LabTheme.cornerRadius))
        .overlay(
            RoundedRectangle(cornerRadius: LabTheme.cornerRadius)
                .stroke(LabTheme.border, lineWidth: 1)
        )
        .accessibilityLabel("单片机的 TX 接模块的 RX，单片机的 RX 接模块的 TX，两边的 GND 相连")
    }
}
