import SwiftUI

enum TimingLevel: Hashable {
    case low
    case high
    case z
    case x
}

struct TimingSignal {
    let label: String
    let values: [TimingLevel]
    var color: Color? = nil
}

struct TimingSpan {
    let from: Int
    let to: Int
    let label: String
    var highlight: Bool = false
}

struct TimingMark {
    let at: Double
    var label: String? = nil
    var color: Color? = nil
}

/// Digital timing diagram matching `src/lab/Timing.tsx`.
struct LabTimingView: View {
    let signals: [TimingSignal]
    var spans: [TimingSpan] = []
    var marks: [TimingMark] = []
    var cursor: Double? = nil
    var minSlot: CGFloat = 18

    private let rowH: CGFloat = 38
    private let headH: CGFloat = 24
    private let labelW: CGFloat = 54
    private let padR: CGFloat = 10

    var body: some View {
        let n = max(1, signals.map(\.values.count).max() ?? 1)
        let head: CGFloat = spans.isEmpty ? 6 : headH
        let foot: CGFloat = marks.contains(where: { $0.label != nil }) ? 20 : 6
        let rowsBottom = head + CGFloat(signals.count) * rowH
        let totalH = rowsBottom + foot

        GeometryReader { geo in
            let availW = max(200, geo.size.width)
            let slot = max(minSlot, (availW - labelW - padR) / CGFloat(n))
            let totalW = ceil(labelW + CGFloat(n) * slot + padR)

            ScrollView(.horizontal, showsIndicators: totalW > availW + 2) {
                Canvas { ctx, _ in
                    func xOf(_ i: Double) -> CGFloat { labelW + CGFloat(i) * slot }

                    // Spans
                    for sp in spans {
                        let x0 = xOf(Double(sp.from))
                        let x1 = xOf(Double(sp.to))
                        if sp.highlight {
                            ctx.fill(
                                Path(CGRect(x: x0, y: head, width: x1 - x0, height: CGFloat(signals.count) * rowH)),
                                with: .color(LabTheme.primary.opacity(0.08))
                            )
                        }
                        var spLines = Path()
                        spLines.move(to: CGPoint(x: x0, y: 4)); spLines.addLine(to: CGPoint(x: x0, y: rowsBottom))
                        spLines.move(to: CGPoint(x: x1, y: 4)); spLines.addLine(to: CGPoint(x: x1, y: rowsBottom))
                        ctx.stroke(spLines, with: .color(LabTheme.border), lineWidth: 1)

                        let lbl = Text(sp.label).font(.system(size: 11)).foregroundColor(LabTheme.mutedForeground)
                        ctx.draw(lbl, at: CGPoint(x: (x0 + x1) / 2, y: 12), anchor: .center)
                    }

                    // Signals
                    for (row, sig) in signals.enumerated() {
                        let top = head + CGFloat(row) * rowH
                        let yHi = top + 8
                        let yLo = top + rowH - 8
                        let yMid = (yHi + yLo) / 2
                        let col = sig.color ?? LabTheme.Trace.voltage

                        let lbl = Text(sig.label).font(.system(size: 12, weight: .medium).monospacedDigit()).foregroundColor(LabTheme.foreground)
                        ctx.draw(lbl, at: CGPoint(x: labelW - 8, y: yMid), anchor: .trailing)

                        var baseLine = Path()
                        baseLine.move(to: CGPoint(x: labelW, y: yLo))
                        baseLine.addLine(to: CGPoint(x: totalW - padR, y: yLo))
                        ctx.stroke(baseLine, with: .color(LabTheme.border), lineWidth: 1)

                        var wave = Path()
                        var zPaths = Path()
                        var xPaths = Path()
                        var prevY: CGFloat? = nil

                        for (i, v) in sig.values.enumerated() {
                            let sx = xOf(Double(i))
                            let ex = xOf(Double(i + 1))
                            switch v {
                            case .low, .high:
                                let y = (v == .high) ? yHi : yLo
                                if let py = prevY {
                                    if py != y { wave.addLine(to: CGPoint(x: sx, y: y)) }
                                } else {
                                    wave.move(to: CGPoint(x: sx, y: y))
                                }
                                wave.addLine(to: CGPoint(x: ex, y: y))
                                prevY = y
                            case .z:
                                prevY = nil
                                zPaths.move(to: CGPoint(x: sx, y: yMid))
                                zPaths.addLine(to: CGPoint(x: ex, y: yMid))
                            case .x:
                                prevY = nil
                                xPaths.move(to: CGPoint(x: sx, y: yHi)); xPaths.addLine(to: CGPoint(x: ex, y: yHi))
                                xPaths.move(to: CGPoint(x: sx, y: yLo)); xPaths.addLine(to: CGPoint(x: ex, y: yLo))
                            }
                        }

                        // Background trace (dimmed if cursor exists)
                        ctx.drawLayer { layer in
                            if cursor != nil { layer.opacity = 0.28 }
                            layer.stroke(wave, with: .color(col), style: StrokeStyle(lineWidth: 2, lineJoin: .round))
                            layer.stroke(zPaths, with: .color(col), style: StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
                            layer.stroke(xPaths, with: .color(col.opacity(0.6)), lineWidth: 1.5)
                        }

                        if let cursor {
                            let cx = xOf(max(0, min(Double(n), cursor)))
                            ctx.drawLayer { layer in
                                layer.clip(to: Path(CGRect(x: 0, y: 0, width: cx, height: totalH)))
                                layer.stroke(wave, with: .color(col), style: StrokeStyle(lineWidth: 2, lineJoin: .round))
                                layer.stroke(zPaths, with: .color(col), style: StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
                                layer.stroke(xPaths, with: .color(col.opacity(0.6)), lineWidth: 1.5)
                            }
                        }
                    }

                    // Marks
                    for mk in marks {
                        let mx = xOf(mk.at)
                        let col = mk.color ?? LabTheme.faintForeground
                        var mp = Path()
                        mp.move(to: CGPoint(x: mx, y: head)); mp.addLine(to: CGPoint(x: mx, y: rowsBottom))
                        ctx.stroke(mp, with: .color(col), style: StrokeStyle(lineWidth: 1.25, dash: [3, 3]))
                        if let lbl = mk.label {
                            let txt = Text(lbl).font(.system(size: 11)).foregroundColor(col)
                            ctx.draw(txt, at: CGPoint(x: mx, y: rowsBottom + 11), anchor: .center)
                        }
                    }

                    // Cursor line
                    if let cursor, cursor >= 0, cursor <= Double(n) {
                        let cx = xOf(cursor)
                        var cp = Path()
                        cp.move(to: CGPoint(x: cx, y: head - 2)); cp.addLine(to: CGPoint(x: cx, y: rowsBottom + 2))
                        ctx.stroke(cp, with: .color(LabTheme.foreground), lineWidth: 1.5)
                    }
                }
                .frame(width: totalW, height: totalH)
            }
        }
        .frame(height: totalH)
    }
}
