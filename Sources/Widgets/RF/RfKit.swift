import SwiftUI

/// Shared helpers for the RF chapter's widgets, ported from `ohmwork/src/widgets/rf/kit.tsx`.
enum RfKit {
    /// Speed of light in vacuum, m/s.
    static let c0: Double = CircuitMath.speedOfLight

    /// A length the way people say it: 3 km, 69.1 cm, 3.06 cm, 3.9 mm.
    static func formatLength(_ metres: Double, digits: Int = 3) -> String {
        if !metres.isFinite { return SIFormat.sig(metres) }
        let a = abs(metres)
        if a >= 999.5 { return "\(SIFormat.sig(metres / 1000.0, digits: digits)) km" }
        if a >= 0.9995 { return "\(SIFormat.sig(metres, digits: digits)) m" }
        if a >= 0.009995 { return "\(SIFormat.sig(metres * 100.0, digits: digits)) cm" }
        return "\(SIFormat.sig(metres * 1000.0, digits: digits)) mm"
    }

    /// Decibels with one decimal; an infinite value reads "∞".
    static func formatDb(_ value: Double, unit: String = "dB", decimals: Int = 1) -> String {
        if !value.isFinite { return value > 0 ? "∞" : "−∞" }
        return "\(SIFormat.fixed(value, decimals: decimals)) \(unit)"
    }

    /// Small seeded generator (mulberry32): the same seed always gives the same sequence,
    /// so pictures don't jump between renders.
    static func seeded(_ seed: UInt32) -> () -> Double {
        var a = seed
        return {
            a = a &+ 0x6d2b_79f5
            var t = a
            t = (t ^ (t >> 15)) &* (t | 1)
            t ^= t &+ ((t ^ (t >> 7)) &* (t | 61))
            return Double(t ^ (t >> 14)) / 4_294_967_296.0
        }
    }

    /// Draw baseline-aligned label text inside a SwiftUI `GraphicsContext`, matching `<Label>` in `kit.tsx`.
    static func drawLabel(
        in ctx: inout GraphicsContext,
        x: CGFloat,
        y: CGFloat,
        text: String,
        anchor: TextAnchor = .middle,
        size: CGFloat = 12,
        weight: Font.Weight = .regular,
        color: Color = LabTheme.foreground
    ) {
        let unitAnchor: UnitPoint = anchor == .start ? .leading : (anchor == .end ? .trailing : .center)
        let txt = Text(text)
            .font(.system(size: size, weight: weight).monospacedDigit())
            .foregroundColor(color)
        ctx.draw(txt, at: CGPoint(x: x, y: y - size * 0.35), anchor: unitAnchor)
    }
}

/// Responsive full-width vector canvas matching `Canvas` in `ohmwork/src/widgets/rf/kit.tsx`.
struct RfCanvas: View {
    let height: CGFloat
    var minWidth: CGFloat = 260
    let accessibilityLabelText: String
    let draw: (_ ctx: inout GraphicsContext, _ width: CGFloat, _ height: CGFloat) -> Void

    var body: some View {
        GeometryReader { geo in
            let avail = max(1, geo.size.width)
            let logicalW = max(minWidth, avail)
            let scale = avail / logicalW
            Canvas { ctx, _ in
                if scale < 1 {
                    ctx.scaleBy(x: scale, y: scale)
                }
                draw(&ctx, logicalW, height)
            }
        }
        .frame(height: height)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabelText)
    }
}

/// Wrapping flow layout for chip/preset button groups in `LabControls`.
struct RfFlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowH: CGFloat = 0
        var totalW: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > maxWidth {
                totalW = max(totalW, x - spacing)
                x = 0
                y += rowH + spacing
                rowH = 0
            }
            x += size.width + spacing
            rowH = max(rowH, size.height)
        }
        totalW = max(totalW, max(0, x - spacing))
        return CGSize(width: maxWidth.isFinite ? maxWidth : totalW, height: y + rowH)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowH: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > bounds.minX && x + size.width > bounds.maxX {
                x = bounds.minX
                y += rowH + spacing
                rowH = 0
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowH = max(rowH, size.height)
        }
    }
}

/// Small pill/chip button matching `<Button size="sm">` in `LabControls`.
struct RfChipButton: View {
    let title: String
    var dotColor: Color? = nil
    var isSelected: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let dotColor {
                    Circle()
                        .fill(dotColor)
                        .frame(width: 8, height: 8)
                }
                Text(title)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(LabTheme.foreground)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(LabTheme.background)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke(isSelected ? LabTheme.foreground : LabTheme.inputBorder, lineWidth: isSelected ? 1.25 : 1)
            )
        }
        .buttonStyle(.plain)
    }
}
