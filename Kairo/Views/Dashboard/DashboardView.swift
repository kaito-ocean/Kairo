import SwiftUI
import SwiftData

struct DashboardView: View {
    @Query(sort: \Habit.sortOrder) private var habits: [Habit]
    @Query private var completions: [HabitCompletion]
    @Query private var tasks: [TodoTask]

    var body: some View {
        let calendar = KairoCalendar.current
        let snapshots = HabitService.snapshots(habits: habits, completions: completions, calendar: calendar)
        let today = DayKey.today

        ScrollView {
            VStack(alignment: .leading, spacing: KSpacing.section) {
                DashboardHeader(habits: habits, tasks: tasks, snapshots: snapshots)

                ContributionOverviewCard(habits: habits, snapshots: snapshots)

                HStack(alignment: .top, spacing: KSpacing.card) {
                    TodayTasksCard(tasks: tasks)
                    TodayHabitsCard(habits: habits, snapshots: snapshots)
                }

                HStack(alignment: .top, spacing: KSpacing.card) {
                    WeeklyProgressCard(snapshots: snapshots, today: today)
                    MotivationCard(snapshots: snapshots, today: today)
                        .frame(width: 280)
                }
            }
            .padding(KLayout.pagePadding)
            .frame(maxWidth: KLayout.maxContentWidth)
            .frame(maxWidth: .infinity)
        }
        .defaultScrollAnchor(.top)
        .scrollContentBackground(.hidden)
    }
}

// MARK: - Header

private struct DashboardHeader: View {
    let habits: [Habit]
    let tasks: [TodoTask]
    let snapshots: [HabitSnapshot]

    @Environment(AppState.self) private var appState
    @AppStorage(SettingsKey.userName) private var userName = ""
    @AppStorage(SettingsKey.appearance) private var appearance = AppearanceMode.system.rawValue
    @Environment(\.colorScheme) private var colorScheme
    @State private var showAlerts = false

    private var isDark: Bool { colorScheme == .dark }

    private static let subtitles = [
        "Keep going — you're building consistency.",
        "Small improvements add up.",
        "Another opportunity to make progress.",
        "Progress, not perfection.",
        "Show up today. Future you will notice.",
    ]

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: Date())
        let part = switch hour {
        case 5..<12: "Good morning"
        case 12..<17: "Good afternoon"
        default: "Good evening"
        }
        let name = userName.split(separator: " ").first.map(String.init) ?? ""
        return name.isEmpty ? "\(part)." : "\(part), \(name)."
    }

    private var subtitle: String {
        let index = DayKey.today.days(to: DayKey(year: 2026, month: 1, day: 1))
        return Self.subtitles[abs(index) % Self.subtitles.count]
    }

    var body: some View {
        let alerts = DashboardAlerts(habits: habits, tasks: tasks, snapshots: snapshots)
        PageHeader(title: greeting, subtitle: subtitle) {
            HStack(spacing: 8) {
                IconButton(symbol: "magnifyingglass", help: "Search habits and tasks (⌘F)") { appState.showSearch = true }
                IconButton(symbol: isDark ? "sun.max" : "moon",
                           help: isDark ? "Switch to light mode" : "Switch to dark mode") {
                    appearance = isDark ? AppearanceMode.light.rawValue : AppearanceMode.dark.rawValue
                }
                IconButton(symbol: alerts.items.isEmpty ? "bell" : "bell.badge", help: "Notifications", isActive: !alerts.items.isEmpty) {
                    showAlerts.toggle()
                }
                .popover(isPresented: $showAlerts, arrowEdge: .bottom) {
                    AlertsPopover(alerts: alerts) { showAlerts = false }
                }
            }
        }
    }
}

/// In-app notifications derived from real data (overdue tasks, habits left today).
struct DashboardAlerts {
    struct Item: Identifiable {
        let id: String
        let symbol: String
        let color: Color
        let title: String
        let detail: String
        let action: Action
    }
    enum Action { case task(UUID), habits, tasks }

    let items: [Item]

    init(habits: [Habit], tasks: [TodoTask], snapshots: [HabitSnapshot]) {
        let today = DayKey.today
        let calendar = KairoCalendar.current
        var items: [Item] = []
        for task in tasks.filter({ $0.isOverdue(today: today) }).sorted(by: TaskFilter.sort).prefix(5) {
            items.append(Item(id: "overdue-\(task.id)", symbol: "exclamationmark.circle.fill", color: KColor.error,
                              title: task.title, detail: "Overdue since \(Formatting.relativeDay(task.dueDate ?? Date()).lowercased())",
                              action: .task(task.id)))
        }
        let dueToday = tasks.filter { !$0.isCompleted && $0.dueDay == today }
        if !dueToday.isEmpty {
            items.append(Item(id: "due-today", symbol: "calendar", color: KColor.warning,
                              title: dueToday.count == 1 ? "1 task due today" : "\(dueToday.count) tasks due today",
                              detail: dueToday.prefix(2).map(\.title).joined(separator: ", "), action: .tasks))
        }
        let active = Set(habits.filter { !$0.isArchived }.map(\.id))
        let remaining = snapshots.filter { active.contains($0.id) && $0.isPlanned(on: today, calendar: calendar) && !$0.isCompleted(on: today) }
        if !remaining.isEmpty {
            items.append(Item(id: "habits-left", symbol: "checkmark.circle", color: KColor.secondaryAccent,
                              title: remaining.count == 1 ? "1 habit left today" : "\(remaining.count) habits left today",
                              detail: remaining.prefix(3).map(\.name).joined(separator: ", "), action: .habits))
        }
        self.items = items
    }
}

private struct AlertsPopover: View {
    let alerts: DashboardAlerts
    let dismiss: () -> Void
    @Environment(AppState.self) private var appState

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Notifications").font(KFont.cardTitle)
            if alerts.items.isEmpty {
                EmptyStateView(symbol: "checkmark.seal", title: "You're all caught up.", compact: true)
            } else {
                ForEach(alerts.items) { item in
                    Button {
                        switch item.action {
                        case .task(let id): appState.openTask(id)
                        case .habits: appState.navigate(to: .habits)
                        case .tasks: appState.navigate(to: .tasks)
                        }
                        dismiss()
                    } label: {
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: item.symbol).foregroundStyle(item.color).frame(width: 18)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.title).font(KFont.bodyMedium).foregroundStyle(KColor.textPrimary).lineLimit(1)
                                Text(item.detail).font(KFont.caption).foregroundStyle(KColor.textSecondary).lineLimit(2)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(8)
                        .contentShape(Rectangle())
                        .hoverHighlight()
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(14)
        .frame(width: 320)
    }
}

// MARK: - Contribution overview

private struct ContributionOverviewCard: View {
    let habits: [Habit]
    let snapshots: [HabitSnapshot]

    @Environment(AppState.self) private var appState
    @AppStorage(SettingsKey.dashboardRange) private var rangeRaw = ContributionRange.months12.rawValue
    @State private var habitFilter: UUID?
    @State private var hovered: DayContribution?

    private var range: ContributionRange { ContributionRange(rawValue: rangeRaw) ?? .months12 }

    var body: some View {
        let calendar = KairoCalendar.current
        let today = DayKey.today
        let filtered = habitFilter.map { id in snapshots.filter { $0.id == id } } ?? snapshots
        let contributions = ContributionCalculator.contributions(habits: filtered, range: range.range(today: today, calendar: calendar), today: today, calendar: calendar)
        let summary = AnalyticsEngine.summary(habits: filtered, range: range.statsRange(today: today, calendar: calendar), today: today, calendar: calendar)

        VStack(alignment: .leading, spacing: KSpacing.component) {
            HStack(alignment: .center, spacing: KSpacing.standard) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Your Habit Overview").font(KFont.sectionTitle).foregroundStyle(KColor.textPrimary)
                    Text("Every completed habit is a commit to your future self.")
                        .font(KFont.secondary).foregroundStyle(KColor.textSecondary)
                }
                Spacer()
                Picker("Habit", selection: $habitFilter) {
                    Text("All habits").tag(UUID?.none)
                    Divider()
                    ForEach(habits) { habit in
                        Text(habit.name).tag(UUID?.some(habit.id))
                    }
                }
                .labelsHidden()
                .fixedSize()
                .help("Show one habit or all habits")
                Picker("Range", selection: $rangeRaw) {
                    ForEach(ContributionRange.allCases) { Text($0.title).tag($0.rawValue) }
                }
                .labelsHidden()
                .fixedSize()
                .help("Date range")
            }

            if habits.isEmpty {
                EmptyStateView(symbol: "square.grid.3x3.fill",
                               title: "Every great streak starts with one small action.",
                               message: "Create a habit and each day you complete it will light up here.",
                               actionTitle: "Create your first habit") { appState.showNewHabit = true }
            } else {
                HStack(spacing: KSpacing.section) {
                    stat(value: "\(summary.completed)", label: "habits completed")
                    stat(value: Formatting.percent(summary.rate), label: "completion rate")
                    VStack(alignment: .leading, spacing: 4) {
                        if let change = summary.rateChange {
                            TrendIndicator(change: change, suffix: "vs previous period", isPercentagePoints: true)
                        } else {
                            Text("No previous period to compare yet").font(KFont.caption).foregroundStyle(KColor.textSecondary)
                        }
                        Text("Previous: \(summary.previousCompleted) completed").font(KFont.caption).foregroundStyle(KColor.textTertiary)
                    }
                    Spacer()
                }

                ContributionGrid(contributions: contributions, onHover: { hovered = $0 }) { day in
                    DayDetailView(day: day, habitFilter: habitFilter)
                }

                HStack {
                    Group {
                        if let hovered {
                            Text(ContributionGrid<EmptyView>.tooltip(for: hovered).replacingOccurrences(of: "\n", with: " · "))
                        } else {
                            Text("Hover a day for details · click to see what you did")
                        }
                    }
                    .font(KFont.caption)
                    .foregroundStyle(KColor.textSecondary)
                    .lineLimit(1)
                    Spacer()
                    ContributionLegend()
                }
            }
        }
        .kairoCard(padding: KSpacing.section)
    }

    private func stat(value: String, label: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(value).font(KFont.statisticSmall).foregroundStyle(KColor.textPrimary).contentTransition(.numericText())
            Text(label).font(KFont.caption).foregroundStyle(KColor.textSecondary)
        }
    }
}

// MARK: - Today's tasks

private struct TodayTasksCard: View {
    let tasks: [TodoTask]

    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var context
    @State private var isAdding = false
    @State private var newTitle = ""
    @FocusState private var fieldFocused: Bool

    var body: some View {
        let today = tasks.filter { TaskFilter.today.matches($0) }.sorted(by: TaskFilter.sort)
        let remaining = today.filter { !$0.isCompleted }.count

        VStack(alignment: .leading, spacing: KSpacing.standard) {
            CardHeader(title: "Today's Tasks", subtitle: today.isEmpty ? "Nothing due today" : (remaining == 0 ? "All done for today" : "\(remaining) remaining")) {
                LinkButton(title: "All tasks") { appState.navigate(to: .tasks) }
            }

            if today.isEmpty && !isAdding {
                EmptyStateView(symbol: "checklist", title: "Your task list is empty.", message: "Tasks due today and overdue tasks appear here.", compact: true)
            } else {
                VStack(spacing: 2) {
                    ForEach(today.prefix(6)) { task in
                        TaskRow(task: task, compact: true) { appState.openTask(task.id) }
                            .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                    if today.count > 6 {
                        LinkButton(title: "\(today.count - 6) more") { appState.navigate(to: .tasks) }
                            .padding(.leading, 8).padding(.top, 4)
                    }
                }
                .animation(.easeInOut(duration: 0.25), value: today.map(\.id))
            }

            if isAdding {
                HStack(spacing: 8) {
                    Image(systemName: "circle").foregroundStyle(KColor.textTertiary).font(.system(size: 16))
                    TextField("What needs to get done today?", text: $newTitle)
                        .textFieldStyle(.plain)
                        .font(KFont.body)
                        .focused($fieldFocused)
                        .onSubmit(add)
                        .onExitCommand { isAdding = false; newTitle = "" }
                    Button("Add", action: add).buttonStyle(PrimaryButtonStyle(compact: true)).disabled(newTitle.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                .padding(.horizontal, 8)
                .frame(height: 38)
                .background(RoundedRectangle(cornerRadius: KRadius.control).fill(KColor.background))
            } else {
                Button {
                    isAdding = true
                    fieldFocused = true
                } label: {
                    Label("Add task", systemImage: "plus")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(KColor.textSecondary)
                        .padding(.horizontal, 8)
                        .frame(maxWidth: .infinity, minHeight: 32, alignment: .leading)
                        .contentShape(Rectangle())
                        .hoverHighlight()
                }
                .buttonStyle(.plain)
                .help("Quick add a task due today (⌘N for all options)")
            }
        }
        .kairoCard()
    }

    private func add() {
        withAnimation { _ = TaskService(context: context).quickAdd(title: newTitle, dueToday: true) }
        newTitle = ""
        fieldFocused = true
    }
}

// MARK: - Today's habits

private struct TodayHabitsCard: View {
    let habits: [Habit]
    let snapshots: [HabitSnapshot]

    @Environment(AppState.self) private var appState

    var body: some View {
        let calendar = KairoCalendar.current
        let today = DayKey.today
        let byID = Dictionary(uniqueKeysWithValues: snapshots.map { ($0.id, $0) })
        let todays = habits.filter { !$0.isArchived && (byID[$0.id]?.isPlanned(on: today, calendar: calendar) ?? false) }
        let doneCount = todays.filter { $0.isCompleted(on: today) }.count
        let streak = StreakCalculator.activityStreak(habits: snapshots, today: today, calendar: calendar)

        VStack(alignment: .leading, spacing: KSpacing.standard) {
            CardHeader(title: "Today's Habits",
                       subtitle: todays.isEmpty ? "Nothing planned today" : "\(doneCount) of \(todays.count) completed") {
                HStack(spacing: 4) {
                    Image(systemName: "flame.fill").foregroundStyle(KColor.warning)
                    Text("\(streak.current)").fontWeight(.bold).monospacedDigit()
                    Text("day streak").foregroundStyle(KColor.textSecondary)
                }
                .font(.system(size: 12))
                .help("Consecutive days with at least one completed habit")
            }

            if habits.filter({ !$0.isArchived }).isEmpty {
                EmptyStateView(symbol: "checkmark.circle", title: "You haven't created any habits yet.",
                               actionTitle: "Create your first habit", compact: true) { appState.showNewHabit = true }
            } else if todays.isEmpty {
                EmptyStateView(symbol: "sun.max", title: "A rest day.", message: "None of your habits are planned for today.", compact: true)
            } else {
                VStack(spacing: 2) {
                    ForEach(todays) { habit in
                        let snapshot = byID[habit.id]
                        HabitTodayRow(habit: habit, streak: snapshot.map { StreakCalculator.streaks(for: $0, today: today, calendar: calendar).current } ?? 0)
                    }
                }
            }

            HStack {
                Spacer()
                LinkButton(title: "View all habits") { appState.navigate(to: .habits) }
            }
        }
        .kairoCard()
    }
}

private struct HabitTodayRow: View {
    let habit: Habit
    let streak: Int
    @Environment(AppState.self) private var appState

    var body: some View {
        let completion = habit.completion(on: .today)
        let done = completion?.isCompleted ?? false
        HStack(spacing: 10) {
            IconBadge(symbol: habit.icon, color: habit.habitColor.color, size: 28)
            VStack(alignment: .leading, spacing: 1) {
                Text(habit.name)
                    .font(KFont.bodyMedium)
                    .foregroundStyle(done ? KColor.textSecondary : KColor.textPrimary)
                    .lineLimit(1)
                if let target = habit.targetDescription {
                    Text("\(Formatting.number(completion?.completedValue ?? 0)) / \(target)")
                        .font(KFont.caption).foregroundStyle(KColor.textSecondary)
                } else if streak > 0 {
                    Text("\(Formatting.days(streak)) in a row").font(KFont.caption).foregroundStyle(KColor.textSecondary)
                }
            }
            Spacer(minLength: 8)
            HabitCheckControl(habit: habit, size: 20)
        }
        .padding(.horizontal, 8)
        .frame(minHeight: 40)
        .contentShape(Rectangle())
        .hoverHighlight()
        .onTapGesture(count: 2) { appState.openHabit(habit.id) }
        .contextMenu {
            Button("Open habit", systemImage: "arrow.up.right") { appState.openHabit(habit.id) }
        }
    }
}

// MARK: - Weekly progress

private struct WeeklyProgressCard: View {
    let snapshots: [HabitSnapshot]
    let today: DayKey

    var body: some View {
        let calendar = KairoCalendar.current
        let start = today.startOfWeek(calendar: calendar)
        let week = ContributionCalculator.contributions(habits: snapshots, range: DayRange(start: start, end: start.adding(days: 6, calendar: calendar)), today: today, calendar: calendar)
        let completed = week.reduce(0) { $0 + $1.completed }
        let planned = week.filter { !$0.isFuture }.reduce(0) { $0 + $1.planned }

        VStack(alignment: .leading, spacing: KSpacing.component) {
            CardHeader(title: "Weekly Progress", subtitle: "\(completed) habits completed this week") {
                if planned > 0 {
                    Text(Formatting.percent(Double(completed) / Double(planned)))
                        .font(.system(size: 13, weight: .semibold).monospacedDigit())
                        .foregroundStyle(KColor.textSecondary)
                        .help("Completion rate so far this week")
                }
            }
            if snapshots.isEmpty {
                EmptyStateView(symbol: "chart.bar", title: "Your week will take shape here.", compact: true)
            } else {
                WeeklyProgressChart(contributions: week)
                    .frame(height: 170)
            }
        }
        .kairoCard()
    }
}

// MARK: - Motivation

private struct MotivationCard: View {
    let snapshots: [HabitSnapshot]
    let today: DayKey

    @Environment(\.accentChoice) private var accent

    private static let quotes = [
        "We are what we repeatedly do.",
        "Small steps, taken daily, go a long way.",
        "Consistency beats intensity.",
        "Don't break the chain.",
        "Show up. Even on the hard days.",
        "Make it easy to start.",
        "The best time to begin was yesterday. The next best is now.",
    ]

    var body: some View {
        let c = ContributionCalculator.contribution(habits: snapshots, day: today, today: today, calendar: KairoCalendar.current)
        let quote = Self.quotes[abs(today.rawValue) % Self.quotes.count]
        VStack(alignment: .leading, spacing: KSpacing.standard) {
            FourPointStar()
                .fill(.white.opacity(0.9))
                .frame(width: 22, height: 22)
            Text(quote)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Text(progressMessage(c))
                .font(KFont.secondary)
                .foregroundStyle(.white.opacity(0.85))
        }
        .padding(KSpacing.card)
        .frame(maxWidth: .infinity, minHeight: 230, alignment: .topLeading)
        .background(
            ZStack(alignment: .bottomTrailing) {
                LinearGradient(colors: [accent.color, accent.color.opacity(0.75), KColor.secondaryAccent],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                FourPointStar().fill(.white.opacity(0.08)).frame(width: 160, height: 160).offset(x: 40, y: 40)
                FourPointStar().fill(.white.opacity(0.1)).frame(width: 60, height: 60).offset(x: -90, y: -40)
            }
            .clipShape(RoundedRectangle(cornerRadius: KRadius.card, style: .continuous))
        )
    }

    private func progressMessage(_ c: DayContribution) -> String {
        if c.planned == 0 { return "Nothing planned today — enjoy the rest." }
        if c.completed == c.planned { return "All \(c.planned) habits done today. Beautiful." }
        if c.completed == 0 { return "\(c.planned) habits planned today. Start with the easiest one." }
        return "\(c.completed) of \(c.planned) habits done today. Keep it going."
    }
}
