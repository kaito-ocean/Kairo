import SwiftUI
import SwiftData
import ServiceManagement
import UserNotifications
import UniformTypeIdentifiers
import AppKit

struct SettingsView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: KSpacing.section) {
                PageHeader(title: "Settings", subtitle: "Make Kairo yours.")
                DemoSettings()
                AppearanceSettings()
                GeneralSettings()
                NotificationSettings()
                DataSettings()
                IntegrationSettings()
                Text("Kairo \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0") · All data is stored locally on this Mac.")
                    .font(KFont.caption)
                    .foregroundStyle(KColor.textTertiary)
                    .frame(maxWidth: .infinity)
            }
            .padding(KLayout.pagePadding)
            .frame(maxWidth: 860)
            .frame(maxWidth: .infinity)
        }
    }
}

// MARK: - Building blocks

private struct SettingsGroup<Content: View>: View {
    let title: String
    let symbol: String
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: KSpacing.compact) {
            Label(title, systemImage: symbol)
                .font(KFont.sectionTitle)
                .foregroundStyle(KColor.textPrimary)
                .padding(.leading, 4)
            VStack(spacing: 0) { content() }
                .kairoCard(padding: 0)
        }
    }
}

private struct SettingsRow<Control: View>: View {
    let title: String
    var detail: String? = nil
    var showsDivider = true
    @ViewBuilder var control: () -> Control

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: KSpacing.component) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(KFont.bodyMedium).foregroundStyle(KColor.textPrimary)
                    if let detail {
                        Text(detail).font(KFont.caption).foregroundStyle(KColor.textSecondary).fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: KSpacing.component)
                control()
            }
            .padding(.horizontal, KSpacing.card)
            .padding(.vertical, 12)
            if showsDivider { Rectangle().fill(KColor.border).frame(height: 1).padding(.leading, KSpacing.card) }
        }
    }
}

// MARK: - Demo account

private struct DemoSettings: View {
    @Environment(AppState.self) private var appState
    @Environment(DataStore.self) private var dataStore
    @Environment(\.accentChoice) private var accent

    var body: some View {
        SettingsGroup(title: "Try Kairo", symbol: "sparkles") {
            SettingsRow(
                title: dataStore.isDemo ? "You're using the demo account" : "Demo account",
                detail: dataStore.isDemo
                    ? "Everything you see is sample data. Changes are discarded when you exit, and your own habits and tasks are waiting untouched."
                    : "Explore Kairo with five habits, almost a year of history and sample tasks. Your own data stays safe and is not changed.",
                showsDivider: false
            ) {
                if dataStore.isDemo {
                    HStack(spacing: 8) {
                        Button("Reset Demo") { dataStore.enterDemo() }
                            .buttonStyle(SecondaryButtonStyle(compact: true))
                            .help("Start over with fresh demo data")
                        Button("Exit Demo") { DemoSwitch.exit(appState: appState, dataStore: dataStore) }
                            .buttonStyle(PrimaryButtonStyle(compact: true))
                    }
                } else {
                    Button { DemoSwitch.enter(appState: appState, dataStore: dataStore) } label: {
                        Label("Switch to Demo", systemImage: "play.fill")
                    }
                    .buttonStyle(PrimaryButtonStyle(compact: true))
                }
            }
        }
    }
}

// MARK: - Appearance

private struct AppearanceSettings: View {
    @AppStorage(SettingsKey.appearance) private var appearance = AppearanceMode.system.rawValue
    @AppStorage(SettingsKey.accent) private var accentRaw = AccentChoice.purple.rawValue

    var body: some View {
        SettingsGroup(title: "Appearance", symbol: "paintbrush") {
            SettingsRow(title: "Theme", detail: "System follows your Mac's appearance.") {
                SegmentedTabs(options: AppearanceMode.allCases.map(\.rawValue), selection: $appearance,
                              title: { AppearanceMode(rawValue: $0)?.title ?? $0 })
            }
            SettingsRow(title: "Accent color", detail: "Used for highlights, charts and the contribution graph.", showsDivider: false) {
                HStack(spacing: 10) {
                    ForEach(AccentChoice.allCases) { choice in
                        Button { accentRaw = choice.rawValue } label: {
                            Circle()
                                .fill(choice.color)
                                .frame(width: 22, height: 22)
                                .overlay(Circle().strokeBorder(.white, lineWidth: accentRaw == choice.rawValue ? 2 : 0).padding(1))
                                .overlay(Circle().strokeBorder(choice.color, lineWidth: accentRaw == choice.rawValue ? 1.5 : 0).padding(-2))
                        }
                        .buttonStyle(.plain)
                        .help(choice.title)
                        .accessibilityLabel(choice.title)
                        .accessibilityAddTraits(accentRaw == choice.rawValue ? .isSelected : [])
                    }
                }
            }
        }
    }
}

// MARK: - General

private struct GeneralSettings: View {
    @AppStorage(SettingsKey.defaultPage) private var defaultPage = AppSection.dashboard.rawValue
    @AppStorage(SettingsKey.weekStartsOnMonday) private var weekStartsOnMonday = true
    @AppStorage(SettingsKey.dateStyle) private var dateStyle = Formatting.DateStyleOption.medium.rawValue
    @AppStorage(SettingsKey.use24HourTime) private var use24HourTime = false
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginError: String?

    var body: some View {
        SettingsGroup(title: "General", symbol: "gearshape") {
            SettingsRow(title: "Open Kairo at login", detail: loginError ?? "Start Kairo automatically when you log in.") {
                Toggle("", isOn: Binding(get: { launchAtLogin }, set: setLaunchAtLogin))
                    .toggleStyle(.switch).labelsHidden()
            }
            SettingsRow(title: "Default page", detail: "The page Kairo opens on.") {
                Picker("", selection: $defaultPage) {
                    ForEach(AppSection.launchable) { Text($0 == .dashboard ? "Dashboard" : $0.title).tag($0.rawValue) }
                }
                .labelsHidden().fixedSize()
            }
            SettingsRow(title: "Week starts on") {
                Picker("", selection: $weekStartsOnMonday) {
                    Text("Monday").tag(true)
                    Text("Sunday").tag(false)
                }
                .labelsHidden().fixedSize()
            }
            SettingsRow(title: "Date format") {
                Picker("", selection: $dateStyle) {
                    ForEach(Formatting.DateStyleOption.allCases) { Text($0.title).tag($0.rawValue) }
                }
                .labelsHidden().fixedSize()
            }
            SettingsRow(title: "Time format", showsDivider: false) {
                Picker("", selection: $use24HourTime) {
                    Text("12-hour").tag(false)
                    Text("24-hour").tag(true)
                }
                .labelsHidden().fixedSize()
            }
        }
    }

    private func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            loginError = nil
        } catch {
            loginError = "Couldn't change the login item: \(error.localizedDescription). Moving Kairo to Applications usually fixes this."
        }
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }
}

// MARK: - Notifications

private struct NotificationSettings: View {
    @AppStorage(SettingsKey.notificationsEnabled) private var enabled = false
    @AppStorage(SettingsKey.habitReminders) private var habitReminders = true
    @AppStorage(SettingsKey.taskReminders) private var taskReminders = true
    @AppStorage(SettingsKey.streakReminders) private var streakReminders = true
    @AppStorage(SettingsKey.weeklySummary) private var weeklySummary = true
    @State private var status: UNAuthorizationStatus = .notDetermined

    var body: some View {
        SettingsGroup(title: "Notifications", symbol: "bell") {
            SettingsRow(title: "Show notifications", detail: statusText) {
                Toggle("", isOn: Binding(get: { enabled }, set: setEnabled))
                    .toggleStyle(.switch).labelsHidden()
            }
            if status == .denied {
                SettingsRow(title: "Notifications are blocked", detail: "Allow Kairo in System Settings › Notifications to receive reminders.") {
                    Button("Open System Settings") {
                        if let url = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension") { NSWorkspace.shared.open(url) }
                    }
                    .buttonStyle(SecondaryButtonStyle(compact: true))
                }
            }
            Group {
                SettingsRow(title: "Daily habit reminders", detail: "At the time set on each habit.") {
                    Toggle("", isOn: $habitReminders).toggleStyle(.switch).labelsHidden()
                }
                SettingsRow(title: "Task deadline reminders", detail: "9:00 on the due date, plus any reminder you set.") {
                    Toggle("", isOn: $taskReminders).toggleStyle(.switch).labelsHidden()
                }
                SettingsRow(title: "Streak reminders", detail: "A gentle nudge at 20:00 to check in.") {
                    Toggle("", isOn: $streakReminders).toggleStyle(.switch).labelsHidden()
                }
                SettingsRow(title: "Weekly progress summary", detail: "At the end of your week, 18:00.", showsDivider: false) {
                    Toggle("", isOn: $weeklySummary).toggleStyle(.switch).labelsHidden()
                }
            }
            .disabled(!enabled)
            .opacity(enabled ? 1 : 0.5)
        }
        .task { status = await NotificationService.shared.authorizationStatus() }
    }

    private var statusText: String {
        switch status {
        case .authorized, .provisional, .ephemeral: "Reminders are delivered through macOS Notification Center."
        case .denied: "macOS is currently blocking notifications from Kairo."
        default: "macOS will ask for permission the first time."
        }
    }

    private func setEnabled(_ value: Bool) {
        enabled = value
        guard value else { return }
        Task {
            await NotificationService.shared.requestAuthorization()
            status = await NotificationService.shared.authorizationStatus()
        }
    }
}

// MARK: - Data

private struct DataSettings: View {
    @Environment(\.modelContext) private var context
    @Environment(AppState.self) private var appState
    @Environment(DataStore.self) private var dataStore

    @State private var message: String?
    @State private var errorMessage: String?
    @State private var confirmReset = false
    @State private var pendingRestore: KairoArchive?

    private var service: DataTransferService { DataTransferService(context: context) }

    var body: some View {
        SettingsGroup(title: "Data", symbol: "externaldrive") {
            if dataStore.isDemo {
                SettingsRow(title: "Unavailable in the demo account", detail: "Exit the demo to export, import, back up or reset your own data.") {
                    EmptyView()
                }
            }
            Group {
            SettingsRow(title: "Export data", detail: "Habits, history and tasks as JSON, or spreadsheets as CSV.") {
                HStack(spacing: 8) {
                    Button("JSON", action: exportJSON).buttonStyle(SecondaryButtonStyle(compact: true))
                    Button("CSV", action: exportCSV).buttonStyle(SecondaryButtonStyle(compact: true))
                }
            }
            SettingsRow(title: "Import data", detail: "Merge a Kairo JSON export. Existing items are never overwritten.") {
                Button("Import…", action: importData).buttonStyle(SecondaryButtonStyle(compact: true))
            }
            SettingsRow(title: "Create backup", detail: "Save a complete snapshot you can restore later.") {
                Button("Back Up…", action: backup).buttonStyle(SecondaryButtonStyle(compact: true))
            }
            SettingsRow(title: "Restore backup", detail: "Replace all current data with a backup file.") {
                Button("Restore…", action: chooseRestore).buttonStyle(SecondaryButtonStyle(compact: true))
            }
            SettingsRow(title: "Reset Kairo", detail: "Delete all habits, history and tasks from this Mac.", showsDivider: false) {
                Button("Reset…") { confirmReset = true }.buttonStyle(SecondaryButtonStyle(compact: true, destructive: true))
            }
            }
            .disabled(dataStore.isDemo)
            .opacity(dataStore.isDemo ? 0.5 : 1)
        }
        .overlay(alignment: .topTrailing) {
            if let message {
                Label(message, systemImage: "checkmark.circle.fill")
                    .font(KFont.caption)
                    .foregroundStyle(KColor.success)
                    .padding(.top, 6)
                    .transition(.opacity)
            }
        }
        .alert("Something went wrong", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("OK") { errorMessage = nil }
        } message: { Text(errorMessage ?? "") }
        .confirmationDialog("Reset all Kairo data?", isPresented: $confirmReset) {
            Button("Back Up First…") { backup() }
            Button("Delete Everything", role: .destructive) {
                perform { try service.resetAll(); appState.habitDetailID = nil; appState.selectedTaskID = nil; return "All data deleted" }
            }
        } message: {
            Text("All habits, completion history, tasks and tracked time will be permanently deleted. This cannot be undone.")
        }
        .confirmationDialog("Restore this backup?", isPresented: Binding(get: { pendingRestore != nil }, set: { if !$0 { pendingRestore = nil } })) {
            Button("Replace All Data", role: .destructive) {
                guard let archive = pendingRestore else { return }
                perform {
                    let r = try service.restore(archive)
                    appState.habitDetailID = nil
                    appState.selectedTaskID = nil
                    return "Restored \(r.habits) habits and \(r.tasks) tasks"
                }
                pendingRestore = nil
            }
        } message: {
            if let archive = pendingRestore {
                Text("Your current data will be replaced by the backup from \(Formatting.dateTime(archive.exportedAt)) (\(archive.habits.count) habits, \(archive.tasks.count) tasks).")
            }
        }
    }

    private func perform(_ action: () throws -> String) {
        do {
            let text = try action()
            withAnimation { message = text }
            Task { try? await Task.sleep(for: .seconds(4)); withAnimation { message = nil } }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private static var stamp: String { DayKey.today.description }

    private func save(data: Data, name: String, type: UTType) {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = name
        panel.allowedContentTypes = [type]
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK, let url = panel.url else { return }
        perform {
            try data.write(to: url, options: .atomic)
            return "Saved \(url.lastPathComponent)"
        }
    }

    private func exportJSON() { exportArchive(prefix: "Kairo Export") }

    private func backup() { exportArchive(prefix: "Kairo Backup") }

    private func exportArchive(prefix: String) {
        do {
            save(data: try service.exportJSON(), name: "\(prefix) \(Self.stamp).json", type: .json)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func exportCSV() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.prompt = "Export Here"
        panel.message = "Choose a folder for habit-history.csv and tasks.csv"
        guard panel.runModal() == .OK, let folder = panel.url else { return }
        perform {
            try Data(service.habitHistoryCSV().utf8).write(to: folder.appending(path: "Kairo habit history \(Self.stamp).csv"), options: .atomic)
            try Data(service.tasksCSV().utf8).write(to: folder.appending(path: "Kairo tasks \(Self.stamp).csv"), options: .atomic)
            return "Exported 2 CSV files"
        }
    }

    private func openArchive() -> KairoArchive? {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return nil }
        do {
            return try DataTransferService.decode(Data(contentsOf: url))
        } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }

    private func importData() {
        guard let archive = openArchive() else { return }
        perform {
            let r = try service.importArchive(archive)
            return "Imported \(r.habits) habits, \(r.completions) records, \(r.tasks) tasks" + (r.skipped > 0 ? " (\(r.skipped) already present)" : "")
        }
    }

    private func chooseRestore() {
        pendingRestore = openArchive()
    }
}

// MARK: - Integrations

private struct IntegrationSettings: View {
    var body: some View {
        SettingsGroup(title: "Integrations", symbol: "puzzlepiece.extension") {
            integration("iCloud sync", symbol: "icloud", detail: "Keep Kairo in sync across your Macs. The data model is already CloudKit-ready.")
            integration("Calendar", symbol: "calendar", detail: "Show tasks with due dates alongside your events.")
            integration("GitHub", symbol: "chevron.left.forwardslash.chevron.right",
                        detail: "Optional. Kairo's contribution graph is built from your own habits and never needs a GitHub account.",
                        last: true)
        }
    }

    private func integration(_ title: String, symbol: String, detail: String, last: Bool = false) -> some View {
        SettingsRow(title: title, detail: detail, showsDivider: !last) {
            HStack(spacing: 8) {
                Image(systemName: symbol).foregroundStyle(KColor.textTertiary)
                TagView(text: "Planned", color: KColor.textSecondary)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("\(title) integration is planned and not available yet")
        }
    }
}
