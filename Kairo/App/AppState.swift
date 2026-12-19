import SwiftUI

enum AppSection: String, CaseIterable, Identifiable {
    case dashboard, habits, tasks, analytics, settings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .dashboard: "Home"
        case .habits: "Habits"
        case .tasks: "Tasks"
        case .analytics: "Analytics"
        case .settings: "Settings"
        }
    }

    var symbol: String {
        switch self {
        case .dashboard: "house.fill"
        case .habits: "checkmark.circle"
        case .tasks: "checklist"
        case .analytics: "chart.bar.xaxis"
        case .settings: "gearshape"
        }
    }

    var shortcut: KeyEquivalent? {
        switch self {
        case .dashboard: "1"
        case .habits: "2"
        case .tasks: "3"
        case .analytics: "4"
        case .settings: nil
        }
    }

    /// Pages that can be chosen as the launch page in Settings.
    static var launchable: [AppSection] { [.dashboard, .habits, .tasks, .analytics] }
}

/// App-wide navigation and presentation state. Shared by the window and the menu commands.
@Observable
final class AppState {
    var selection: AppSection
    var showNewTask = false
    var showNewHabit = false
    var showSearch = false
    var showProfile = false
    /// Habit whose detail page is open on the Habits screen.
    var habitDetailID: UUID?
    /// Task whose detail panel is open on the Tasks screen.
    var selectedTaskID: UUID?

    init() {
        let stored = UserDefaults.standard.string(forKey: SettingsKey.defaultPage) ?? ""
        selection = AppSection(rawValue: stored) ?? .dashboard
    }

    func navigate(to section: AppSection) {
        withAnimation(.easeInOut(duration: 0.18)) {
            selection = section
            if section != .habits { habitDetailID = nil }
        }
    }

    func openHabit(_ id: UUID) {
        withAnimation(.easeInOut(duration: 0.2)) {
            selection = .habits
            habitDetailID = id
        }
    }

    func openTask(_ id: UUID) {
        withAnimation(.easeInOut(duration: 0.2)) {
            selection = .tasks
            selectedTaskID = id
        }
    }
}
