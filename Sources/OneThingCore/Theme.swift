import SwiftUI

// HTML CSS pixels map to native macOS layout points.
enum Theme {
    static let background = color(hex: 0xEFE4C6)
    static let surface = Color.primary.opacity(0.06)
    static let surfaceHover = Color.primary.opacity(0.10)
    static let surfaceActive = Color.primary.opacity(0.16)
    static let border = Color.primary.opacity(0.12)
    static let subtleBorder = Color.primary.opacity(0.07)
    static let text = Color.primary
    static let secondaryText = Color.primary.opacity(0.65)
    static let tertiaryText = Color.primary.opacity(0.45)
    static let focus = color(hex: 0x30D158)
    static let timeUp = color(hex: 0xFF9F0A)
    static let overtime = color(hex: 0xFF9F0A)
    static let danger = color(hex: 0xFF453A)
    static let blue = color(hex: 0x0A84FF)
    static let titleFont = Font.system(size: 13, weight: .medium)
    static let bodyFont = Font.system(size: 13)
    static let captionFont = Font.system(size: 11)
    static let timerFont = Font.system(size: 13, weight: .semibold)
    static let spring = Animation.timingCurve(0.32, 0.72, 0, 1, duration: 0.36)

    static func color(hex: UInt32) -> Color {
        Color(.sRGB, red: Double((hex >> 16) & 255) / 255,
              green: Double((hex >> 8) & 255) / 255,
              blue: Double(hex & 255) / 255, opacity: 1)
    }
    static func statusColor(for state: FocusAppState) -> Color {
        switch state {
        case .idle: return .white.opacity(0.22)
        case .paused: return tertiaryText
        case .timeUp, .overtime: return overtime
        case .focusing, .feedback: return focus
        }
    }
}
