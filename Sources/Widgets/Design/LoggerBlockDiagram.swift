import SwiftUI

/// System block diagram of the battery-powered temperature / humidity logger.
/// Mirrors `ohmwork/src/widgets/design/LoggerBlockDiagram.tsx`.
struct LoggerBlockDiagram: View {
    private static func block(x: CGFloat, y: CGFloat, w: CGFloat, h: CGFloat, title: String, sub: String) -> [SchematicElement] {
        let cx = x + w / 2
        let cy = y + h / 2
        return [
            .box(x: x, y: y, w: w, h: h, cornerRadius: 4, fill: LabTheme.background, stroke: LabTheme.foreground, lineWidth: 1.5),
            .label(x: cx, y: cy - 3, text: title, bold: true),
            .label(x: cx, y: cy + 13, text: sub, size: 12, muted: true),
        ]
    }

    private static func link(x0: CGFloat, x1: CGFloat, y: CGFloat, label: String, both: Bool = false, color: Color? = nil) -> [SchematicElement] {
        let stroke = color ?? LabTheme.mutedForeground
        var p = Path()
        p.move(to: CGPoint(x: x0, y: y)); p.addLine(to: CGPoint(x: x1, y: y))
        p.move(to: CGPoint(x: x1 - 7, y: y - 3.5)); p.addLine(to: CGPoint(x: x1, y: y)); p.addLine(to: CGPoint(x: x1 - 7, y: y + 3.5))
        if both {
            p.move(to: CGPoint(x: x0 + 7, y: y - 3.5)); p.addLine(to: CGPoint(x: x0, y: y)); p.addLine(to: CGPoint(x: x0 + 7, y: y + 3.5))
        }
        return [
            .customPath(path: p, stroke: stroke, lineWidth: 1.4),
            .label(x: (x0 + x1) / 2, y: y - 8, text: label, color: stroke),
        ]
    }

    private static func buildElements() -> [SchematicElement] {
        var els: [SchematicElement] = []
        els += block(x: 10, y: 20, w: 90, h: 44, title: "电池", sub: "CR2032")
        els += block(x: 10, y: 104, w: 90, h: 44, title: "温湿度传感器", sub: "SHT30")
        els += block(x: 140, y: 20, w: 60, h: 128, title: "单片机", sub: "低功耗")
        els += block(x: 240, y: 20, w: 90, h: 44, title: "Flash 存储", sub: "W25Q16")
        els += block(x: 240, y: 104, w: 90, h: 44, title: "下载和调试口", sub: "SWD、串口")
        els += link(x0: 100, x1: 140, y: 42, label: "3 V", color: LabTheme.Trace.voltage)
        els += link(x0: 100, x1: 140, y: 126, label: "I²C", both: true)
        els += link(x0: 200, x1: 240, y: 42, label: "SPI", both: true)
        els += link(x0: 200, x1: 240, y: 126, label: "SWD", both: true)
        return els
    }

    var body: some View {
        SchematicCanvas(width: 340, height: 168, elements: Self.buildElements())
            .padding(12)
            .background(LabTheme.sunken)
            .clipShape(RoundedRectangle(cornerRadius: LabTheme.cornerRadius))
            .overlay(
                RoundedRectangle(cornerRadius: LabTheme.cornerRadius)
                    .stroke(LabTheme.border, lineWidth: 1)
            )
            .accessibilityLabel("温湿度记录器的系统框图：电池给单片机供电，单片机通过 I²C 读传感器，通过 SPI 写 Flash，并引出下载和调试口")
    }
}
