import SwiftUI
import AppKit

/// Light / dark / follow-the-system.
enum AppearanceMode: String, CaseIterable, Identifiable, Sendable {
    case system, light, dark

    var id: String { rawValue }
    var title: String {
        switch self {
        case .system: "System"
        case .light: "Light"
        case .dark: "Dark"
        }
    }
    var symbol: String {
        switch self {
        case .system: "circle.lefthalf.filled"
        case .light: "sun.max"
        case .dark: "moon"
        }
    }
}

/// Applies the appearance at the AppKit level so that both SwiftUI and the
/// dynamic NSColors in the design system resolve correctly, including when
/// switching back to "System".
enum ThemeManager {
    static func apply(_ mode: AppearanceMode) {
        switch mode {
        case .system: NSApp.appearance = nil
        case .light: NSApp.appearance = NSAppearance(named: .aqua)
        case .dark: NSApp.appearance = NSAppearance(named: .darkAqua)
        }
    }

    /// Whether the app is currently drawn dark (used by the quick theme toggle).
    static var isEffectivelyDark: Bool {
        NSApp.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
    }
}

/// UserDefaults keys for every preference, so they are not duplicated as strings.
nonisolated enum SettingsKey {
    static let appearance = "appearance"
    static let accent = "accentColor"
    static let userName = "userName"
    static let defaultPage = "defaultPage"
    static let weekStartsOnMonday = "weekStartsOnMonday"
    static let dateStyle = "dateStyle"
    static let use24HourTime = "use24HourTime"
    static let notificationsEnabled = "notificationsEnabled"
    static let habitReminders = "notifyHabitReminders"
    static let taskReminders = "notifyTaskReminders"
    static let streakReminders = "notifyStreakReminders"
    static let weeklySummary = "notifyWeeklySummary"
    static let dashboardRange = "dashboardRange"
}
