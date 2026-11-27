import Foundation

/// Small helpers shared by the widgets of the 单片机与通信接口 chapter.
/// Mirrors `ohmwork/src/widgets/mcu/shared.ts`.
enum McuShared {
    /// A repeatable pseudo-random number in [0, 1) for an integer.
    /// Widgets use it instead of random so a render never changes the picture.
    static func hash01(_ i: Int) -> Double {
        var x = (UInt32(truncatingIfNeeded: i) &* 0x9e37_79b1) ^ 0x85eb_ca6b
        x = (x ^ (x >> 15)) &* 0x2c1b_3c6d
        x = (x ^ (x >> 12)) &* 0x297a_2d39
        return Double(x ^ (x >> 15)) / 4_294_967_296.0
    }

    /// Smooth noise in [−1, 1]: random values at the integers of `t`, eased in between.
    /// A different `seed` gives a different curve.
    static func smoothNoise(_ t: Double, seed: Int = 0) -> Double {
        let k = Int(floor(t))
        let f = t - Double(k)
        let u = f * f * (3.0 - 2.0 * f)
        let a = hash01(k + seed * 7919)
        let b = hash01(k + 1 + seed * 7919)
        return (a + (b - a) * u) * 2.0 - 1.0
    }

    /// Parse "48", "0x48" or "4a" as an integer from 0 to `max`; nil when the text is not one.
    static func parseHex(_ text: String, max: Int = 0xff) -> Int? {
        var t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if t.lowercased().hasPrefix("0x") {
            t = String(t.dropFirst(2))
        }
        guard t.count == 1 || t.count == 2,
              t.allSatisfy({ ("0"..."9").contains($0) || ("a"..."f").contains($0) || ("A"..."F").contains($0) }),
              let v = Int(t, radix: 16),
              v <= max else {
            return nil
        }
        return v
    }

    /// 0x41 style, always two uppercase digits.
    static func hex(_ v: Int) -> String {
        String(format: "0x%02X", v)
    }

    /// Binary digits, most significant first, padded to `width`.
    static func bin(_ v: Int, width: Int = 8) -> String {
        let s = String(v, radix: 2)
        if s.count >= width { return s }
        return String(repeating: "0", count: width - s.count) + s
    }
}
