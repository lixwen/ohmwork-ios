import Foundation

/// A first-order model of one lithium-ion cell, shared by `BatteryLab` and
/// `ChargeLab`: an open-circuit voltage that depends on the state of charge,
/// behind a series resistance.
/// Mirrors `ohmwork/src/widgets/power/battery-model.ts`.
enum BatteryModel {
    /// Typical resting voltage of an NMC / LCO cell against state of charge (0–1).
    private static let ocvTable: [(Double, Double)] = [
        (0.0, 3.0),
        (0.02, 3.25),
        (0.05, 3.4),
        (0.1, 3.5),
        (0.2, 3.6),
        (0.3, 3.67),
        (0.4, 3.72),
        (0.5, 3.77),
        (0.6, 3.83),
        (0.7, 3.9),
        (0.8, 3.97),
        (0.9, 4.06),
        (1.0, 4.2),
    ]

    /// Full-charge voltage and the voltage at which discharge must stop.
    static let vFull: Double = 4.2
    static let vCutoff: Double = 3.0

    /// Open-circuit voltage at a state of charge between 0 (empty) and 1 (full).
    static func openCircuitVoltage(_ soc: Double) -> Double {
        let s = min(1.0, max(0.0, soc))
        for i in 1..<ocvTable.count {
            let (s1, v1) = ocvTable[i]
            if s <= s1 {
                let (s0, v0) = ocvTable[i - 1]
                return v0 + ((v1 - v0) * (s - s0)) / (s1 - s0)
            }
        }
        return vFull
    }

    /// "2 小时 17 分钟", "36 分钟": a duration given in hours, the way people say it.
    static func formatHours(_ hours: Double) -> String {
        if !hours.isFinite || hours <= 0 { return "0 分钟" }
        let total = Int((hours * 60.0).rounded())
        if total < 1 { return "不到 1 分钟" }
        let h = total / 60
        let m = total % 60
        if h == 0 { return "\(m) 分钟" }
        return m == 0 ? "\(h) 小时" : "\(h) 小时 \(m) 分钟"
    }
}
