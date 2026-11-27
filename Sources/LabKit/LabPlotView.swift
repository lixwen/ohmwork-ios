import SwiftUI

struct PlotAxis {
    var min: Double
    var max: Double
    var label: String? = nil
    var log: Bool = false
    var ticks: [Double]? = nil
    var format: ((Double) -> String)? = nil

    func norm(_ v: Double) -> Double {
        if log {
            guard min > 0, max > min, v > 0 else { return 0 }
            return Foundation.log(v / min) / Foundation.log(max / min)
        }
        let span = max - min
        return span == 0 ? 0 : (v - min) / span
    }

    func denorm(_ n: Double) -> Double {
        if log {
            return min * pow(max / min, n)
        }
        return min + (max - min) * n
    }
}

struct PlotSeries {
    var fn: ((Double) -> Double)? = nil
    var points: [(Double, Double)]? = nil
    var label: String? = nil
    var color: Color? = nil
    var dashed: Bool = false
    var width: CGFloat = 2.0
    var step: Bool = false
    var area: Bool = false

    func value(at x: Double) -> Double {
        if let fn { return fn(x) }
        guard let p = points, !p.isEmpty else { return .nan }
        if x <= p[0].0 { return p[0].1 }
        if x >= p[p.count - 1].0 { return p[p.count - 1].1 }
        var lo = 0
        var hi = p.count - 1
        while hi - lo > 1 {
            let mid = (lo + hi) >> 1
            if p[mid].0 <= x { lo = mid } else { hi = mid }
        }
        if step { return p[lo].1 }
        let denom = p[hi].0 - p[lo].0
        let t = denom == 0 ? 0 : (x - p[lo].0) / denom
        return p[lo].1 + (p[hi].1 - p[lo].1) * t
    }
}

struct PlotMarker {
    var x: Double
    var y: Double
    var label: String? = nil
    var color: Color? = nil
}

struct PlotRefLine {
    var x: Double? = nil
    var y: Double? = nil
    var label: String? = nil
    var color: Color? = nil
}

/// Native scientific curve / waveform plot matching `src/lab/Plot.tsx`, with finger scrubbing.
struct LabPlotView: View {
    let x: PlotAxis
    let y: PlotAxis
    let series: [PlotSeries]
    var markers: [PlotMarker] = []
    var lines: [PlotRefLine] = []
    var height: CGFloat = 210
    var samples: Int = 200
    var hoverEnabled: Bool = true

    @State private var hoverNorm: Double? = nil

    var body: some View {
        let fx = x.format ?? SIFormat.tickLabel
        let fy = y.format ?? SIFormat.tickLabel
        let hx = hoverNorm.map { x.denorm($0) }
        let named = series.enumerated().filter { $0.element.label != nil }

        VStack(alignment: .leading, spacing: 6) {
            if !named.isEmpty || hx != nil {
                HStack(spacing: 12) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(named, id: \.offset) { idx, s in
                                let col = s.color ?? LabTheme.Trace.seriesColors[idx % LabTheme.Trace.seriesColors.count]
                                HStack(spacing: 5) {
                                    Rectangle()
                                        .fill(col)
                                        .frame(width: 14, height: 2.5)
                                    Text(s.label ?? "")
                                        .font(.caption)
                                        .foregroundStyle(LabTheme.mutedForeground)
                                    if let hx {
                                        Text(fy(s.value(at: hx)))
                                            .font(.caption.monospacedDigit().weight(.medium))
                                            .foregroundStyle(LabTheme.foreground)
                                    }
                                }
                            }
                        }
                    }
                    if let hx {
                        Spacer(minLength: 4)
                        let xName = x.label?.replacingOccurrences(of: #"\s*[（(].*$"#, with: "", options: .regularExpression) ?? "x"
                        Text("\(xName) \(fx(hx))")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(LabTheme.mutedForeground)
                    }
                }
            }

            GeometryReader { geo in
                let w = max(100, geo.size.width)
                let h = height
                let mLeft: CGFloat = 46
                let mRight: CGFloat = 14
                let mTop: CGFloat = y.label != nil ? 22 : 10
                let mBottom: CGFloat = x.label != nil ? 38 : 22
                let pw = max(40, w - mLeft - mRight)
                let ph = max(40, h - mTop - mBottom)

                let sx: (Double) -> CGFloat = { v in mLeft + CGFloat(x.norm(v)) * pw }
                let sy: (Double) -> CGFloat = { v in mTop + (1.0 - CGFloat(y.norm(v))) * ph }

                Canvas { ctx, size in
                    let xTicks = (x.ticks ?? (x.log ? logTicks(x.min, x.max) : linearTicks(x.min, x.max, target: w < 360 ? 4 : 6)))
                        .filter { $0 >= x.min - 1e-9 && $0 <= x.max + 1e-9 }
                    let yTicks = (y.ticks ?? (y.log ? logTicks(y.min, y.max) : linearTicks(y.min, y.max, target: h < 180 ? 3 : 5)))
                        .filter { $0 >= y.min - 1e-9 && $0 <= y.max + 1e-9 }

                    // Grid lines
                    var grid = Path()
                    for v in xTicks {
                        let px = sx(v)
                        grid.move(to: CGPoint(x: px, y: mTop))
                        grid.addLine(to: CGPoint(x: px, y: mTop + ph))
                    }
                    for v in yTicks {
                        let py = sy(v)
                        grid.move(to: CGPoint(x: mLeft, y: py))
                        grid.addLine(to: CGPoint(x: mLeft + pw, y: py))
                    }
                    ctx.stroke(grid, with: .color(LabTheme.border), lineWidth: 1)

                    // Zero axis highlight
                    if !y.log && y.min < 0 && y.max > 0 {
                        var zero = Path()
                        let zy = sy(0)
                        zero.move(to: CGPoint(x: mLeft, y: zy))
                        zero.addLine(to: CGPoint(x: mLeft + pw, y: zy))
                        ctx.stroke(zero, with: .color(LabTheme.inputBorder), lineWidth: 1)
                    }

                    // Plot frame
                    ctx.stroke(
                        Path(CGRect(x: mLeft, y: mTop, width: pw, height: ph)),
                        with: .color(LabTheme.inputBorder),
                        lineWidth: 1
                    )

                    // Tick labels
                    for v in xTicks {
                        let t = Text(fx(v)).font(.system(size: 11).monospacedDigit()).foregroundColor(LabTheme.faintForeground)
                        ctx.draw(t, at: CGPoint(x: sx(v), y: mTop + ph + 10), anchor: .center)
                    }
                    for v in yTicks {
                        let t = Text(fy(v)).font(.system(size: 11).monospacedDigit()).foregroundColor(LabTheme.faintForeground)
                        ctx.draw(t, at: CGPoint(x: mLeft - 6, y: sy(v)), anchor: .trailing)
                    }
                    if let xl = x.label {
                        let t = Text(xl).font(.system(size: 11)).foregroundColor(LabTheme.faintForeground)
                        ctx.draw(t, at: CGPoint(x: mLeft + pw / 2, y: h - 7), anchor: .center)
                    }
                    if let yl = y.label {
                        let t = Text(yl).font(.system(size: 11)).foregroundColor(LabTheme.faintForeground)
                        ctx.draw(t, at: CGPoint(x: 4, y: 10), anchor: .leading)
                    }

                    // Clipped data layer
                    ctx.drawLayer { clipped in
                        clipped.clip(to: Path(CGRect(x: mLeft, y: mTop, width: pw, height: ph)))

                        // Reference lines
                        for line in lines {
                            let col = line.color ?? LabTheme.faintForeground
                            var rp = Path()
                            if let lx = line.x {
                                let px = sx(lx)
                                rp.move(to: CGPoint(x: px, y: mTop))
                                rp.addLine(to: CGPoint(x: px, y: mTop + ph))
                                clipped.stroke(rp, with: .color(col), style: StrokeStyle(lineWidth: 1.25, dash: [4, 4]))
                                if let lbl = line.label {
                                    let onRight = px + 60 < mLeft + pw
                                    let txt = Text(lbl).font(.system(size: 11)).foregroundColor(col)
                                    clipped.draw(txt, at: CGPoint(x: px + (onRight ? 5 : -5), y: mTop + 11), anchor: onRight ? .leading : .trailing)
                                }
                            } else if let ly = line.y {
                                let py = sy(ly)
                                rp.move(to: CGPoint(x: mLeft, y: py))
                                rp.addLine(to: CGPoint(x: mLeft + pw, y: py))
                                clipped.stroke(rp, with: .color(col), style: StrokeStyle(lineWidth: 1.25, dash: [4, 4]))
                                if let lbl = line.label {
                                    let above = py > mTop + 18
                                    let txt = Text(lbl).font(.system(size: 11)).foregroundColor(col)
                                    clipped.draw(txt, at: CGPoint(x: mLeft + pw - 6, y: py + (above ? -9 : 9)), anchor: .trailing)
                                }
                            }
                        }

                        // Series paths
                        for (idx, s) in series.enumerated() {
                            let col = s.color ?? LabTheme.Trace.seriesColors[idx % LabTheme.Trace.seriesColors.count]
                            let pts: [(Double, Double)]
                            if let fn = s.fn {
                                pts = (0..<samples).map { k in
                                    let xv = x.denorm(Double(k) / Double(max(1, samples - 1)))
                                    return (xv, fn(xv))
                                }
                            } else {
                                pts = s.points ?? []
                            }

                            var path = Path()
                            var penDown = false
                            var firstX: CGFloat? = nil
                            var lastX: CGFloat? = nil

                            for (xv, yv) in pts {
                                guard xv.isFinite, yv.isFinite, !(x.log && xv <= 0) else {
                                    penDown = false
                                    continue
                                }
                                let px = sx(xv)
                                let yn = (y.log && yv <= 0) ? -0.5 : min(1.5, max(-0.5, y.norm(yv)))
                                let py = mTop + (1.0 - CGFloat(yn)) * ph
                                if !penDown {
                                    path.move(to: CGPoint(x: px, y: py))
                                    if firstX == nil { firstX = px }
                                } else if s.step {
                                    if let curr = path.currentPoint {
                                        path.addLine(to: CGPoint(x: px, y: curr.y))
                                    }
                                    path.addLine(to: CGPoint(x: px, y: py))
                                } else {
                                    path.addLine(to: CGPoint(x: px, y: py))
                                }
                                lastX = px
                                penDown = true
                            }

                            if s.area, let fx = firstX, let lx = lastX, !path.isEmpty {
                                let baseY = sy(min(y.max, max(y.min, 0)))
                                var areaPath = path
                                areaPath.addLine(to: CGPoint(x: lx, y: baseY))
                                areaPath.addLine(to: CGPoint(x: fx, y: baseY))
                                areaPath.closeSubpath()
                                clipped.fill(areaPath, with: .color(col.opacity(0.14)))
                            }

                            clipped.stroke(
                                path,
                                with: .color(col),
                                style: StrokeStyle(
                                    lineWidth: s.width,
                                    lineCap: .round,
                                    lineJoin: .round,
                                    dash: s.dashed ? [5, 4] : []
                                )
                            )
                        }

                        // Hover vertical line & dots
                        if let hx {
                            let hpx = sx(hx)
                            var hp = Path()
                            hp.move(to: CGPoint(x: hpx, y: mTop))
                            hp.addLine(to: CGPoint(x: hpx, y: mTop + ph))
                            clipped.stroke(hp, with: .color(LabTheme.faintForeground), lineWidth: 1)

                            for (idx, s) in series.enumerated() {
                                let val = s.value(at: hx)
                                guard val.isFinite else { continue }
                                let col = s.color ?? LabTheme.Trace.seriesColors[idx % LabTheme.Trace.seriesColors.count]
                                let dot = Path(ellipseIn: CGRect(x: hpx - 4, y: sy(val) - 4, width: 8, height: 8))
                                clipped.fill(dot, with: .color(col))
                                clipped.stroke(dot, with: .color(LabTheme.background), lineWidth: 1.5)
                            }
                        }
                    }

                    // Markers (drawn unclipped on boundary)
                    for mk in markers {
                        let px = sx(mk.x)
                        let py = sy(mk.y)
                        guard px >= mLeft - 1, px <= mLeft + pw + 1, py >= mTop - 1, py <= mTop + ph + 1 else { continue }
                        let col = mk.color ?? LabTheme.foreground
                        let dot = Path(ellipseIn: CGRect(x: px - 4.5, y: py - 4.5, width: 9, height: 9))
                        ctx.fill(dot, with: .color(col))
                        ctx.stroke(dot, with: .color(LabTheme.background), lineWidth: 2)
                        if let lbl = mk.label {
                            let toLeft = px > mLeft + pw - 95
                            let lx = px + (toLeft ? -9 : 9)
                            let ly = py + (py < mTop + 20 ? 12 : -10)
                            let txt = Text(lbl).font(.system(size: 11.5, weight: .medium).monospacedDigit()).foregroundColor(LabTheme.foreground)
                            ctx.draw(txt, at: CGPoint(x: lx, y: ly), anchor: toLeft ? .trailing : .leading)
                        }
                    }
                }
                .contentShape(Rectangle())
                .gesture(
                    hoverEnabled
                    ? DragGesture(minimumDistance: 0)
                        .onChanged { val in
                            let n = Double((val.location.x - mLeft) / pw)
                            hoverNorm = (n >= 0 && n <= 1) ? n : nil
                        }
                        .onEnded { _ in
                            hoverNorm = nil
                        }
                    : nil
                )
            }
            .frame(height: height)
        }
    }

    private func linearTicks(_ min: Double, _ max: Double, target: Int) -> [Double] {
        let span = max - min
        guard span > 0 else { return [min] }
        let raw = span / Double(Swift.max(1, target))
        let mag = pow(10.0, floor(log10(raw)))
        let n = raw / mag
        let mult: Double = n > 5 ? 10 : (n > 2 ? 5 : (n > 1 ? 2 : 1))
        let step = mult * mag
        var out: [Double] = []
        let start = Int(ceil(min / step - 1e-9))
        var i = start
        while Double(i) * step <= max + step * 1e-9 && out.count < 30 {
            out.append(Double(i) * step)
            i += 1
        }
        return out
    }

    private func logTicks(_ min: Double, _ max: Double) -> [Double] {
        guard min > 0, max > min else { return [] }
        var out: [Double] = []
        let start = Int(ceil(log10(min) - 1e-9))
        let end = Int(floor(log10(max) + 1e-9))
        if start <= end {
            for e in start...end {
                out.append(pow(10.0, Double(e)))
            }
        }
        return out.count > 7 ? out.enumerated().compactMap { $0.offset % 2 == 0 ? $0.element : nil } : out
    }
}
