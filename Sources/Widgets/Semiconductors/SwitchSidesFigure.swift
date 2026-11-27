import SwiftUI

/// Static picture: NPN low-side switch next to PNP high-side switch.
/// Mirrors `ohmwork/src/widgets/semiconductors/SwitchSidesFigure.tsx`.
struct SwitchSidesFigure: View {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    var body: some View {
        let lowSide = VStack(spacing: 4) {
            SchematicCanvas(width: 210, height: 176) {
                SchematicElement.wire(points: [CGPoint(x: 26, y: 120), CGPoint(x: 36, y: 120)])
                SchematicElement.wire(points: [CGPoint(x: 96, y: 120), CGPoint(x: 106, y: 120)])
                SchematicElement.rail(x: 150, y: 30, label: "VCC")
                SchematicElement.lamp(x: 150, y: 60, rot: .r90, label: "负载")
                SchematicElement.bjt(x: 136, y: 120, label: "NPN")
                SchematicElement.ground(x: 150, y: 150)
                SchematicElement.resistor(x: 66, y: 120, label: "Rb")
                SchematicElement.port(x: 26, y: 120, label: "引脚", side: .bottom)
            }
            .accessibilityLabel("NPN 低边开关：负载接电源，三极管接在负载和地之间")

            Text("低边开关（NPN）：引脚出高电平时导通")
                .font(.caption)
                .foregroundStyle(LabTheme.mutedForeground)
                .multilineTextAlignment(.center)
        }

        let highSide = VStack(spacing: 4) {
            SchematicCanvas(width: 210, height: 186) {
                SchematicElement.wire(points: [CGPoint(x: 26, y: 70), CGPoint(x: 36, y: 70)])
                SchematicElement.wire(points: [CGPoint(x: 96, y: 70), CGPoint(x: 106, y: 70)])
                SchematicElement.wire(points: [CGPoint(x: 150, y: 30), CGPoint(x: 150, y: 40)])
                SchematicElement.rail(x: 150, y: 30, label: "VCC")
                SchematicElement.bjt(x: 136, y: 70, type: .pnp, flip: true, label: "PNP")
                SchematicElement.lamp(x: 150, y: 130, rot: .r90, label: "负载")
                SchematicElement.ground(x: 150, y: 160)
                SchematicElement.resistor(x: 66, y: 70, label: "Rb")
                SchematicElement.port(x: 26, y: 70, label: "引脚", side: .bottom)
            }
            .accessibilityLabel("PNP 高边开关：三极管接在电源和负载之间，负载另一端接地")

            Text("高边开关（PNP）：引脚出低电平时导通")
                .font(.caption)
                .foregroundStyle(LabTheme.mutedForeground)
                .multilineTextAlignment(.center)
        }

        Group {
            if horizontalSizeClass == .regular {
                HStack(alignment: .top, spacing: 24) {
                    lowSide
                    highSide
                }
            } else {
                VStack(spacing: 16) {
                    lowSide
                    highSide
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(12)
        .background(LabTheme.sunken)
        .clipShape(RoundedRectangle(cornerRadius: LabTheme.cornerRadius))
        .overlay(
            RoundedRectangle(cornerRadius: LabTheme.cornerRadius)
                .stroke(LabTheme.border, lineWidth: 1)
        )
    }
}
