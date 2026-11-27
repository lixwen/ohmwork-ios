import Foundation

/// Repeatable "noise" for the sensor widgets. A seeded generator, run once when
/// initialized, so a widget shows the same jitter on every render.
/// Mirrors `ohmwork/src/widgets/sensors/noise.ts`.
enum SensorNoise {
    /// mulberry32: a tiny seeded generator of uniform numbers in [0, 1).
    static func seededRandom(seed: UInt32) -> () -> Double {
        var a = seed
        return {
            a = a &+ 0x6d2b79f5
            var t = a
            t = (t ^ (t >> 15)) &* (t | 1)
            t ^= t &+ ((t ^ (t >> 7)) &* (t | 61))
            let res = t ^ (t >> 14)
            return Double(res) / 4294967296.0
        }
    }

    /// `count` samples of Gaussian noise with standard deviation 1 (Box-Muller),
    /// clipped to ±3 so a single outlier never leaves a plot. Same seed, same record.
    static func gaussianNoise(seed: UInt32, count n: Int) -> [Double] {
        let rand = seededRandom(seed: seed)
        var out: [Double] = []
        out.reserveCapacity(n)
        for _ in 0..<n {
            let u1 = max(rand(), 1e-12)
            let u2 = rand()
            let g = sqrt(-2.0 * log(u1)) * cos(2.0 * .pi * u2)
            out.append(max(-3.0, min(3.0, g)))
        }
        return out
    }

    /// Standard deviation of a record.
    static func stdDev(_ values: [Double]) -> Double {
        guard !values.isEmpty else { return 0 }
        let count = Double(values.count)
        let mean = values.reduce(0.0, +) / count
        let sumSq = values.reduce(0.0) { $0 + ($1 - mean) * ($1 - mean) }
        return sqrt(sumSq / count)
    }
}
