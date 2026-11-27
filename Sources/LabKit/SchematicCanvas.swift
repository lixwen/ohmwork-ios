import SwiftUI

enum SchematicRot: Int, Hashable {
    case r0 = 0
    case r90 = 90
    case r180 = 180
    case r270 = 270

    var radians: CGFloat {
        CGFloat(rawValue) * .pi / 180.0
    }
}

enum SchematicLabelSide: Hashable {
    case top, bottom, left, right
}

enum ResistorVariant: Hashable {
    case zigzag, iec
}

enum SourceKind: Hashable {
    case dc, ac, current
}

enum DiodeVariant: Hashable {
    case diode, zener, schottky, photo
}

enum TransistorBjtType: Hashable {
    case npn, pnp
}

enum TransistorMosfetType: Hashable {
    case n, p
}

enum LogicGateType: Hashable {
    case and, or, not, nand, nor, xor, xnor, buf
}

enum TextAnchor: Hashable {
    case start, middle, end
}

struct ChipSpec: Hashable {
    let x: CGFloat
    let y: CGFloat
    let w: CGFloat
    let h: CGFloat
    var left: [String] = []
    var right: [String] = []
    var top: [String] = []
    var bottom: [String] = []
    var pitch: CGFloat = 20

    func pins() -> [String: CGPoint] {
        var out: [String: CGPoint] = [:]
        func along(_ names: [String], place: (CGFloat) -> CGPoint) {
            for (i, name) in names.enumerated() where !name.isEmpty {
                let offset = (CGFloat(i) - CGFloat(names.count - 1) / 2.0) * pitch
                out[name] = place(offset)
            }
        }
        along(left) { o in CGPoint(x: x - w / 2 - 14, y: y + o) }
        along(right) { o in CGPoint(x: x + w / 2 + 14, y: y + o) }
        along(top) { o in CGPoint(x: x + o, y: y - h / 2 - 14) }
        along(bottom) { o in CGPoint(x: x + o, y: y + h / 2 + 14) }
        return out
    }
}

struct SchematicPartMeta {
    var x: CGFloat
    var y: CGFloat
    var rot: SchematicRot = .r0
    var label: String? = nil
    var value: String? = nil
    var labelSide: SchematicLabelSide? = nil
    var color: Color? = nil
    var dim: Bool = false
}

enum SchematicElement: Identifiable {
    case wire(id: String = UUID().uuidString, points: [CGPoint], current: Double? = nil, scale: Double = 1.0, color: Color? = nil, dashed: Bool = false, width: CGFloat = 1.75, dotColor: Color = LabTheme.Trace.current)
    case resistor(x: CGFloat, y: CGFloat, rot: SchematicRot = .r0, variant: ResistorVariant = .zigzag, variable: Bool = false, label: String? = nil, value: String? = nil, labelSide: SchematicLabelSide? = nil, color: Color? = nil, dim: Bool = false)
    case potentiometer(x: CGFloat, y: CGFloat, rot: SchematicRot = .r0, label: String? = nil, value: String? = nil, labelSide: SchematicLabelSide? = nil, color: Color? = nil, dim: Bool = false)
    case capacitor(x: CGFloat, y: CGFloat, rot: SchematicRot = .r0, polarized: Bool = false, label: String? = nil, value: String? = nil, labelSide: SchematicLabelSide? = nil, color: Color? = nil, dim: Bool = false)
    case inductor(x: CGFloat, y: CGFloat, rot: SchematicRot = .r0, core: Bool = false, label: String? = nil, value: String? = nil, labelSide: SchematicLabelSide? = nil, color: Color? = nil, dim: Bool = false)
    case battery(x: CGFloat, y: CGFloat, rot: SchematicRot = .r0, label: String? = nil, value: String? = nil, labelSide: SchematicLabelSide? = nil, color: Color? = nil, dim: Bool = false)
    case source(x: CGFloat, y: CGFloat, rot: SchematicRot = .r0, kind: SourceKind = .dc, label: String? = nil, value: String? = nil, labelSide: SchematicLabelSide? = nil, color: Color? = nil, dim: Bool = false)
    case diode(x: CGFloat, y: CGFloat, rot: SchematicRot = .r0, variant: DiodeVariant = .diode, label: String? = nil, value: String? = nil, labelSide: SchematicLabelSide? = nil, color: Color? = nil, dim: Bool = false)
    case led(x: CGFloat, y: CGFloat, rot: SchematicRot = .r0, glowColor: LabTheme.Glow = .red, brightness: Double = 0, label: String? = nil, value: String? = nil, labelSide: SchematicLabelSide? = nil, color: Color? = nil, dim: Bool = false)
    case lamp(x: CGFloat, y: CGFloat, rot: SchematicRot = .r0, brightness: Double = 0, label: String? = nil, value: String? = nil, labelSide: SchematicLabelSide? = nil, color: Color? = nil, dim: Bool = false)
    case switchPart(x: CGFloat, y: CGFloat, rot: SchematicRot = .r0, closed: Bool = false, label: String? = nil, value: String? = nil, labelSide: SchematicLabelSide? = nil, color: Color? = nil, dim: Bool = false, onTap: (() -> Void)? = nil)
    case fuse(x: CGFloat, y: CGFloat, rot: SchematicRot = .r0, blown: Bool = false, label: String? = nil, value: String? = nil, labelSide: SchematicLabelSide? = nil, color: Color? = nil, dim: Bool = false)
    case crystal(x: CGFloat, y: CGFloat, rot: SchematicRot = .r0, label: String? = nil, value: String? = nil, labelSide: SchematicLabelSide? = nil, color: Color? = nil, dim: Bool = false)
    case meter(x: CGFloat, y: CGFloat, rot: SchematicRot = .r0, letter: String = "V", label: String? = nil, value: String? = nil, labelSide: SchematicLabelSide? = nil, color: Color? = nil, dim: Bool = false)
    case bjt(x: CGFloat, y: CGFloat, rot: SchematicRot = .r0, type: TransistorBjtType = .npn, flip: Bool = false, circle: Bool = true, label: String? = nil, value: String? = nil, labelSide: SchematicLabelSide? = nil, color: Color? = nil, dim: Bool = false)
    case mosfet(x: CGFloat, y: CGFloat, rot: SchematicRot = .r0, type: TransistorMosfetType = .n, flip: Bool = false, label: String? = nil, value: String? = nil, labelSide: SchematicLabelSide? = nil, color: Color? = nil, dim: Bool = false)
    case opAmp(x: CGFloat, y: CGFloat, rot: SchematicRot = .r0, plusOnTop: Bool = false, label: String? = nil, value: String? = nil, labelSide: SchematicLabelSide? = nil, color: Color? = nil, dim: Bool = false)
    case gate(x: CGFloat, y: CGFloat, rot: SchematicRot = .r0, type: LogicGateType, a: Bool? = nil, b: Bool? = nil, out: Bool? = nil, label: String? = nil, value: String? = nil, labelSide: SchematicLabelSide? = nil, color: Color? = nil, dim: Bool = false)
    case ground(x: CGFloat, y: CGFloat, color: Color? = nil)
    case rail(x: CGFloat, y: CGFloat, label: String? = nil, color: Color? = nil)
    case junction(x: CGFloat, y: CGFloat, color: Color? = nil)
    case port(x: CGFloat, y: CGFloat, label: String? = nil, side: SchematicLabelSide = .right, color: Color? = nil)
    case antenna(x: CGFloat, y: CGFloat, color: Color? = nil)
    case arrow(from: CGPoint, to: CGPoint, label: String? = nil, color: Color? = nil, labelSide: CGFloat = 1)
    case chip(spec: ChipSpec, label: String? = nil, sub: String? = nil, color: Color? = nil)
    case label(x: CGFloat, y: CGFloat, text: String, anchor: TextAnchor = .middle, size: CGFloat = 13, color: Color? = nil, bold: Bool = false, muted: Bool = false)
    case box(x: CGFloat, y: CGFloat, w: CGFloat, h: CGFloat, cornerRadius: CGFloat = 4, fill: Color? = nil, stroke: Color? = nil, lineWidth: CGFloat = 1.5, dashed: Bool = false)
    case circleShape(x: CGFloat, y: CGFloat, r: CGFloat, fill: Color? = nil, stroke: Color? = nil, lineWidth: CGFloat = 1.5)
    case customPath(path: Path, fill: Color? = nil, stroke: Color? = nil, lineWidth: CGFloat = 1.75, dashed: Bool = false)

    var id: String { UUID().uuidString }
}

@resultBuilder
struct SchematicBuilder {
    static func buildBlock(_ components: [SchematicElement]...) -> [SchematicElement] {
        components.flatMap { $0 }
    }
    static func buildExpression(_ expression: SchematicElement) -> [SchematicElement] {
        [expression]
    }
    static func buildExpression(_ expressions: [SchematicElement]) -> [SchematicElement] {
        expressions
    }
    static func buildOptional(_ component: [SchematicElement]?) -> [SchematicElement] {
        component ?? []
    }
    static func buildEither(first component: [SchematicElement]) -> [SchematicElement] {
        component
    }
    static func buildEither(second component: [SchematicElement]) -> [SchematicElement] {
        component
    }
    static func buildArray(_ components: [[SchematicElement]]) -> [SchematicElement] {
        components.flatMap { $0 }
    }
}

/// Pure native SwiftUI vector schematic renderer matching `src/lab/schematic.tsx`.
struct SchematicCanvas: View {
    let width: CGFloat
    let height: CGFloat
    let elements: [SchematicElement]

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    init(width: CGFloat, height: CGFloat, elements: [SchematicElement]) {
        self.width = width
        self.height = height
        self.elements = elements
    }

    init(width: CGFloat, height: CGFloat, @SchematicBuilder content: () -> [SchematicElement]) {
        self.width = width
        self.height = height
        self.elements = content()
    }

    private var hasFlow: Bool {
        elements.contains {
            if case .wire(_, _, let current, let scale, _, _, _, _) = $0,
               let current {
                let rate = max(-1.6, min(1.6, current / max(scale, 1e-12)))
                return abs(rate) > 0.004
            }
            return false
        }
    }

    private var tapTargets: [(CGRect, () -> Void)] {
        elements.compactMap { el in
            if case .switchPart(let x, let y, _, _, _, _, _, _, _, let onTap) = el, let onTap {
                return (CGRect(x: x - 32, y: y - 22, width: 64, height: 44), onTap)
            }
            return nil
        }
    }

    var body: some View {
        let animate = hasFlow && !reduceMotion
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !animate)) { timeline in
            let now = timeline.date.timeIntervalSinceReferenceDate
            GeometryReader { geo in
                let scale = min(geo.size.width / width, geo.size.height / height)
                let dx = (geo.size.width - width * scale) / 2.0
                let dy = (geo.size.height - height * scale) / 2.0
                ZStack(alignment: .topLeading) {
                    Canvas { ctx, size in
                        let s = min(size.width / width, size.height / height)
                        let ox = (size.width - width * s) / 2.0
                        let oy = (size.height - height * s) / 2.0
                        ctx.translateBy(x: ox, y: oy)
                        ctx.scaleBy(x: s, y: s)

                        let resolvedFg = LabTheme.foreground
                        let resolvedMuted = LabTheme.mutedForeground
                        let resolvedBg = LabTheme.background

                        for el in elements {
                            drawElement(
                                el,
                                in: &ctx,
                                time: now,
                                fg: resolvedFg,
                                muted: resolvedMuted,
                                bg: resolvedBg
                            )
                        }
                    }

                    // Interactive tap hitboxes (e.g., clickable switches)
                    ForEach(Array(tapTargets.enumerated()), id: \.offset) { _, target in
                        let rect = target.0
                        Color.clear
                            .contentShape(Rectangle())
                            .frame(width: rect.width * scale, height: rect.height * scale)
                            .position(
                                x: dx + rect.midX * scale,
                                y: dy + rect.midY * scale
                            )
                            .onTapGesture {
                                target.1()
                            }
                    }
                }
            }
        }
        .aspectRatio(width / height, contentMode: .fit)
        .frame(maxWidth: width * 1.4)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
    }

    // MARK: - Element Drawing

    private func drawElement(
        _ el: SchematicElement,
        in ctx: inout GraphicsContext,
        time: TimeInterval,
        fg: Color,
        muted: Color,
        bg: Color
    ) {
        let baseStroke = StrokeStyle(lineWidth: 1.75, lineCap: .round, lineJoin: .round)

        switch el {
        case .wire(_, let points, let current, let scale, let color, let dashed, let width, let dotColor):
            guard points.count >= 2 else { return }
            var p = Path()
            p.addLines(points)
            let strokeColor = color ?? fg
            let style = StrokeStyle(
                lineWidth: width,
                lineCap: .round,
                lineJoin: .round,
                dash: dashed ? [5, 5] : []
            )
            ctx.stroke(p, with: .color(strokeColor), style: style)

            if let current {
                let rate = max(-1.6, min(1.6, current / max(scale, 1e-12)))
                if abs(rate) > 0.004 {
                    let sign: Double = rate >= 0 ? 1.0 : -1.0
                    let speed = sign * (6.0 + 100.0 * pow(min(1.6, abs(rate)), 0.6))
                    let phase = (time * speed).truncatingRemainder(dividingBy: 16.0)
                    let dashPhase = CGFloat(-phase)
                    let dotStyle = StrokeStyle(
                        lineWidth: 4.5,
                        lineCap: .round,
                        lineJoin: .round,
                        dash: [0.01, 16],
                        dashPhase: dashPhase
                    )
                    ctx.stroke(p, with: .color(dotColor), style: dotStyle)
                }
            }

        case .resistor(let x, let y, let rot, let variant, let variable, let label, let value, let labelSide, let color, let dim):
            drawPart(in: &ctx, x: x, y: y, rot: rot, ext: 8, label: label, value: value, labelSide: labelSide, color: color, dim: dim, fg: fg, muted: muted) { c, strokeC in
                var p = Path()
                if variant == .iec {
                    p.move(to: CGPoint(x: -30, y: 0)); p.addLine(to: CGPoint(x: -18, y: 0))
                    p.move(to: CGPoint(x: 18, y: 0)); p.addLine(to: CGPoint(x: 30, y: 0))
                    p.addRect(CGRect(x: -18, y: -7, width: 36, height: 14))
                } else {
                    p.move(to: CGPoint(x: -30, y: 0))
                    p.addLine(to: CGPoint(x: -18, y: 0))
                    p.addLine(to: CGPoint(x: -15, y: -7))
                    p.addLine(to: CGPoint(x: -9, y: 7))
                    p.addLine(to: CGPoint(x: -3, y: -7))
                    p.addLine(to: CGPoint(x: 3, y: 7))
                    p.addLine(to: CGPoint(x: 9, y: -7))
                    p.addLine(to: CGPoint(x: 15, y: 7))
                    p.addLine(to: CGPoint(x: 18, y: 0))
                    p.addLine(to: CGPoint(x: 30, y: 0))
                }
                if variable {
                    p.move(to: CGPoint(x: -12, y: 13)); p.addLine(to: CGPoint(x: 12, y: -13))
                    p.move(to: CGPoint(x: 12, y: -13)); p.addLine(to: CGPoint(x: 6, y: -11.5))
                    p.move(to: CGPoint(x: 12, y: -13)); p.addLine(to: CGPoint(x: 10.5, y: -7))
                }
                c.stroke(p, with: .color(strokeC), style: baseStroke)
            }

        case .potentiometer(let x, let y, let rot, let label, let value, let labelSide, let color, let dim):
            let side = labelSide ?? ((rot == .r90 || rot == .r270) ? .right : .bottom)
            drawPart(in: &ctx, x: x, y: y, rot: rot, ext: 8, label: label, value: value, labelSide: side, color: color, dim: dim, fg: fg, muted: muted) { c, strokeC in
                var p = Path()
                p.move(to: CGPoint(x: -30, y: 0))
                p.addLine(to: CGPoint(x: -18, y: 0))
                p.addLine(to: CGPoint(x: -15, y: -7))
                p.addLine(to: CGPoint(x: -9, y: 7))
                p.addLine(to: CGPoint(x: -3, y: -7))
                p.addLine(to: CGPoint(x: 3, y: 7))
                p.addLine(to: CGPoint(x: 9, y: -7))
                p.addLine(to: CGPoint(x: 15, y: 7))
                p.addLine(to: CGPoint(x: 18, y: 0))
                p.addLine(to: CGPoint(x: 30, y: 0))
                p.move(to: CGPoint(x: 0, y: -26)); p.addLine(to: CGPoint(x: 0, y: -10))
                p.move(to: CGPoint(x: -4, y: -16)); p.addLine(to: CGPoint(x: 0, y: -10)); p.addLine(to: CGPoint(x: 4, y: -16))
                c.stroke(p, with: .color(strokeC), style: baseStroke)
            }

        case .capacitor(let x, let y, let rot, let polarized, let label, let value, let labelSide, let color, let dim):
            drawPart(in: &ctx, x: x, y: y, rot: rot, ext: 12, label: label, value: value, labelSide: labelSide, color: color, dim: dim, fg: fg, muted: muted) { c, strokeC in
                var p = Path()
                p.move(to: CGPoint(x: -30, y: 0)); p.addLine(to: CGPoint(x: -4, y: 0))
                p.move(to: CGPoint(x: 4, y: 0)); p.addLine(to: CGPoint(x: 30, y: 0))
                p.move(to: CGPoint(x: -4, y: -12)); p.addLine(to: CGPoint(x: -4, y: 12))
                p.move(to: CGPoint(x: 4, y: -12)); p.addLine(to: CGPoint(x: 4, y: 12))
                c.stroke(p, with: .color(strokeC), style: baseStroke)
                if polarized {
                    var plus = Path()
                    plus.move(to: CGPoint(x: -15, y: -9)); plus.addLine(to: CGPoint(x: -9, y: -9))
                    plus.move(to: CGPoint(x: -12, y: -12)); plus.addLine(to: CGPoint(x: -12, y: -6))
                    c.stroke(plus, with: .color(strokeC), style: StrokeStyle(lineWidth: 1.25, lineCap: .round))
                }
            }

        case .inductor(let x, let y, let rot, let core, let label, let value, let labelSide, let color, let dim):
            drawPart(in: &ctx, x: x, y: y, rot: rot, ext: core ? 13 : 7, label: label, value: value, labelSide: labelSide, color: color, dim: dim, fg: fg, muted: muted) { c, strokeC in
                var p = Path()
                p.move(to: CGPoint(x: -30, y: 0))
                p.addLine(to: CGPoint(x: -18, y: 0))
                for i in 0..<4 {
                    let cx = -13.5 + CGFloat(i) * 9.0
                    p.addArc(center: CGPoint(x: cx, y: 0), radius: 4.5, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
                }
                p.addLine(to: CGPoint(x: 30, y: 0))
                c.stroke(p, with: .color(strokeC), style: baseStroke)
                if core {
                    var cp = Path()
                    cp.move(to: CGPoint(x: -18, y: -9)); cp.addLine(to: CGPoint(x: 18, y: -9))
                    cp.move(to: CGPoint(x: -18, y: -12)); cp.addLine(to: CGPoint(x: 18, y: -12))
                    c.stroke(cp, with: .color(strokeC), style: StrokeStyle(lineWidth: 1.25, lineCap: .round))
                }
            }

        case .battery(let x, let y, let rot, let label, let value, let labelSide, let color, let dim):
            drawPart(in: &ctx, x: x, y: y, rot: rot, ext: 12, label: label, value: value, labelSide: labelSide, color: color, dim: dim, fg: fg, muted: muted) { c, strokeC in
                var p1 = Path()
                p1.move(to: CGPoint(x: -30, y: 0)); p1.addLine(to: CGPoint(x: -4, y: 0))
                p1.move(to: CGPoint(x: 4, y: 0)); p1.addLine(to: CGPoint(x: 30, y: 0))
                p1.move(to: CGPoint(x: -4, y: -12)); p1.addLine(to: CGPoint(x: -4, y: 12))
                c.stroke(p1, with: .color(strokeC), style: baseStroke)

                var p2 = Path()
                p2.move(to: CGPoint(x: 4, y: -6)); p2.addLine(to: CGPoint(x: 4, y: 6))
                c.stroke(p2, with: .color(strokeC), style: StrokeStyle(lineWidth: 3.5, lineCap: .round))

                var plus = Path()
                plus.move(to: CGPoint(x: -15, y: -9)); plus.addLine(to: CGPoint(x: -9, y: -9))
                plus.move(to: CGPoint(x: -12, y: -12)); plus.addLine(to: CGPoint(x: -12, y: -6))
                c.stroke(plus, with: .color(strokeC), style: StrokeStyle(lineWidth: 1.25, lineCap: .round))
            }

        case .source(let x, let y, let rot, let kind, let label, let value, let labelSide, let color, let dim):
            let strokeC = color ?? fg
            drawPart(in: &ctx, x: x, y: y, rot: rot, ext: 14, label: label, value: value, labelSide: labelSide, color: color, dim: dim, fg: fg, muted: muted, overlay: { oc in
                if kind == .dc {
                    let (px, py) = rotPt(-6, 0, rot: rot)
                    let (mx, my) = rotPt(6, 0, rot: rot)
                    var op = Path()
                    op.move(to: CGPoint(x: px - 3.5, y: py)); op.addLine(to: CGPoint(x: px + 3.5, y: py))
                    op.move(to: CGPoint(x: px, y: py - 3.5)); op.addLine(to: CGPoint(x: px, y: py + 3.5))
                    op.move(to: CGPoint(x: mx - 3.5, y: my)); op.addLine(to: CGPoint(x: mx + 3.5, y: my))
                    oc.stroke(op, with: .color(strokeC), style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
                } else if kind == .ac {
                    var op = Path()
                    op.move(to: CGPoint(x: -8, y: 0))
                    op.addCurve(to: CGPoint(x: 0, y: 0), control1: CGPoint(x: -5.5, y: -8), control2: CGPoint(x: -2.5, y: -8))
                    op.addCurve(to: CGPoint(x: 8, y: 0), control1: CGPoint(x: 2.5, y: 8), control2: CGPoint(x: 5.5, y: 8))
                    oc.stroke(op, with: .color(strokeC), style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
                }
            }) { c, sc in
                var p = Path()
                p.move(to: CGPoint(x: -30, y: 0)); p.addLine(to: CGPoint(x: -14, y: 0))
                p.move(to: CGPoint(x: 14, y: 0)); p.addLine(to: CGPoint(x: 30, y: 0))
                p.addEllipse(in: CGRect(x: -14, y: -14, width: 28, height: 28))
                if kind == .current {
                    p.move(to: CGPoint(x: -8, y: 0)); p.addLine(to: CGPoint(x: 8, y: 0))
                    p.move(to: CGPoint(x: 3, y: -4)); p.addLine(to: CGPoint(x: 8, y: 0)); p.addLine(to: CGPoint(x: 3, y: 4))
                }
                c.stroke(p, with: .color(sc), style: baseStroke)
            }

        case .diode(let x, let y, let rot, let variant, let label, let value, let labelSide, let color, let dim):
            drawPart(in: &ctx, x: x, y: y, rot: rot, ext: variant == .photo ? 16 : 9, label: label, value: value, labelSide: labelSide, color: color, dim: dim, fg: fg, muted: muted) { c, sc in
                var p = Path()
                p.move(to: CGPoint(x: -30, y: 0)); p.addLine(to: CGPoint(x: -8, y: 0))
                p.move(to: CGPoint(x: 8, y: 0)); p.addLine(to: CGPoint(x: 30, y: 0))
                p.move(to: CGPoint(x: -8, y: -8)); p.addLine(to: CGPoint(x: -8, y: 8)); p.addLine(to: CGPoint(x: 8, y: 0)); p.closeSubpath()
                if variant == .zener {
                    p.move(to: CGPoint(x: 4, y: -11)); p.addLine(to: CGPoint(x: 8, y: -8)); p.addLine(to: CGPoint(x: 8, y: 8)); p.addLine(to: CGPoint(x: 12, y: 11))
                } else if variant == .schottky {
                    p.move(to: CGPoint(x: 12, y: -5)); p.addLine(to: CGPoint(x: 12, y: -8)); p.addLine(to: CGPoint(x: 8, y: -8)); p.addLine(to: CGPoint(x: 8, y: 8)); p.addLine(to: CGPoint(x: 4, y: 8)); p.addLine(to: CGPoint(x: 4, y: 5))
                } else {
                    p.move(to: CGPoint(x: 8, y: -8)); p.addLine(to: CGPoint(x: 8, y: 8))
                }
                c.stroke(p, with: .color(sc), style: baseStroke)
                if variant == .photo {
                    var ap = Path()
                    ap.move(to: CGPoint(x: 5, y: -20)); ap.addLine(to: CGPoint(x: -1, y: -13))
                    ap.move(to: CGPoint(x: -1, y: -13)); ap.addLine(to: CGPoint(x: -0.5, y: -17))
                    ap.move(to: CGPoint(x: -1, y: -13)); ap.addLine(to: CGPoint(x: 3, y: -13.5))
                    ap.move(to: CGPoint(x: 12, y: -20)); ap.addLine(to: CGPoint(x: 6, y: -13))
                    ap.move(to: CGPoint(x: 6, y: -13)); ap.addLine(to: CGPoint(x: 6.5, y: -17))
                    ap.move(to: CGPoint(x: 6, y: -13)); ap.addLine(to: CGPoint(x: 10, y: -13.5))
                    c.stroke(ap, with: .color(sc), style: StrokeStyle(lineWidth: 1.4, lineCap: .round, lineJoin: .round))
                }
            }

        case .led(let x, let y, let rot, let glowColor, let brightness, let label, let value, let labelSide, let color, let dim):
            let b = min(1, max(0, brightness))
            let gc = glowColor.color
            drawPart(in: &ctx, x: x, y: y, rot: rot, ext: 16, label: label, value: value, labelSide: labelSide, color: color, dim: dim, fg: fg, muted: muted) { c, sc in
                if b > 0.01 {
                    let r = 15.0 + b * 11.0
                    let halo = Path(ellipseIn: CGRect(x: -r, y: -r, width: r * 2, height: r * 2))
                    c.fill(halo, with: .color(gc.opacity(0.1 + b * 0.25)))
                }
                var tri = Path()
                tri.move(to: CGPoint(x: -8, y: -8)); tri.addLine(to: CGPoint(x: -8, y: 8)); tri.addLine(to: CGPoint(x: 8, y: 0)); tri.closeSubpath()
                if b > 0.01 {
                    c.fill(tri, with: .color(gc.opacity(b)))
                }
                var p = Path()
                p.move(to: CGPoint(x: -30, y: 0)); p.addLine(to: CGPoint(x: -8, y: 0))
                p.move(to: CGPoint(x: 8, y: 0)); p.addLine(to: CGPoint(x: 30, y: 0))
                p.addPath(tri)
                p.move(to: CGPoint(x: 8, y: -8)); p.addLine(to: CGPoint(x: 8, y: 8))
                c.stroke(p, with: .color(sc), style: baseStroke)

                var rays = Path()
                rays.move(to: CGPoint(x: -1, y: -13)); rays.addLine(to: CGPoint(x: 5, y: -20))
                rays.move(to: CGPoint(x: 5, y: -20)); rays.addLine(to: CGPoint(x: 4.5, y: -16))
                rays.move(to: CGPoint(x: 5, y: -20)); rays.addLine(to: CGPoint(x: 1, y: -19.5))
                rays.move(to: CGPoint(x: 6, y: -13)); rays.addLine(to: CGPoint(x: 12, y: -20))
                rays.move(to: CGPoint(x: 12, y: -20)); rays.addLine(to: CGPoint(x: 11.5, y: -16))
                rays.move(to: CGPoint(x: 12, y: -20)); rays.addLine(to: CGPoint(x: 8, y: -19.5))
                c.stroke(rays, with: .color(b > 0.05 ? gc : sc), style: StrokeStyle(lineWidth: 1.4, lineCap: .round, lineJoin: .round))
            }

        case .lamp(let x, let y, let rot, let brightness, let label, let value, let labelSide, let color, let dim):
            let b = min(1, max(0, brightness))
            let gc = LabTheme.Glow.amber.color
            drawPart(in: &ctx, x: x, y: y, rot: rot, ext: 13, label: label, value: value, labelSide: labelSide, color: color, dim: dim, fg: fg, muted: muted) { c, sc in
                if b > 0.01 {
                    let r = 14.0 + b * 12.0
                    c.fill(Path(ellipseIn: CGRect(x: -r, y: -r, width: r * 2, height: r * 2)), with: .color(gc.opacity(0.12 + b * 0.3)))
                }
                let bulb = Path(ellipseIn: CGRect(x: -12, y: -12, width: 24, height: 24))
                if b > 0.01 {
                    c.fill(bulb, with: .color(gc.opacity(b * 0.6)))
                }
                var p = Path()
                p.move(to: CGPoint(x: -30, y: 0)); p.addLine(to: CGPoint(x: -12, y: 0))
                p.move(to: CGPoint(x: 12, y: 0)); p.addLine(to: CGPoint(x: 30, y: 0))
                p.addPath(bulb)
                p.move(to: CGPoint(x: -8.5, y: -8.5)); p.addLine(to: CGPoint(x: 8.5, y: 8.5))
                p.move(to: CGPoint(x: -8.5, y: 8.5)); p.addLine(to: CGPoint(x: 8.5, y: -8.5))
                c.stroke(p, with: .color(sc), style: baseStroke)
            }

        case .switchPart(let x, let y, let rot, let closed, let label, let value, let labelSide, let color, let dim, _):
            drawPart(in: &ctx, x: x, y: y, rot: rot, ext: closed ? 6 : 15, label: label, value: value, labelSide: labelSide, color: color, dim: dim, fg: fg, muted: muted) { c, sc in
                var p = Path()
                p.move(to: CGPoint(x: -30, y: 0)); p.addLine(to: CGPoint(x: -14.5, y: 0))
                p.move(to: CGPoint(x: 14.5, y: 0)); p.addLine(to: CGPoint(x: 30, y: 0))
                p.addEllipse(in: CGRect(x: -14.5, y: -2.5, width: 5, height: 5))
                p.addEllipse(in: CGRect(x: 9.5, y: -2.5, width: 5, height: 5))
                if closed {
                    p.move(to: CGPoint(x: -9.5, y: 0)); p.addLine(to: CGPoint(x: 9.5, y: 0))
                } else {
                    p.move(to: CGPoint(x: -10, y: -1.5)); p.addLine(to: CGPoint(x: 9, y: -13))
                }
                c.stroke(p, with: .color(sc), style: baseStroke)
            }

        case .fuse(let x, let y, let rot, let blown, let label, let value, let labelSide, let color, let dim):
            drawPart(in: &ctx, x: x, y: y, rot: rot, ext: 7, label: label, value: value, labelSide: labelSide, color: color, dim: dim, fg: fg, muted: muted) { c, sc in
                var p = Path()
                if blown {
                    p.move(to: CGPoint(x: -30, y: 0)); p.addLine(to: CGPoint(x: -6, y: 0))
                    p.move(to: CGPoint(x: 6, y: 0)); p.addLine(to: CGPoint(x: 30, y: 0))
                } else {
                    p.move(to: CGPoint(x: -30, y: 0)); p.addLine(to: CGPoint(x: 30, y: 0))
                }
                p.addRect(CGRect(x: -14, y: -6, width: 28, height: 12))
                c.stroke(p, with: .color(sc), style: baseStroke)
            }

        case .crystal(let x, let y, let rot, let label, let value, let labelSide, let color, let dim):
            drawPart(in: &ctx, x: x, y: y, rot: rot, ext: 12, label: label, value: value, labelSide: labelSide, color: color, dim: dim, fg: fg, muted: muted) { c, sc in
                var p = Path()
                p.move(to: CGPoint(x: -30, y: 0)); p.addLine(to: CGPoint(x: -9, y: 0))
                p.move(to: CGPoint(x: 9, y: 0)); p.addLine(to: CGPoint(x: 30, y: 0))
                p.move(to: CGPoint(x: -9, y: -9)); p.addLine(to: CGPoint(x: -9, y: 9))
                p.move(to: CGPoint(x: 9, y: -9)); p.addLine(to: CGPoint(x: 9, y: 9))
                p.addRect(CGRect(x: -5, y: -11, width: 10, height: 22))
                c.stroke(p, with: .color(sc), style: baseStroke)
            }

        case .meter(let x, let y, let rot, let letter, let label, let value, let labelSide, let color, let dim):
            let strokeC = color ?? fg
            drawPart(in: &ctx, x: x, y: y, rot: rot, ext: 14, label: label, value: value, labelSide: labelSide, color: color, dim: dim, fg: fg, muted: muted, overlay: { oc in
                let txt = Text(letter).font(.system(size: 14, weight: .semibold)).foregroundColor(strokeC)
                oc.draw(txt, at: CGPoint(x: 0, y: 0), anchor: .center)
            }) { c, sc in
                var p = Path()
                p.move(to: CGPoint(x: -30, y: 0)); p.addLine(to: CGPoint(x: -13, y: 0))
                p.move(to: CGPoint(x: 13, y: 0)); p.addLine(to: CGPoint(x: 30, y: 0))
                p.addEllipse(in: CGRect(x: -13, y: -13, width: 26, height: 26))
                c.stroke(p, with: .color(sc), style: baseStroke)
            }

        case .bjt(let x, let y, let rot, let type, let flip, let circle, let label, let value, let labelSide, let color, let dim):
            let side = labelSide ?? .right
            drawPart(in: &ctx, x: x, y: y, rot: rot, ext: 22, flip: flip, label: label, value: value, labelSide: side, color: color, dim: dim, fg: fg, muted: muted) { c, sc in
                if circle {
                    let ring = Path(ellipseIn: CGRect(x: 3 - 19, y: -19, width: 38, height: 38))
                    c.stroke(ring, with: .color(sc), style: StrokeStyle(lineWidth: 1.25))
                }
                var p = Path()
                p.move(to: CGPoint(x: -30, y: 0)); p.addLine(to: CGPoint(x: -6, y: 0))
                p.move(to: CGPoint(x: -6, y: -5)); p.addLine(to: CGPoint(x: 14, y: -16)); p.addLine(to: CGPoint(x: 14, y: -30))
                p.move(to: CGPoint(x: -6, y: 5)); p.addLine(to: CGPoint(x: 14, y: 16)); p.addLine(to: CGPoint(x: 14, y: 30))
                c.stroke(p, with: .color(sc), style: baseStroke)

                var bar = Path()
                bar.move(to: CGPoint(x: -6, y: -11)); bar.addLine(to: CGPoint(x: -6, y: 11))
                c.stroke(bar, with: .color(sc), style: StrokeStyle(lineWidth: 3.0, lineCap: .round))

                var arrow = Path()
                if type == .npn {
                    arrow.move(to: CGPoint(x: 3.7, y: 14.3)); arrow.addLine(to: CGPoint(x: 11.5, y: 14.6)); arrow.addLine(to: CGPoint(x: 7.1, y: 8.2)); arrow.closeSubpath()
                } else {
                    arrow.move(to: CGPoint(x: -1, y: 7.75)); arrow.addLine(to: CGPoint(x: 6.8, y: 8.05)); arrow.addLine(to: CGPoint(x: 3.4, y: 14.2)); arrow.closeSubpath()
                }
                c.fill(arrow, with: .color(sc))
            }

        case .mosfet(let x, let y, let rot, let type, let flip, let label, let value, let labelSide, let color, let dim):
            let side = labelSide ?? .right
            drawPart(in: &ctx, x: x, y: y, rot: rot, ext: 20, flip: flip, label: label, value: value, labelSide: side, color: color, dim: dim, fg: fg, muted: muted) { c, sc in
                var p = Path()
                p.move(to: CGPoint(x: -30, y: 0)); p.addLine(to: CGPoint(x: -12, y: 0))
                p.move(to: CGPoint(x: -12, y: -10)); p.addLine(to: CGPoint(x: -12, y: 10))
                p.move(to: CGPoint(x: -6, y: -12)); p.addLine(to: CGPoint(x: -6, y: -5))
                p.move(to: CGPoint(x: -6, y: -3.5)); p.addLine(to: CGPoint(x: -6, y: 3.5))
                p.move(to: CGPoint(x: -6, y: 5)); p.addLine(to: CGPoint(x: -6, y: 12))
                p.move(to: CGPoint(x: -6, y: -8.5)); p.addLine(to: CGPoint(x: 14, y: -8.5)); p.addLine(to: CGPoint(x: 14, y: -30))
                p.move(to: CGPoint(x: -6, y: 8.5)); p.addLine(to: CGPoint(x: 14, y: 8.5)); p.addLine(to: CGPoint(x: 14, y: 30))
                p.move(to: CGPoint(x: -6, y: 0)); p.addLine(to: CGPoint(x: 14, y: 0)); p.addLine(to: CGPoint(x: 14, y: 8.5))
                c.stroke(p, with: .color(sc), style: baseStroke)

                var arrow = Path()
                if type == .n {
                    arrow.move(to: CGPoint(x: -5, y: 0)); arrow.addLine(to: CGPoint(x: 2, y: -3.5)); arrow.addLine(to: CGPoint(x: 2, y: 3.5)); arrow.closeSubpath()
                } else {
                    arrow.move(to: CGPoint(x: 6, y: 0)); arrow.addLine(to: CGPoint(x: -1, y: -3.5)); arrow.addLine(to: CGPoint(x: -1, y: 3.5)); arrow.closeSubpath()
                }
                c.fill(arrow, with: .color(sc))
            }

        case .opAmp(let x, let y, let rot, let plusOnTop, let label, let value, let labelSide, let color, let dim):
            drawPart(in: &ctx, x: x, y: y, rot: rot, ext: 30, label: label, value: value, labelSide: labelSide, color: color, dim: dim, fg: fg, muted: muted) { c, sc in
                let minusY: CGFloat = plusOnTop ? 14 : -14
                let plusY: CGFloat = -minusY
                var p = Path()
                p.move(to: CGPoint(x: -24, y: -28)); p.addLine(to: CGPoint(x: -24, y: 28)); p.addLine(to: CGPoint(x: 28, y: 0)); p.closeSubpath()
                p.move(to: CGPoint(x: -40, y: -14)); p.addLine(to: CGPoint(x: -24, y: -14))
                p.move(to: CGPoint(x: -40, y: 14)); p.addLine(to: CGPoint(x: -24, y: 14))
                p.move(to: CGPoint(x: 28, y: 0)); p.addLine(to: CGPoint(x: 44, y: 0))
                c.stroke(p, with: .color(sc), style: baseStroke)

                var signs = Path()
                signs.move(to: CGPoint(x: -20, y: minusY)); signs.addLine(to: CGPoint(x: -14, y: minusY))
                signs.move(to: CGPoint(x: -20, y: plusY)); signs.addLine(to: CGPoint(x: -14, y: plusY))
                signs.move(to: CGPoint(x: -17, y: plusY - 3)); signs.addLine(to: CGPoint(x: -17, y: plusY + 3))
                c.stroke(signs, with: .color(sc), style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
            }

        case .gate(let x, let y, let rot, let type, let a, let b, let out, let label, let value, let labelSide, let color, let dim):
            let side = labelSide ?? .bottom
            drawPart(in: &ctx, x: x, y: y, rot: rot, ext: 16, label: label, value: value, labelSide: side, color: color, dim: dim, fg: fg, muted: muted) { c, sc in
                let single = type == .not || type == .buf
                let orLike = type == .or || type == .nor || type == .xor || type == .xnor
                let exclusive = type == .xor || type == .xnor
                let bubble = type == .nand || type == .nor || type == .xnor || type == .not
                let inEnd: CGFloat = single ? -12 : (exclusive ? -18.5 : (orLike ? -13.5 : -14))
                let bodyEnd: CGFloat = single ? 8 : 14

                func drawLead(from: CGPoint, to: CGPoint, high: Bool?) {
                    var lp = Path()
                    lp.move(to: from); lp.addLine(to: to)
                    let col = (high == true) ? LabTheme.Trace.voltage : sc
                    let lw: CGFloat = (high == true) ? 2.25 : 1.75
                    c.stroke(lp, with: .color(col), style: StrokeStyle(lineWidth: lw, lineCap: .round))
                }

                if single {
                    drawLead(from: CGPoint(x: -30, y: 0), to: CGPoint(x: inEnd, y: 0), high: a)
                } else {
                    drawLead(from: CGPoint(x: -30, y: -8), to: CGPoint(x: inEnd, y: -8), high: a)
                    drawLead(from: CGPoint(x: -30, y: 8), to: CGPoint(x: inEnd, y: 8), high: b)
                }

                var body = Path()
                if single {
                    body.move(to: CGPoint(x: -12, y: -11)); body.addLine(to: CGPoint(x: -12, y: 11)); body.addLine(to: CGPoint(x: 8, y: 0)); body.closeSubpath()
                } else if orLike {
                    body.move(to: CGPoint(x: -16, y: -14))
                    body.addCurve(to: CGPoint(x: 14, y: 0), control1: CGPoint(x: -4, y: -14), control2: CGPoint(x: 8, y: -8))
                    body.addCurve(to: CGPoint(x: -16, y: 14), control1: CGPoint(x: 8, y: 8), control2: CGPoint(x: -4, y: 14))
                    body.addCurve(to: CGPoint(x: -16, y: -14), control1: CGPoint(x: -11, y: 5), control2: CGPoint(x: -11, y: -5))
                    body.closeSubpath()
                } else {
                    body.move(to: CGPoint(x: -14, y: -14))
                    body.addLine(to: CGPoint(x: 0, y: -14))
                    body.addArc(center: CGPoint(x: 0, y: 0), radius: 14, startAngle: .degrees(-90), endAngle: .degrees(90), clockwise: false)
                    body.addLine(to: CGPoint(x: -14, y: 14))
                    body.closeSubpath()
                }
                if exclusive {
                    body.move(to: CGPoint(x: -21, y: -14))
                    body.addCurve(to: CGPoint(x: -21, y: 14), control1: CGPoint(x: -16, y: -5), control2: CGPoint(x: -16, y: 5))
                }
                if bubble {
                    body.addEllipse(in: CGRect(x: bodyEnd, y: -3.5, width: 7, height: 7))
                }
                c.stroke(body, with: .color(sc), style: baseStroke)

                drawLead(from: CGPoint(x: bodyEnd + (bubble ? 7 : 0), y: 0), to: CGPoint(x: 30, y: 0), high: out)
            }

        case .ground(let x, let y, let color):
            let sc = color ?? fg
            var p = Path()
            p.move(to: CGPoint(x: x, y: y)); p.addLine(to: CGPoint(x: x, y: y + 8))
            p.move(to: CGPoint(x: x - 10, y: y + 8)); p.addLine(to: CGPoint(x: x + 10, y: y + 8))
            p.move(to: CGPoint(x: x - 6, y: y + 13)); p.addLine(to: CGPoint(x: x + 6, y: y + 13))
            p.move(to: CGPoint(x: x - 2, y: y + 18)); p.addLine(to: CGPoint(x: x + 2, y: y + 18))
            ctx.stroke(p, with: .color(sc), style: baseStroke)

        case .rail(let x, let y, let label, let color):
            let sc = color ?? fg
            var p = Path()
            p.move(to: CGPoint(x: x, y: y)); p.addLine(to: CGPoint(x: x, y: y - 10))
            p.move(to: CGPoint(x: x - 8, y: y - 10)); p.addLine(to: CGPoint(x: x + 8, y: y - 10))
            ctx.stroke(p, with: .color(sc), style: baseStroke)
            if let label {
                let txt = Text(label).font(.system(size: 13).monospacedDigit()).foregroundColor(sc)
                ctx.draw(txt, at: CGPoint(x: x, y: y - 16), anchor: .bottom)
            }

        case .junction(let x, let y, let color):
            let sc = color ?? fg
            ctx.fill(Path(ellipseIn: CGRect(x: x - 3, y: y - 3, width: 6, height: 6)), with: .color(sc))

        case .port(let x, let y, let label, let side, let color):
            let sc = color ?? fg
            let circle = Path(ellipseIn: CGRect(x: x - 3.5, y: y - 3.5, width: 7, height: 7))
            ctx.fill(circle, with: .color(bg))
            ctx.stroke(circle, with: .color(sc), style: baseStroke)
            if let label {
                let dx: CGFloat = side == .right ? 9 : (side == .left ? -9 : 0)
                let dy: CGFloat = side == .top ? -9 : (side == .bottom ? 12 : 0)
                let anchor: UnitPoint = side == .right ? .leading : (side == .left ? .trailing : .center)
                let txt = Text(label).font(.system(size: 13).monospacedDigit()).foregroundColor(sc)
                ctx.draw(txt, at: CGPoint(x: x + dx, y: y + dy), anchor: anchor)
            }

        case .antenna(let x, let y, let color):
            let sc = color ?? fg
            var p = Path()
            p.move(to: CGPoint(x: x, y: y)); p.addLine(to: CGPoint(x: x, y: y - 26))
            p.move(to: CGPoint(x: x, y: y - 12)); p.addLine(to: CGPoint(x: x - 10, y: y - 26))
            p.move(to: CGPoint(x: x, y: y - 12)); p.addLine(to: CGPoint(x: x + 10, y: y - 26))
            ctx.stroke(p, with: .color(sc), style: baseStroke)

        case .arrow(let from, let to, let label, let color, let labelSide):
            let sc = color ?? muted
            let dx = to.x - from.x
            let dy = to.y - from.y
            let len = max(hypot(dx, dy), 1)
            let ux = dx / len
            let uy = dy / len
            let hx = to.x - ux * 7
            let hy = to.y - uy * 7
            var p = Path()
            p.move(to: from); p.addLine(to: to)
            p.move(to: CGPoint(x: hx - uy * 3.5, y: hy + ux * 3.5))
            p.addLine(to: to)
            p.addLine(to: CGPoint(x: hx + uy * 3.5, y: hy - ux * 3.5))
            ctx.stroke(p, with: .color(sc), style: StrokeStyle(lineWidth: 1.4, lineCap: .round, lineJoin: .round))
            if let label {
                let mx = (from.x + to.x) / 2 - uy * 12 * labelSide
                let my = (from.y + to.y) / 2 + ux * 12 * labelSide
                let txt = Text(label).font(.system(size: 13).monospacedDigit()).foregroundColor(sc)
                ctx.draw(txt, at: CGPoint(x: mx, y: my), anchor: .center)
            }

        case .chip(let spec, let label, let sub, let color):
            let sc = color ?? fg
            let rect = CGRect(x: spec.x - spec.w / 2, y: spec.y - spec.h / 2, width: spec.w, height: spec.h)
            let boxPath = Path(roundedRect: rect, cornerRadius: 3)
            ctx.fill(boxPath, with: .color(bg))
            ctx.stroke(boxPath, with: .color(sc), style: baseStroke)

            func drawPins(_ names: [String], side: SchematicLabelSide) {
                for (i, name) in names.enumerated() where !name.isEmpty {
                    let o = (CGFloat(i) - CGFloat(names.count - 1) / 2.0) * spec.pitch
                    let horizontal = (side == .left || side == .right)
                    let sx: CGFloat = spec.x + (side == .left ? -spec.w / 2 : (side == .right ? spec.w / 2 : o))
                    let sy: CGFloat = spec.y + (side == .top ? -spec.h / 2 : (side == .bottom ? spec.h / 2 : o))
                    let dx: CGFloat = side == .left ? -14 : (side == .right ? 14 : 0)
                    let dy: CGFloat = side == .top ? -14 : (side == .bottom ? 14 : 0)
                    var pp = Path()
                    pp.move(to: CGPoint(x: sx, y: sy)); pp.addLine(to: CGPoint(x: sx + dx, y: sy + dy))
                    ctx.stroke(pp, with: .color(sc), style: baseStroke)

                    let tx = horizontal ? sx - (dx >= 0 ? 6 : -6) : sx
                    let ty = horizontal ? sy : sy - (dy >= 0 ? 8 : -8)
                    let anchor: UnitPoint = side == .left ? .leading : (side == .right ? .trailing : .center)
                    let txt = Text(name).font(.system(size: 11.5).monospacedDigit()).foregroundColor(muted)
                    ctx.draw(txt, at: CGPoint(x: tx, y: ty), anchor: anchor)
                }
            }
            drawPins(spec.left, side: .left)
            drawPins(spec.right, side: .right)
            drawPins(spec.top, side: .top)
            drawPins(spec.bottom, side: .bottom)

            if let label {
                let txt = Text(label).font(.system(size: 13, weight: .semibold)).foregroundColor(fg)
                ctx.draw(txt, at: CGPoint(x: spec.x, y: spec.y + (sub != nil ? -7 : 0)), anchor: .center)
            }
            if let sub {
                let txt = Text(sub).font(.system(size: 12)).foregroundColor(muted)
                ctx.draw(txt, at: CGPoint(x: spec.x, y: spec.y + 8), anchor: .center)
            }

        case .label(let x, let y, let text, let anchor, let size, let color, let bold, let mutedFlag):
            let fillColor = color ?? (mutedFlag ? muted : fg)
            let unitAnchor: UnitPoint = anchor == .start ? .leading : (anchor == .end ? .trailing : .center)
            let txt = Text(text).font(.system(size: max(12, size), weight: bold ? .semibold : .regular).monospacedDigit()).foregroundColor(fillColor)
            ctx.draw(txt, at: CGPoint(x: x, y: y - 4), anchor: unitAnchor)

        case .box(let x, let y, let w, let h, let cornerRadius, let fill, let stroke, let lineWidth, let dashed):
            let path = Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: cornerRadius)
            if let fill {
                ctx.fill(path, with: .color(fill))
            }
            if let stroke {
                ctx.stroke(path, with: .color(stroke), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round, dash: dashed ? [5, 4] : []))
            }

        case .circleShape(let x, let y, let r, let fill, let stroke, let lineWidth):
            let path = Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
            if let fill {
                ctx.fill(path, with: .color(fill))
            }
            if let stroke {
                ctx.stroke(path, with: .color(stroke), style: StrokeStyle(lineWidth: lineWidth))
            }

        case .customPath(let path, let fill, let stroke, let lineWidth, let dashed):
            if let fill {
                ctx.fill(path, with: .color(fill))
            }
            if let stroke {
                ctx.stroke(path, with: .color(stroke), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round, dash: dashed ? [5, 4] : []))
            }
        }
    }

    private func drawPart(
        in ctx: inout GraphicsContext,
        x: CGFloat,
        y: CGFloat,
        rot: SchematicRot,
        ext: CGFloat,
        flip: Bool = false,
        label: String?,
        value: String?,
        labelSide: SchematicLabelSide?,
        color: Color?,
        dim: Bool,
        fg: Color,
        muted: Color,
        overlay: ((inout GraphicsContext) -> Void)? = nil,
        body: (inout GraphicsContext, Color) -> Void
    ) {
        let strokeC = color ?? fg
        ctx.drawLayer { layer in
            if dim { layer.opacity = 0.35 }
            layer.translateBy(x: x, y: y)

            // Draw rotated/flipped geometry
            layer.drawLayer { geom in
                geom.rotate(by: Angle(radians: Double(rot.radians)))
                if flip {
                    geom.scaleBy(x: 1, y: -1)
                }
                body(&geom, strokeC)
            }

            if let overlay {
                layer.drawLayer { ov in
                    overlay(&ov)
                }
            }

            // Draw upright labels
            let vertical = (rot == .r90 || rot == .r270)
            let side = labelSide ?? (vertical ? .right : .top)
            let lines = [label, value].compactMap { $0 }.filter { !$0.isEmpty }
            for (i, line) in lines.enumerated() {
                let n = lines.count
                var tx: CGFloat = 0
                var ty: CGFloat = 0
                var anchor: UnitPoint = .center
                if side == .top {
                    ty = -(ext + 12) - CGFloat(n - 1 - i) * 15
                } else if side == .bottom {
                    ty = ext + 12 + CGFloat(i) * 15
                } else {
                    tx = side == .right ? ext + 8 : -(ext + 8)
                    anchor = side == .right ? .leading : .trailing
                    ty = n == 1 ? 0 : (i == 0 ? -7.5 : 7.5)
                }
                let textColor = (i == 0 && n > 1) ? fg : muted
                let txt = Text(line).font(.system(size: 13).monospacedDigit()).foregroundColor(textColor)
                layer.draw(txt, at: CGPoint(x: tx, y: ty), anchor: anchor)
            }
        }
    }

    private func rotPt(_ x: CGFloat, _ y: CGFloat, rot: SchematicRot) -> (CGFloat, CGFloat) {
        switch rot {
        case .r90: return (-y, x)
        case .r180: return (-x, -y)
        case .r270: return (y, -x)
        case .r0: return (x, y)
        }
    }
}
