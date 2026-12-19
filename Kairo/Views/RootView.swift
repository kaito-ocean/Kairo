import SwiftUI
import SwiftData

/// Window layout: persistent sidebar + the selected page, plus app-wide sheets.
struct RootView: View {
    @Environment(AppState.self) private var appState
    @Environment(DataStore.self) private var dataStore
    @Environment(\.modelContext) private var context

    @AppStorage(SettingsKey.appearance) private var appearance = AppearanceMode.system.rawValue
    @AppStorage(SettingsKey.accent) private var accentRaw = AccentChoice.purple.rawValue
    @AppStorage(SettingsKey.weekStartsOnMonday) private var weekStartsOnMonday = true
    @AppStorage(SettingsKey.dateStyle) private var dateStyle = Formatting.DateStyleOption.medium.rawValue
    @AppStorage(SettingsKey.use24HourTime) private var use24HourTime = false
    @AppStorage(SettingsKey.notificationsEnabled) private var notificationsEnabled = false
    @AppStorage(SettingsKey.habitReminders) private var habitReminders = true
    @AppStorage(SettingsKey.taskReminders) private var taskReminders = true
    @AppStorage(SettingsKey.streakReminders) private var streakReminders = true
    @AppStorage(SettingsKey.weeklySummary) private var weeklySummary = true

    @Query private var habits: [Habit]
    @Query private var tasks: [TodoTask]

    private var accent: AccentChoice { AccentChoice(rawValue: accentRaw) ?? .purple }

    var body: some View {
        @Bindable var appState = appState

        HStack(spacing: 0) {
            SidebarView()
                .frame(width: KLayout.sidebarWidth)
            Rectangle().fill(KColor.border).frame(width: 1)
            VStack(spacing: 0) {
                if dataStore.isDemo { DemoBanner() }
                page
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    // Calendar and format preferences are read by many views; rebuild them when they change.
                    .id("\(weekStartsOnMonday)-\(dateStyle)-\(use24HourTime)")
            }
            .background(KColor.background)
        }
        .background(KColor.background)
        .ignoresSafeArea()
        .environment(\.accentChoice, accent)
        .tint(accent.color)
        .sheet(isPresented: $appState.showNewTask) {
            TaskEditorSheet(task: nil, dueToday: appState.selection == .dashboard)
                .environment(\.accentChoice, accent).tint(accent.color)
        }
        .sheet(isPresented: $appState.showNewHabit) {
            HabitEditorSheet(habit: nil)
                .environment(\.accentChoice, accent).tint(accent.color)
        }
        .sheet(isPresented: $appState.showSearch) {
            SearchSheet()
                .environment(\.accentChoice, accent).tint(accent.color)
        }
        .sheet(isPresented: $appState.showProfile) {
            ProfileSheet()
                .environment(\.accentChoice, accent).tint(accent.color)
        }
        .onAppear { ThemeManager.apply(AppearanceMode(rawValue: appearance) ?? .system) }
        .onChange(of: appearance) { _, new in ThemeManager.apply(AppearanceMode(rawValue: new) ?? .system) }
        .task(id: notificationSignature) {
            // Debounce rapid edits before touching the notification center.
            // Demo data never schedules (or clears) the user's real reminders.
            guard !dataStore.isDemo else { return }
            try? await Task.sleep(for: .milliseconds(600))
            guard !Task.isCancelled else { return }
            await NotificationService.shared.reschedule(habits: habits, tasks: tasks)
        }
    }

    @ViewBuilder
    private var page: some View {
        Group {
            switch appState.selection {
            case .dashboard: DashboardView()
            case .habits: HabitsView()
            case .tasks: TasksView()
            case .analytics: AnalyticsView()
            case .settings: SettingsView()
            }
        }
        .transition(.opacity)
    }

    /// Changes whenever anything that affects scheduled notifications changes.
    private var notificationSignature: String {
        var parts = ["\(notificationsEnabled)\(habitReminders)\(taskReminders)\(streakReminders)\(weeklySummary)\(weekStartsOnMonday)"]
        parts += habits.map { "\($0.id)\($0.reminderMinutes ?? -1)\($0.frequencyKindRaw)\($0.frequencyWeekdays)\($0.frequencyInterval)\($0.isArchived)\($0.name)" }
        parts += tasks.map { "\($0.id)\($0.dueDate?.timeIntervalSince1970 ?? 0)\($0.reminderDate?.timeIntervalSince1970 ?? 0)\($0.statusRaw)\($0.title)" }
        return parts.joined(separator: "|")
    }
}

/// Slim bar shown at the top of every page while the demo account is active.
private struct DemoBanner: View {
    @Environment(AppState.self) private var appState
    @Environment(DataStore.self) private var dataStore
    @Environment(\.accentChoice) private var accent

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "sparkles").foregroundStyle(accent.color)
            Text("You're exploring the demo account.")
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(KColor.textPrimary)
            Text("Try anything — changes are discarded when you exit, and your own data is untouched.")
                .font(KFont.secondary)
                .foregroundStyle(KColor.textSecondary)
                .lineLimit(1)
            Spacer(minLength: 8)
            Button("Exit Demo") { DemoSwitch.exit(appState: appState, dataStore: dataStore) }
                .buttonStyle(PrimaryButtonStyle(compact: true))
                .help("Return to your own data")
        }
        .padding(.horizontal, KLayout.pagePadding)
        .padding(.vertical, 8)
        .background(accent.softFill)
        .overlay(alignment: .bottom) { Rectangle().fill(accent.color.opacity(0.2)).frame(height: 1) }
    }
}

/// Switching between the user's data and the demo account, with navigation reset.
enum DemoSwitch {
    static func enter(appState: AppState, dataStore: DataStore) {
        appState.habitDetailID = nil
        appState.selectedTaskID = nil
        withAnimation(.easeInOut(duration: 0.25)) { dataStore.enterDemo() }
        appState.navigate(to: .dashboard)
    }

    static func exit(appState: AppState, dataStore: DataStore) {
        appState.habitDetailID = nil
        appState.selectedTaskID = nil
        withAnimation(.easeInOut(duration: 0.25)) { dataStore.exitDemo() }
    }
}
