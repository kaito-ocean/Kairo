import SwiftUI
import SwiftData

/// Popover shown when a day in a contribution graph is clicked: what was
/// planned, what got done, with the ability to log past days and jump to a habit.
struct DayDetailView: View {
    let day: DayKey
    var habitFilter: UUID? = nil

    @Environment(AppState.self) private var appState
    @Query(sort: \Habit.sortOrder) private var habits: [Habit]

    private var planned: [Habit] {
        let calendar = KairoCalendar.current
        return habits
            .filter { habitFilter == nil || $0.id == habitFilter }
            .filter { HabitService.snapshot(of: $0, calendar: calendar).isPlanned(on: day, calendar: calendar) }
    }

    var body: some View {
        let list = planned
        let done = list.filter { $0.isCompleted(on: day) }
        let open = list.filter { !$0.isCompleted(on: day) }

        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(Formatting.fullDay(day)).font(KFont.cardTitle)
                Text(list.isEmpty ? "No habits were planned." : "\(done.count) of \(list.count) habits completed")
                    .font(KFont.secondary).foregroundStyle(KColor.textSecondary)
            }
            if !list.isEmpty {
                ProgressView(value: Double(done.count), total: Double(max(list.count, 1)))
            }
            if !done.isEmpty { section("Completed", done) }
            if !open.isEmpty { section("Not completed", open) }
        }
        .padding(16)
        .frame(width: 300)
    }

    private func section(_ title: String, _ items: [Habit]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title.uppercased())
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(KColor.textTertiary)
            ForEach(items) { habit in
                HStack(spacing: 8) {
                    HabitCheckControl(habit: habit, day: day, size: 18)
                    IconBadge(symbol: habit.icon, color: habit.habitColor.color, size: 22)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(habit.name).font(KFont.body).lineLimit(1)
                        if let c = habit.completion(on: day), let value = c.completedValue, let target = habit.targetDescription {
                            Text("\(Formatting.number(value)) / \(target)").font(KFont.caption).foregroundStyle(KColor.textSecondary)
                        }
                    }
                    Spacer()
                    Button { appState.openHabit(habit.id) } label: {
                        Image(systemName: "arrow.up.right").font(.system(size: 10, weight: .semibold))
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(KColor.textSecondary)
                    .help("Open \(habit.name)")
                }
                .padding(.vertical, 3)
            }
        }
    }
}
