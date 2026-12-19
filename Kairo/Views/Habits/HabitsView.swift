import SwiftUI
import SwiftData

struct HabitsView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var context
    @Query(sort: \Habit.sortOrder) private var habits: [Habit]
    @Query private var completions: [HabitCompletion]

    @State private var showArchived = false
    @State private var editing: Habit?
    @State private var deleting: Habit?

    var body: some View {
        Group {
            if let id = appState.habitDetailID, let habit = habits.first(where: { $0.id == id }) {
                HabitDetailView(habit: habit, completions: completions)
                    .transition(.move(edge: .trailing).combined(with: .opacity))
            } else {
                list
                    .transition(.move(edge: .leading).combined(with: .opacity))
            }
        }
        .sheet(item: $editing) { habit in HabitEditorSheet(habit: habit) }
        .alert("Delete “\(deleting?.name ?? "")”?", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } })) {
            Button("Archive Instead") { if let h = deleting { HabitService(context: context).archive(h) }; deleting = nil }
            Button("Delete Habit and History", role: .destructive) {
                if let h = deleting { withAnimation { HabitService(context: context).delete(h) } }
                deleting = nil
            }
            Button("Cancel", role: .cancel) { deleting = nil }
        } message: {
            Text("Deleting removes this habit and all of its completion history permanently. Archiving hides it but keeps your history.")
        }
    }

    private var list: some View {
        let calendar = KairoCalendar.current
        let today = DayKey.today
        let snapshots = HabitService.snapshots(habits: habits, completions: completions, calendar: calendar)
        let active = habits.filter { !$0.isArchived }
        let archived = habits.filter(\.isArchived)
        let shown = showArchived ? archived : active
        let range = DayRange.last(30, endingAt: today, calendar: calendar)
        let stats = Dictionary(uniqueKeysWithValues: AnalyticsEngine.habitStats(habits: snapshots, range: range, today: today, calendar: calendar).map { ($0.id, $0) })
        let activeIDs = Set(active.map(\.id))
        let activeSnapshots = snapshots.filter { activeIDs.contains($0.id) }

        return ScrollView {
            VStack(alignment: .leading, spacing: KSpacing.section) {
                PageHeader(title: "Habits", subtitle: "Build better habits, one day at a time.") {
                    Button { appState.showNewHabit = true } label: { Label("New Habit", systemImage: "plus") }
                        .buttonStyle(PrimaryButtonStyle())
                        .help("Create a habit (⇧⌘N)")
                }

                summaryCards(active: active, snapshots: activeSnapshots, stats: stats, range: range, today: today)

                HStack {
                    SegmentedTabs(options: [false, true], selection: $showArchived,
                                  title: { $0 ? "Archived" : "Active" },
                                  count: { $0 ? archived.count : active.count })
                    Spacer()
                }

                if shown.isEmpty {
                    Group {
                        if showArchived {
                            EmptyStateView(symbol: "archivebox", title: "No archived habits.",
                                           message: "Archived habits keep their history but stop appearing in your day.")
                        } else {
                            EmptyStateView(symbol: "checkmark.circle", title: "You haven't created any habits yet.",
                                           message: "Start with something small you can do every day.",
                                           actionTitle: "Create your first habit") { appState.showNewHabit = true }
                        }
                    }
                    .kairoCard()
                } else {
                    LazyVStack(spacing: KSpacing.standard) {
                        ForEach(shown) { habit in
                            HabitCard(
                                habit: habit,
                                stats: stats[habit.id],
                                onOpen: { appState.openHabit(habit.id) },
                                onEdit: { editing = habit },
                                onDuplicate: { withAnimation { _ = HabitService(context: context).duplicate(habit, sortOrder: (habits.map(\.sortOrder).max() ?? 0) + 1) } },
                                onArchiveToggle: {
                                    withAnimation {
                                        if habit.isArchived { HabitService(context: context).unarchive(habit) } else { HabitService(context: context).archive(habit) }
                                    }
                                },
                                onDelete: { deleting = habit }
                            )
                            .transition(.opacity.combined(with: .scale(scale: 0.98)))
                        }
                    }
                    .animation(.easeInOut(duration: 0.25), value: shown.map(\.id))
                }
            }
            .padding(KLayout.pagePadding)
            .frame(maxWidth: KLayout.maxContentWidth)
            .frame(maxWidth: .infinity)
        }
        .defaultScrollAnchor(.top)
    }

    private func summaryCards(active: [Habit], snapshots: [HabitSnapshot], stats: [UUID: HabitStats], range: DayRange, today: DayKey) -> some View {
        let calendar = KairoCalendar.current
        let todayContribution = ContributionCalculator.contribution(habits: snapshots, day: today, today: today, calendar: calendar)
        let best = snapshots.compactMap { stats[$0.id] }.max { $0.currentStreak < $1.currentStreak }
        let summary = AnalyticsEngine.summary(habits: snapshots, range: range, today: today, calendar: calendar)

        return HStack(spacing: KSpacing.standard) {
            StatisticCard(symbol: "square.stack.3d.up.fill", label: "Active habits", value: "\(active.count)",
                          footnote: active.isEmpty ? "Create one to begin" : "\(snapshots.filter { $0.isPlanned(on: today, calendar: calendar) }.count) planned today")
            StatisticCard(symbol: "checkmark.circle.fill", label: "Completed today",
                          value: "\(todayContribution.completed)/\(todayContribution.planned)", tint: KColor.success,
                          footnote: todayContribution.planned == 0 ? "Nothing planned" : Formatting.percent(todayContribution.rate) + " of today's plan")
            StatisticCard(symbol: "flame.fill", label: "Current best streak",
                          value: Formatting.days(best?.currentStreak ?? 0), tint: KColor.warning,
                          footnote: (best?.currentStreak ?? 0) > 0 ? best?.habit.name : "Complete a habit to start one")
            StatisticCard(symbol: "chart.line.uptrend.xyaxis", label: "Completion rate (30d)",
                          value: Formatting.percent(summary.rate), tint: KColor.secondaryAccent,
                          change: summary.rateChange, changeSuffix: "vs prior 30d", changeIsPoints: true,
                          footnote: summary.planned == 0 ? "No data yet" : nil)
        }
    }
}
