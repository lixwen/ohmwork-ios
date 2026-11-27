import SwiftUI
import UIKit

/// Semantic and categorical color system ported faithfully from Ohmwork (`jim-theme.css` + `lab/colors.ts`).
/// Supports both light and dark modes with high legibility.
enum LabTheme {
    // MARK: - Dynamic Color Helper
    private static func dynamic(light: UInt32, dark: UInt32) -> Color {
        Color(uiColor: UIColor { trait in
            let hex = trait.userInterfaceStyle == .dark ? dark : light
            let r = CGFloat((hex >> 16) & 0xFF) / 255.0
            let g = CGFloat((hex >> 8) & 0xFF) / 255.0
            let b = CGFloat(hex & 0xFF) / 255.0
            return UIColor(red: r, green: g, blue: b, alpha: 1.0)
        })
    }

    // MARK: - Surfaces
    static let background = dynamic(light: 0xFFFFFF, dark: 0x191919)
    static let sunken = dynamic(light: 0xF7F7F7, dark: 0x202020)
    static let muted = dynamic(light: 0xF0F0F0, dark: 0x2A2A2A)
    static let card = background

    // MARK: - Text
    static let foreground = dynamic(light: 0x1A1A1A, dark: 0xECECEC)
    static let mutedForeground = dynamic(light: 0x5C5C5C, dark: 0xA6A6A6)
    static let faintForeground = dynamic(light: 0x6B6B6B, dark: 0x8F8F8F)

    // MARK: - Hairlines & Controls
    static let border = dynamic(light: 0xE8E8E8, dark: 0x2E2E2E)
    static let inputBorder = dynamic(light: 0xD4D4D4, dark: 0x3D3D3D)
    static let primary = dynamic(light: 0x1A1A1A, dark: 0xECECEC)
    static let primaryForeground = dynamic(light: 0xFFFFFF, dark: 0x191919)

    // MARK: - Status
    static let destructive = dynamic(light: 0xCF222E, dark: 0xFF6B61)
    static let success = dynamic(light: 0x1A7F37, dark: 0x4CC26B)
    static let warning = dynamic(light: 0x8A5C00, dark: 0xE0A83A)
    static let info = dynamic(light: 0x0969DA, dark: 0x5AA2FF)

    // MARK: - Categorical Data Colors (`src/lab/colors.ts`)
    static let catGray = dynamic(light: 0x5F6168, dark: 0xB4B6BC)
    static let catRed = dynamic(light: 0xC8302F, dark: 0xFF9590)
    static let catOrange = dynamic(light: 0xAD4600, dark: 0xFFA25C)
    static let catAmber = dynamic(light: 0x915A00, dark: 0xFFCB47)
    static let catGreen = dynamic(light: 0x1D7A4F, dark: 0x5ED59A)
    static let catTeal = dynamic(light: 0x00796A, dark: 0x3CD3BA)
    static let catBlue = dynamic(light: 0x1F6CC0, dark: 0x7DB9FF)
    static let catPurple = dynamic(light: 0x7A45AE, dark: 0xC9A2F5)
    static let catPink = dynamic(light: 0xB42F7E, dark: 0xFF8FCB)

    /// Semantic trace colors used across all schematics, plots, and timing diagrams.
    enum Trace {
        static let voltage = LabTheme.catOrange
        static let current = LabTheme.catBlue
        static let power = LabTheme.catRed
        static let second = LabTheme.catPurple
        static let third = LabTheme.catTeal
        static let fourth = LabTheme.catPink
        static let good = LabTheme.catGreen
        static let ref = LabTheme.faintForeground

        static let seriesColors: [Color] = [
            current, voltage, second, third, fourth, good, power
        ]
    }

    /// Physical LED & lamp glow colors.
    enum Glow: String, CaseIterable, Hashable {
        case red, green, blue, amber, orange, white

        var color: Color {
            switch self {
            case .red: return LabTheme.catRed
            case .green: return LabTheme.catGreen
            case .blue: return LabTheme.catBlue
            case .amber: return LabTheme.catAmber
            case .orange: return LabTheme.catOrange
            case .white: return LabTheme.foreground
            }
        }
    }

    // MARK: - Layout Tokens
    static let cornerRadius: CGFloat = 10
    static let innerRadius: CGFloat = 7
    static let cardPadding: CGFloat = 14
    static let pagePadding: CGFloat = 16
}

extension Color {
    init(hex: UInt32, alpha: Double = 1.0) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0,
            opacity: alpha
        )
    }
}
