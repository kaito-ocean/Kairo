import SwiftUI
import AppKit

// MARK: - Hex helpers

nonisolated extension NSColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(
            srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: alpha
        )
    }

    /// A color that resolves differently in light (Aqua) and dark (Dark Aqua) appearances.
    static func dynamic(light: UInt32, dark: UInt32) -> NSColor {
        NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
                ? NSColor(hex: dark)
                : NSColor(hex: light)
        }
    }
}

nonisolated extension Color {
    init(hex: UInt32) { self.init(nsColor: NSColor(hex: hex)) }
    init(light: UInt32, dark: UInt32) { self.init(nsColor: .dynamic(light: light, dark: dark)) }
}

// MARK: - Semantic palette

/// Every surface, text and status color in Kairo. Views never use raw hex values.
nonisolated enum KColor {
    static let background = Color(light: 0xF7F7FB, dark: 0x17171E)
    static let sidebar = Color(light: 0xF0F0F6, dark: 0x1D1D27)
    static let card = Color(light: 0xFFFFFF, dark: 0x23232E)
    static let cardHover = Color(light: 0xFBFBFE, dark: 0x282834)
    static let subtleFill = Color(light: 0xF2F1F8, dark: 0x2B2B37)
    static let textPrimary = Color(light: 0x20202A, dark: 0xF4F3FA)
    static let textSecondary = Color(light: 0x77778A, dark: 0xA3A2B3)
    static let textTertiary = Color(light: 0xA6A6B6, dark: 0x6E6D7E)
    static let border = Color(light: 0xE9E8F0, dark: 0x343440)
    static let secondaryAccent = Color(hex: 0xA5B4FC)
    static let success = Color(light: 0x32B67A, dark: 0x3CC789)
    static let warning = Color(light: 0xF2A94A, dark: 0xF5B562)
    static let error = Color(light: 0xE56B75, dark: 0xEE7C86)
}

// MARK: - Accent choices

/// The user-selectable accent color. Purple is Kairo's identity color.
nonisolated enum AccentChoice: String, CaseIterable, Identifiable, Codable, Sendable {
    case purple, blue, pink, orange, green

    var id: String { rawValue }

    var title: String { rawValue.capitalized }

    var color: Color {
        switch self {
        case .purple: Color(light: 0x7560F5, dark: 0x8B7CFF)
        case .blue: Color(light: 0x3B82F6, dark: 0x60A5FA)
        case .pink: Color(light: 0xE2559A, dark: 0xF472B6)
        case .orange: Color(light: 0xEA7A2E, dark: 0xFB923C)
        case .green: Color(light: 0x22A06B, dark: 0x34C77F)
        }
    }

    /// Soft tinted background used for selected states (e.g. sidebar selection).
    var softFill: Color { color.opacity(0.13) }

    /// The five contribution graph intensity levels, 0 (empty) … 4 (all done).
    /// Purple uses the exact Kairo specification in light mode.
    func contributionColor(level: Int) -> Color {
        switch (self, level) {
        case (_, ...0): Color(light: 0xEBEAF2, dark: 0x2C2C39)
        case (.purple, 1): Color(light: 0xDDD7FF, dark: 0x3B3470)
        case (.purple, 2): Color(light: 0xB7A9FF, dark: 0x5543B0)
        case (.purple, 3): Color(light: 0x8B76F5, dark: 0x7360EE)
        case (.purple, _): Color(light: 0x6247E5, dark: 0x9D8CFF)
        case (_, 1): color.opacity(0.28)
        case (_, 2): color.opacity(0.5)
        case (_, 3): color.opacity(0.75)
        default: color
        }
    }
}

// MARK: - Habit colors

/// Colors a user can pick for an individual habit. Stored on the model by name.
nonisolated enum HabitColor: String, CaseIterable, Identifiable, Sendable {
    case purple, indigo, blue, teal, green, yellow, orange, red, pink

    var id: String { rawValue }

    var color: Color {
        switch self {
        case .purple: Color(light: 0x7560F5, dark: 0x8B7CFF)
        case .indigo: Color(light: 0x5B6CF0, dark: 0x818CF8)
        case .blue: Color(light: 0x3B8BEB, dark: 0x60A5FA)
        case .teal: Color(light: 0x1FA2A8, dark: 0x2DD4BF)
        case .green: Color(light: 0x32B67A, dark: 0x3CC789)
        case .yellow: Color(light: 0xD9A21B, dark: 0xFACC15)
        case .orange: Color(light: 0xEA7A2E, dark: 0xFB923C)
        case .red: Color(light: 0xE56B75, dark: 0xF87171)
        case .pink: Color(light: 0xE2559A, dark: 0xF472B6)
        }
    }

    static func named(_ name: String) -> HabitColor { HabitColor(rawValue: name) ?? .purple }
}

// MARK: - Environment

extension EnvironmentValues {
    @Entry var accentChoice: AccentChoice = .purple
}
