import SwiftUI

/// Appearance choice stored on this device.
enum ThemeMode: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return "System"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

/// Colors for the native client. Light values follow the official app
/// screenshots; dark values are the same palette turned down for dark mode.
enum Theme {
    static func dyn(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(uiColor: UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(
                red: CGFloat((hex >> 16) & 0xFF) / 255.0,
                green: CGFloat((hex >> 8) & 0xFF) / 255.0,
                blue: CGFloat(hex & 0xFF) / 255.0,
                alpha: 1.0
            )
        })
    }

    static let bg = dyn(0xF7F8F5, 0x0E100F)
    static let surface = dyn(0xFFFFFF, 0x191C1A)
    static let surfaceAlt = dyn(0xEEF1EC, 0x232724)
    static let textPrimary = dyn(0x18211A, 0xF1F4EF)
    static let textSecondary = dyn(0x6C756E, 0x9AA49D)
    static let border = dyn(0xE1E6DF, 0x2E332F)
    static let accent = dyn(0x5FA544, 0x77BE58)
    static let accentSoft = dyn(0xE7F4DD, 0x1E2B19)
    static let userBubble = dyn(0xFFFFFF, 0x202422)
    static let userBubbleBorder = dyn(0xCFD9CC, 0x39413A)
    static let codeBg = dyn(0x1E211F, 0x121513)
    static let codeHeader = dyn(0x2A2E2B, 0x1D211E)
    static let codeText = dyn(0xE8ECE6, 0xE3E8E0)
    static let danger = dyn(0xB3261E, 0xF2B8B5)
    static let dangerBg = dyn(0xFCEDEC, 0x3A1E1C)

    // Fixed brand colors (same in light and dark).
    static let brandGlyph = Color(red: 0x3D / 255.0, green: 0x5B / 255.0, blue: 0x34 / 255.0)
    static let brandTile = Color(red: 0xEA / 255.0, green: 0xF6 / 255.0, blue: 0xE0 / 255.0)
    static let mascotBody = Color(red: 0x6D / 255.0, green: 0xB2 / 255.0, blue: 0x4E / 255.0)
    static let mascotLight = Color(red: 0x86 / 255.0, green: 0xC4 / 255.0, blue: 0x66 / 255.0)
    static let mascotDark = Color(red: 0x3D / 255.0, green: 0x5B / 255.0, blue: 0x34 / 255.0)
    static let barbell = Color(red: 0x2B / 255.0, green: 0x2E / 255.0, blue: 0x2B / 255.0)
}
