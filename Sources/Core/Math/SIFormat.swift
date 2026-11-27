import Foundation

/// Engineering numbers and SI prefixes ported from `src/lab/format.ts`.
enum SIFormat {
    private static let prefixes: [(Double, String)] = [
        (1e12, "T"),
        (1e9, "G"),
        (1e6, "M"),
        (1e3, "k"),
        (1, ""),
        (1e-3, "m"),
        (1e-6, "μ"),
        (1e-9, "n"),
        (1e-12, "p"),
        (1e-15, "f"),
    ]

    private static let siUnits: Set<String> = [
        "V", "A", "Ω", "F", "H", "W", "Hz", "s", "m", "J", "C", "S", "T", "Wh", "Ah", "bps", "B", "Pa"
    ]

    /// Trim a number to `digits` significant figures without trailing zeros: 4.70 -> "4.7".
    static func sig(_ value: Double, digits: Int = 3) -> String {
        if !value.isFinite {
            if value.isNaN { return "—" }
            return value > 0 ? "∞" : "−∞"
        }
        if value == 0 { return "0" }
        let rounded = roundToSigFigs(value, digits: max(1, digits))
        if rounded == 0 { return "0" }
        let absVal = abs(rounded)
        let str: String
        if absVal >= 1e15 || (absVal > 0 && absVal < 1e-6) {
            let fmt = String(format: "%.\(max(0, digits - 1))e", rounded)
            str = fmt
        } else {
            // Compute decimal places needed for `digits` significant figures
            let mag = Int(floor(log10(absVal)))
            let decimals = max(0, digits - 1 - mag)
            let formatted = String(format: "%.\(decimals)f", rounded)
            if formatted.contains(".") {
                str = formatted
                    .replacingOccurrences(of: #"0+$"#, with: "", options: .regularExpression)
                    .replacingOccurrences(of: #"\.$"#, with: "", options: .regularExpression)
            } else {
                str = formatted
            }
        }
        return str.replacingOccurrences(of: "-", with: "−")
    }

    private static func roundToSigFigs(_ value: Double, digits: Int) -> Double {
        if value == 0 || !value.isFinite { return value }
        let d = ceil(log10(abs(value)))
        let power = Double(digits) - d
        let magnitude = pow(10.0, power)
        let shifted = (value * magnitude).rounded()
        return shifted / magnitude
    }

    /// Engineering notation with an SI prefix: `formatSI(0.0047, "A")` -> `"4.7 mA"`.
    static func formatSI(_ value: Double, unit: String = "", digits: Int = 3) -> String {
        if !value.isFinite {
            let s = sig(value, digits: digits)
            return unit.isEmpty ? s : "\(s) \(unit)"
        }
        let absVal = abs(value)
        if absVal < 1e-16 {
            return unit.isEmpty ? "0" : "0 \(unit)"
        }
        let match = prefixes.first { absVal >= $0.0 * 0.9995 } ?? prefixes.last!
        let scaled = sig(value / match.0, digits: digits)
        let suffix = "\(match.1)\(unit)"
        return suffix.isEmpty ? scaled : "\(scaled) \(suffix)"
    }

    /// Fixed decimals with a real minus sign: `fixed(-1.5, 2)` -> `"−1.50"`.
    static func fixed(_ value: Double, decimals: Int = 2) -> String {
        if !value.isFinite { return sig(value) }
        let s = String(format: "%.\(decimals)f", value)
        return s.replacingOccurrences(of: "-", with: "−")
    }

    /// Percent from a 0...1 fraction: `percent(0.256)` -> `"26%"`, `percent(0.256, 1)` -> `"25.6%"`.
    static func percent(_ fraction: Double, decimals: Int = 0) -> String {
        "\(fixed(fraction * 100.0, decimals: decimals))%"
    }

    /// Format value + unit matching `Lab.tsx`'s `formatValue`.
    static func formatValue(_ value: Double, unit: String? = nil, digits: Int = 3) -> String {
        guard let unit, !unit.isEmpty else { return sig(value, digits: digits) }
        if siUnits.contains(unit) {
            return formatSI(value, unit: unit, digits: digits)
        }
        if unit == "%" || unit == "°" || unit == "×" {
            return "\(sig(value, digits: digits))\(unit)"
        }
        return "\(sig(value, digits: digits)) \(unit)"
    }

    /// Compact tick label: `1k`, `2.2M`, `0.5`, `4.7m`.
    static func tickLabel(_ v: Double) -> String {
        let a = abs(v)
        if a == 0 { return "0" }
        if a >= 1e9 { return "\(sig(v / 1e9))G" }
        if a >= 1e6 { return "\(sig(v / 1e6))M" }
        if a >= 1e3 { return "\(sig(v / 1e3))k" }
        if a >= 0.01 { return sig(v) }
        if a >= 1e-6 * 0.9995 {
            return a >= 1e-3 * 0.9995 ? "\(sig(v * 1e3))m" : "\(sig(v * 1e6))μ"
        }
        if a >= 1e-9 * 0.9995 { return "\(sig(v * 1e9))n" }
        return "\(sig(v * 1e12))p"
    }

    /// Parse `"4.7k"`, `"100n"`, `"2M2"`, `"4k7"`, `"330"`, `"0.1u"` into a Double (returns `.nan` on invalid).
    static func parseSI(_ text: String) -> Double {
        var t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        t = t.replacingOccurrences(of: "−", with: "-")
        t = t.replacingOccurrences(of: #"[Ω\s]|ohm|Hz$|[FHVAWs]$"#, with: "", options: [.regularExpression, .caseInsensitive])

        let map: [Character: Double] = [
            "T": 1e12, "G": 1e9, "M": 1e6, "k": 1e3, "K": 1e3,
            "R": 1, "m": 1e-3, "u": 1e-6, "μ": 1e-6, "µ": 1e-6,
            "n": 1e-9, "p": 1e-12, "f": 1e-15
        ]

        // Infix "4k7" style
        if let match = t.range(of: #"^(\d+)([TGMkKRmuμµnpf])(\d+)$"#, options: .regularExpression) {
            let sub = String(t[match])
            if let prefixIdx = sub.firstIndex(where: { map[$0] != nil }) {
                let left = String(sub[..<prefixIdx])
                let prefixChar = sub[prefixIdx]
                let right = String(sub[sub.index(after: prefixIdx)...])
                if let val = Double("\(left).\(right)"), let mult = map[prefixChar] {
                    return val * mult
                }
            }
        }

        // Standard "-12.3e4k" style
        let regex = try? NSRegularExpression(pattern: #"^(-?\d*\.?\d+(?:e-?\d+)?)([TGMkKRmuμµnpf]?)$"#, options: [.caseInsensitive])
        let ns = t as NSString
        if let res = regex?.firstMatch(in: t, range: NSRange(location: 0, length: ns.length)) {
            let numStr = ns.substring(with: res.range(at: 1))
            let unitStr = ns.substring(with: res.range(at: 2))
            guard let num = Double(numStr) else { return .nan }
            if unitStr.isEmpty { return num }
            if let ch = unitStr.first {
                // Distinguish 'M' (mega) vs 'm' (milli) carefully
                if let mult = map[ch] {
                    return num * mult
                }
                if let mult = map[Character(unitStr.lowercased())] {
                    return num * mult
                }
            }
        }

        return .nan
    }

    /// TeX helper for SI formatting inside LaTeX formulas: `tex.si(v, "V")`.
    static func texSI(_ value: Double, unit: String = "", digits: Int = 3) -> String {
        let formatted = formatSI(value, unit: unit, digits: digits)
        return formatted
            .replacingOccurrences(of: "Ω", with: #"\Omega"#)
            .replacingOccurrences(of: "μ", with: #"\mu"#)
            .replacingOccurrences(of: " ", with: #"\,"#)
    }
}
