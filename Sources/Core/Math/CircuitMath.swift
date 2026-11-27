import Foundation

/// Numeric and circuit math helpers ported from `src/lab/math.ts` & `src/site/ToolsPage.tsx`.
enum CircuitMath {
    static let tau = Double.pi * 2.0
    static let speedOfLight: Double = 299_792_458.0

    static func clamp(_ v: Double, min lo: Double, max hi: Double) -> Double {
        Swift.min(hi, Swift.max(lo, v))
    }

    static func lerp(_ a: Double, _ b: Double, _ t: Double) -> Double {
        a + (b - a) * t
    }

    static func unlerp(_ a: Double, _ b: Double, _ v: Double) -> Double {
        (v - a) / (b - a)
    }

    static func linspace(_ a: Double, _ b: Double, _ n: Int) -> [Double] {
        guard n > 1 else { return [a] }
        return (0..<n).map { i in a + ((b - a) * Double(i)) / Double(n - 1) }
    }

    static func logspace(_ a: Double, _ b: Double, _ n: Int) -> [Double] {
        linspace(log10(a), log10(b), n).map { pow(10.0, $0) }
    }

    static func dbV(_ ratio: Double) -> Double {
        20.0 * log10(max(ratio, 1e-12))
    }

    static func dbP(_ ratio: Double) -> Double {
        10.0 * log10(max(ratio, 1e-18))
    }

    static func parallel(_ values: Double...) -> Double {
        parallel(values)
    }

    static func parallel(_ values: [Double]) -> Double {
        let g = values.reduce(0.0) { $0 + (1.0 / $1) }
        return g == 0 ? .infinity : 1.0 / g
    }

    enum ESeries: String, Hashable {
        case e12 = "E12"
        case e24 = "E24"
    }

    static let e12Base: [Double] = [1.0, 1.2, 1.5, 1.8, 2.2, 2.7, 3.3, 3.9, 4.7, 5.6, 6.8, 8.2]
    static let e24Base: [Double] = [
        1.0, 1.1, 1.2, 1.3, 1.5, 1.6, 1.8, 2.0, 2.2, 2.4, 2.7, 3.0,
        3.3, 3.6, 3.9, 4.3, 4.7, 5.1, 5.6, 6.2, 6.8, 7.5, 8.2, 9.1
    ]

    static func nearestE(_ value: Double, series: ESeries = .e12) -> Double {
        guard value > 0, value.isFinite else { return 0 }
        let base = series == .e24 ? e24Base : e12Base
        let decade = pow(10.0, floor(log10(value)))
        var best = base[0] * decade
        for d in [decade / 10.0, decade, decade * 10.0] {
            for b in base {
                let c = b * d
                if abs(log(c / value)) < abs(log(best / value)) {
                    best = c
                }
            }
        }
        // Round to 3 sig figs
        let mag = ceil(log10(best))
        let factor = pow(10.0, 3.0 - mag)
        return (best * factor).rounded() / factor
    }

    /// Smallest E24 value not below `value`.
    static func ceilE24(_ value: Double) -> Double {
        var r = nearestE(value, series: .e24)
        for _ in 0..<3 where r < value * 0.9999 {
            r = nearestE(r * 1.06, series: .e24)
        }
        return r
    }

    /// Fixed-step RK4 for ODE dy/dt = f(t, y).
    static func rk4(_ f: (Double, [Double]) -> [Double], t: Double, y: [Double], h: Double) -> [Double] {
        func add(_ a: [Double], _ b: [Double], _ s: Double) -> [Double] {
            zip(a, b).map { $0 + $1 * s }
        }
        let k1 = f(t, y)
        let k2 = f(t + h / 2.0, add(y, k1, h / 2.0))
        let k3 = f(t + h / 2.0, add(y, k2, h / 2.0))
        let k4 = f(t + h, add(y, k3, h))
        return y.indices.map { i in
            y[i] + (h / 6.0) * (k1[i] + 2.0 * k2[i] + 2.0 * k3[i] + k4[i])
        }
    }

    /// Shockley diode current.
    static func diodeCurrent(_ v: Double, is isat: Double = 1e-12, nVt: Double = 0.05) -> Double {
        isat * (exp(clamp(v / nVt, min: -60, max: 60)) - 1.0)
    }

    /// Solve "source behind resistor feeds diode" for operating point (vd, id).
    static func solveDiodeLoop(vs: Double, r: Double, is isat: Double = 1e-12, nVt: Double = 0.05) -> (vd: Double, id: Double) {
        if vs <= 0 {
            return (vs, diodeCurrent(vs, is: isat, nVt: nVt))
        }
        var lo = 0.0
        var hi = vs
        for _ in 0..<60 {
            let mid = (lo + hi) / 2.0
            if (vs - mid) / r > diodeCurrent(mid, is: isat, nVt: nVt) {
                lo = mid
            } else {
                hi = mid
            }
        }
        let vd = (lo + hi) / 2.0
        return (vd, (vs - vd) / r)
    }
}
