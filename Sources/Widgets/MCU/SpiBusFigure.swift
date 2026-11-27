import SwiftUI

/// One SPI master, two slaves: three shared lines plus a chip-select wire of its own for each slave.
/// Mirrors `ohmwork/src/widgets/mcu/SpiBusFigure.tsx`.
struct SpiBusFigure: View {
    private static let master = ChipSpec(x: 60, y: 115, w: 80, h: 120, right: ["CS1", "SCK", "MOSI", "MISO", "CS2"])
    private static let slaveA = ChipSpec(x: 270, y: 65, w: 80, h: 90, left: ["CS", "SCK", "MOSI", "MISO"])
    private static let slaveB = ChipSpec(x: 270, y: 175, w: 80, h: 90, left: ["MISO", "MOSI", "SCK", "CS"])

    var body: some View {
        let m = Self.master.pins()
        let a = Self.slaveA.pins()
        let b = Self.slaveB.pins()

        return SchematicCanvas(width: 320, height: 235) {
            if let mCs1 = m["CS1"], let aCs = a["CS"] {
                SchematicElement.wire(points: [mCs1, CGPoint(x: 125, y: 75), CGPoint(x: 125, y: 35), aCs])
            }
            if let mCs2 = m["CS2"], let bCs = b["CS"] {
                SchematicElement.wire(points: [mCs2, CGPoint(x: 125, y: 155), CGPoint(x: 125, y: 205), bCs])
            }
            if let mSck = m["SCK"], let aSck = a["SCK"], let bSck = b["SCK"] {
                SchematicElement.wire(points: [mSck, CGPoint(x: 140, y: 95)], color: LabTheme.Trace.voltage)
                SchematicElement.wire(points: [aSck, CGPoint(x: 140, y: 55), CGPoint(x: 140, y: 185), bSck], color: LabTheme.Trace.voltage)
                SchematicElement.junction(x: 140, y: 95, color: LabTheme.Trace.voltage)
            }
            if let mMosi = m["MOSI"], let aMosi = a["MOSI"], let bMosi = b["MOSI"] {
                SchematicElement.wire(points: [mMosi, CGPoint(x: 160, y: 115)], color: LabTheme.Trace.second)
                SchematicElement.wire(points: [aMosi, CGPoint(x: 160, y: 75), CGPoint(x: 160, y: 165), bMosi], color: LabTheme.Trace.second)
                SchematicElement.junction(x: 160, y: 115, color: LabTheme.Trace.second)
            }
            if let mMiso = m["MISO"], let aMiso = a["MISO"], let bMiso = b["MISO"] {
                SchematicElement.wire(points: [mMiso, CGPoint(x: 180, y: 135)], color: LabTheme.Trace.third)
                SchematicElement.wire(points: [aMiso, CGPoint(x: 180, y: 95), CGPoint(x: 180, y: 145), bMiso], color: LabTheme.Trace.third)
                SchematicElement.junction(x: 180, y: 135, color: LabTheme.Trace.third)
            }
            SchematicElement.chip(spec: Self.master)
            SchematicElement.label(x: 42, y: 119.5, text: "主机", bold: true)
            SchematicElement.chip(spec: Self.slaveA)
            SchematicElement.label(x: 288, y: 69.5, text: "Flash", bold: true)
            SchematicElement.chip(spec: Self.slaveB)
            SchematicElement.label(x: 288, y: 179.5, text: "屏幕", bold: true)
        }
        .padding(12)
        .background(LabTheme.sunken)
        .clipShape(RoundedRectangle(cornerRadius: LabTheme.cornerRadius))
        .overlay(
            RoundedRectangle(cornerRadius: LabTheme.cornerRadius)
                .stroke(LabTheme.border, lineWidth: 1)
        )
        .accessibilityLabel("一个 SPI 主机接两个从机：SCK、MOSI、MISO 三根线共用，每个从机各有一根片选线")
    }
}
