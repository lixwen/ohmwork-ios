import SwiftUI

/// Small drawing and deterministic-randomness helpers shared by the widgets of the 读懂原理图 chapter.
/// Mirrors `ohmwork/src/widgets/schematics/kit.tsx`.
enum SchematicsKit {
    enum FlagSide {
        case left, right
    }

    /// A net label drawn as a flag (the "global label" of KiCad / 立创 EDA). The
    /// wire attaches at `(x, y)`; the flag is 40 long and 16 tall and points back at
    /// that point. `side` says where the flag body goes: `.right` spans `x ... x+40`,
    /// `.left` spans `x-40 ... x`. Names up to four capitals fit.
    static func netFlag(
        x: CGFloat,
        y: CGFloat,
        name: String,
        side: FlagSide = .right,
        color: Color? = nil
    ) -> [SchematicElement] {
        let s: CGFloat = side == .right ? 1 : -1
        var p = Path()
        p.move(to: CGPoint(x: x, y: y))
        p.addLine(to: CGPoint(x: x + 6 * s, y: y - 8))
        p.addLine(to: CGPoint(x: x + 40 * s, y: y - 8))
        p.addLine(to: CGPoint(x: x + 40 * s, y: y + 8))
        p.addLine(to: CGPoint(x: x + 6 * s, y: y + 8))
        p.closeSubpath()
        return [
            .customPath(
                path: p,
                fill: LabTheme.background,
                stroke: color ?? LabTheme.foreground,
                lineWidth: 1.4
            ),
            .label(
                x: x + 23 * s,
                y: y + 4.5,
                text: name,
                anchor: .middle,
                size: 12,
                color: color
            ),
        ]
    }

    /// The "no connect" cross on a pin end: this pin is left open on purpose.
    static func noConnect(x: CGFloat, y: CGFloat, color: Color? = nil) -> SchematicElement {
        var p = Path()
        p.move(to: CGPoint(x: x - 4, y: y - 4))
        p.addLine(to: CGPoint(x: x + 4, y: y + 4))
        p.move(to: CGPoint(x: x + 4, y: y - 4))
        p.addLine(to: CGPoint(x: x - 4, y: y + 4))
        return .customPath(path: p, stroke: color ?? LabTheme.foreground, lineWidth: 1.5)
    }

    /// A repeatable pseudo-random generator (mulberry32). Same seed, same sequence, so renders never change the picture.
    static func seeded(_ seed: Int) -> () -> Double {
        var a = UInt32(bitPattern: Int32(truncatingIfNeeded: seed))
        return {
            a = a &+ 0x6d2b_79f5
            var t = (a ^ (a >> 15)) &* (1 | a)
            t = (t &+ ((t ^ (t >> 7)) &* (61 | t))) ^ t
            return Double(t ^ (t >> 14)) / 4_294_967_296.0
        }
    }

    /// A shuffled copy (Fisher–Yates) driven by a fixed seed.
    static func shuffled<T>(_ items: [T], seed: Int) -> [T] {
        let rand = seeded(seed)
        var out = items
        guard out.count > 1 else { return out }
        for i in stride(from: out.count - 1, through: 1, by: -1) {
            let j = Int(floor(rand() * Double(i + 1)))
            out.swapAt(i, j)
        }
        return out
    }
}
