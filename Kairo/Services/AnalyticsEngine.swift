import Foundation

// MARK: - Snapshot

/// An immutable, SwiftData-free view of a habit and its history.
/// All calculations run on snapshots, which keeps them pure and testable and
/// guarantees the dashboard, habit pages and analytics agree.
nonisolated struct HabitSnapshot: Identifiable, Hashable, Sendable {
    let id: UUID
    let name: String
    let icon: String
    let color: String
    let startDay: DayKey
    /// First day the habit is no longer planned (the day it was archived).
    let endDay: DayKey?
    let frequency: HabitFrequency
    let completedDays: Set<DayKey>

    init(id: UUID = UUID(), name: String, icon: String = "star.fill", color: String = "purple",
         startDay: DayKey, endDay: DayKey? = nil, frequency: HabitFrequency = .daily, completedDays: Set<DayKey> = []) {
        self.id = id
        self.name = name
        self.icon = icon
        self.color = color
        self.startDay = startDay
        self.endDay = endDay
        self.frequency = frequency
        self.completedDays = completedDays
    }

    /// Planned = scheduled by the frequency while active, or actually completed.
    /// Counting completed days as planned means history is never lost when a
    /// habit's frequency changes or it is archived.
    func isPlanned(on day: DayKey, calendar: Calendar) -> Bool {
        if completedDays.contains(day) { return true }
        if let endDay, day >= endDay { return false }
        return frequency.isScheduled(on: day, startDay: startDay, calendar: calendar)
    }

    func isCompleted(on day: DayKey) -> Bool { completedDays.contains(day) }

    /// Earliest day that matters for this habit's history.
    var firstDay: DayKey { min(startDay, completedDays.min() ?? startDay) }
}

// MARK: - Contribution levels

nonisolated enum ContributionLevel: Int, Sendable, Comparable {
    /// No habit was planned that day. Never treated as a failure.
    case unscheduled = -1
    /// Habits were planned, none completed.
    case none = 0
    case low = 1
    case medium = 2
    case high = 3
    /// Every planned habit completed.
    case complete = 4

    /// Intensity from the share of planned habits completed:
    /// 0 → none, (0, ⅓] → low, (⅓, ⅔) → medium, [⅔, 1) → high, all → complete.
    /// Integer arithmetic avoids floating-point edge cases at the boundaries.
    static func from(completed: Int, planned: Int) -> ContributionLevel {
        guard planned > 0 else { return .unscheduled }
        guard completed > 0 else { return .none }
        if completed >= planned { return .complete }
        if completed * 3 <= planned { return .low }
        if completed * 3 < planned * 2 { return .medium }
        return .high
    }

    static func < (lhs: ContributionLevel, rhs: ContributionLevel) -> Bool { lhs.rawValue < rhs.rawValue }
}

nonisolated struct DayContribution: Hashable, Sendable, Identifiable {
    let day: DayKey
    let planned: Int
    let completed: Int
    let isFuture: Bool

    var id: DayKey { day }
    var level: ContributionLevel { isFuture ? .unscheduled : ContributionLevel.from(completed: completed, planned: planned) }
    var rate: Double? { planned > 0 ? Double(completed) / Double(planned) : nil }
}

// MARK: - Contribution calculator

nonisolated enum ContributionCalculator {
    /// Daily contributions for every day in `range`. Days after `today` are marked future.
    static func contributions(habits: [HabitSnapshot], range: DayRange, today: DayKey, calendar: Calendar) -> [DayContribution] {
        range.days(calendar: calendar).map { day in
            contribution(habits: habits, day: day, today: today, calendar: calendar)
        }
    }

    static func contribution(habits: [HabitSnapshot], day: DayKey, today: DayKey, calendar: Calendar) -> DayContribution {
        guard day <= today else { return DayContribution(day: day, planned: 0, completed: 0, isFuture: true) }
        var planned = 0, completed = 0
        for habit in habits where habit.isPlanned(on: day, calendar: calendar) {
            planned += 1
            if habit.isCompleted(on: day) { completed += 1 }
        }
        return DayContribution(day: day, planned: planned, completed: completed, isFuture: false)
    }
}

// MARK: - Streaks

nonisolated enum StreakCalculator {
    struct Result: Hashable, Sendable {
        var current: Int
        var longest: Int
    }

    /// Streak of consecutive *planned* days completed. Unplanned days are
    /// skipped (they neither extend nor break a streak). Today does not break
    /// a streak while it is still incomplete.
    static func streaks(for habit: HabitSnapshot, today: DayKey, calendar: Calendar) -> Result {
        var run = 0, longest = 0
        var day = habit.firstDay
        while day <= today {
            if habit.isPlanned(on: day, calendar: calendar) {
                if habit.isCompleted(on: day) {
                    run += 1
                    longest = max(longest, run)
                } else if day != today {
                    run = 0
                }
            }
            day = day.adding(days: 1, calendar: calendar)
        }
        return Result(current: run, longest: longest)
    }

    /// Overall activity streak: consecutive days (with something planned) on
    /// which at least one habit was completed.
    static func activityStreak(habits: [HabitSnapshot], today: DayKey, calendar: Calendar) -> Result {
        guard let first = habits.map(\.firstDay).min(), first <= today else { return Result(current: 0, longest: 0) }
        var run = 0, longest = 0
        for c in ContributionCalculator.contributions(habits: habits, range: DayRange(start: first, end: today), today: today, calendar: calendar) {
            guard c.planned > 0 else { continue }
            if c.completed > 0 {
                run += 1
                longest = max(longest, run)
            } else if c.day != today {
                run = 0
            }
        }
        return Result(current: run, longest: longest)
    }
}

// MARK: - Analytics

nonisolated enum AnalyticsPeriod: String, CaseIterable, Identifiable, Sendable {
    case week = "1W", month = "1M", quarter = "3M", year = "1Y", all = "All time"

    var id: String { rawValue }

    var dayCount: Int? {
        switch self {
        case .week: 7
        case .month: 30
        case .quarter: 90
        case .year: 365
        case .all: nil
        }
    }

    var comparisonLabel: String {
        switch self {
        case .week: "vs last week"
        case .month: "vs previous 30 days"
        case .quarter: "vs previous 90 days"
        case .year: "vs previous year"
        case .all: ""
        }
    }

    func range(habits: [HabitSnapshot], today: DayKey, calendar: Calendar) -> DayRange {
        if let dayCount { return DayRange.last(dayCount, endingAt: today, calendar: calendar) }
        let first = habits.map(\.firstDay).min() ?? today
        return DayRange(start: min(first, today), end: today)
    }
}

nonisolated struct PeriodSummary: Sendable {
    let range: DayRange
    let planned: Int
    let completed: Int
    let previousPlanned: Int
    let previousCompleted: Int

    var rate: Double? { planned > 0 ? Double(completed) / Double(planned) : nil }
    var previousRate: Double? { previousPlanned > 0 ? Double(previousCompleted) / Double(previousPlanned) : nil }

    /// Difference in completion rate (percentage points as a fraction).
    var rateChange: Double? {
        guard let rate, let previousRate else { return nil }
        return rate - previousRate
    }

    /// Relative change in completions vs the previous period.
    var completedChange: Double? {
        guard previousCompleted > 0 else { return nil }
        return Double(completed - previousCompleted) / Double(previousCompleted)
    }
}

nonisolated struct RatePoint: Identifiable, Hashable, Sendable {
    let day: DayKey
    let date: Date
    let rate: Double
    let completed: Int
    let planned: Int
    var id: DayKey { day }
}

nonisolated struct WeekdayTotal: Identifiable, Hashable, Sendable {
    let weekday: Int
    let label: String
    let completed: Int
    let planned: Int
    var id: Int { weekday }
    var rate: Double? { planned > 0 ? Double(completed) / Double(planned) : nil }
}

nonisolated struct HabitStats: Identifiable, Hashable, Sendable {
    let habit: HabitSnapshot
    let completed: Int
    let planned: Int
    let currentStreak: Int
    let longestStreak: Int
    var id: UUID { habit.id }
    var rate: Double? { planned > 0 ? Double(completed) / Double(planned) : nil }
}

nonisolated struct Insight: Identifiable, Hashable, Sendable {
    let symbol: String
    let text: String
    var id: String { text }
}

nonisolated enum AnalyticsEngine {
    static func summary(habits: [HabitSnapshot], range: DayRange, today: DayKey, calendar: Calendar, comparePrevious: Bool = true) -> PeriodSummary {
        let current = ContributionCalculator.contributions(habits: habits, range: range, today: today, calendar: calendar)
        var prevPlanned = 0, prevCompleted = 0
        if comparePrevious {
            let previous = ContributionCalculator.contributions(habits: habits, range: range.previous(calendar: calendar), today: today, calendar: calendar)
            prevPlanned = previous.reduce(0) { $0 + $1.planned }
            prevCompleted = previous.reduce(0) { $0 + $1.completed }
        }
        return PeriodSummary(
            range: range,
            planned: current.reduce(0) { $0 + $1.planned },
            completed: current.reduce(0) { $0 + $1.completed },
            previousPlanned: prevPlanned,
            previousCompleted: prevCompleted
        )
    }

    /// Daily completion rate for days that had something planned.
    /// Long ranges (> 120 days) are aggregated per week to stay readable.
    static func ratePoints(habits: [HabitSnapshot], range: DayRange, today: DayKey, calendar: Calendar) -> [RatePoint] {
        let daily = ContributionCalculator.contributions(habits: habits, range: range, today: today, calendar: calendar)
            // Today is still in progress, so it is left out of the trend line.
            .filter { !$0.isFuture && $0.planned > 0 && $0.day < today }
        if range.count(calendar: calendar) <= 120 {
            return daily.map { RatePoint(day: $0.day, date: $0.day.date(in: calendar), rate: $0.rate ?? 0, completed: $0.completed, planned: $0.planned) }
        }
        let grouped = Dictionary(grouping: daily) { $0.day.startOfWeek(calendar: calendar) }
        return grouped.keys.sorted().map { week in
            let days = grouped[week] ?? []
            let planned = days.reduce(0) { $0 + $1.planned }
            let completed = days.reduce(0) { $0 + $1.completed }
            return RatePoint(day: week, date: week.date(in: calendar), rate: planned > 0 ? Double(completed) / Double(planned) : 0, completed: completed, planned: planned)
        }
    }

    /// Completions per weekday across the range, ordered by the calendar's first weekday.
    static func weekdayTotals(habits: [HabitSnapshot], range: DayRange, today: DayKey, calendar: Calendar) -> [WeekdayTotal] {
        var completed = [Int: Int](), planned = [Int: Int]()
        for c in ContributionCalculator.contributions(habits: habits, range: range, today: today, calendar: calendar) where !c.isFuture {
            let w = c.day.weekday(calendar: calendar)
            completed[w, default: 0] += c.completed
            planned[w, default: 0] += c.planned
        }
        return KairoCalendar.orderedWeekdays(calendar: calendar).map {
            WeekdayTotal(weekday: $0, label: KairoCalendar.shortWeekdaySymbol($0, calendar: calendar),
                         completed: completed[$0] ?? 0, planned: planned[$0] ?? 0)
        }
    }

    /// Per-habit totals inside the range, plus all-time streaks.
    static func habitStats(habits: [HabitSnapshot], range: DayRange, today: DayKey, calendar: Calendar) -> [HabitStats] {
        let days = range.days(calendar: calendar).filter { $0 <= today }
        return habits.map { habit in
            var planned = 0, completed = 0
            for day in days where habit.isPlanned(on: day, calendar: calendar) {
                planned += 1
                if habit.isCompleted(on: day) { completed += 1 }
            }
            let streaks = StreakCalculator.streaks(for: habit, today: today, calendar: calendar)
            return HabitStats(habit: habit, completed: completed, planned: planned, currentStreak: streaks.current, longestStreak: streaks.longest)
        }
    }

    /// Plain-language insights. Each one is only produced when there is enough
    /// real data behind it; with too little history the list is empty.
    static func insights(habits: [HabitSnapshot], range: DayRange, today: DayKey, calendar: Calendar) -> [Insight] {
        let contributions = ContributionCalculator.contributions(habits: habits, range: range, today: today, calendar: calendar)
        let activeDays = contributions.filter { $0.planned > 0 }
        let totalCompleted = activeDays.reduce(0) { $0 + $1.completed }
        guard activeDays.count >= 14, totalCompleted >= 10 else { return [] }

        var result: [Insight] = []

        // Most consistent weekday (each weekday needs at least 2 planned days).
        let weekdays = weekdayTotals(habits: habits, range: range, today: today, calendar: calendar)
        let eligible = weekdays.filter { $0.planned >= 2 }
        if eligible.count >= 5, let best = eligible.max(by: { ($0.rate ?? 0) < ($1.rate ?? 0) }), let rate = best.rate, rate > 0 {
            let name = calendar.weekdaySymbols[best.weekday - 1]
            result.append(Insight(symbol: "calendar", text: "Your most consistent day is \(name), with \(Formatting.percentPlain(rate)) of habits completed."))
        }

        // Period-over-period change.
        let s = summary(habits: habits, range: range, today: today, calendar: calendar)
        if s.previousCompleted >= 5, let change = s.completedChange, abs(change) >= 0.05 {
            let pct = Int((abs(change) * 100).rounded())
            result.append(Insight(
                symbol: change > 0 ? "arrow.up.right" : "arrow.down.right",
                text: change > 0
                    ? "You completed \(pct)% more habits than in the previous period."
                    : "You completed \(pct)% fewer habits than in the previous period."
            ))
        }

        // Most consistent habit (needs at least 7 planned days).
        let stats = habitStats(habits: habits, range: range, today: today, calendar: calendar).filter { $0.planned >= 7 }
        if stats.count >= 2, let best = stats.max(by: { ($0.rate ?? 0) < ($1.rate ?? 0) }), let rate = best.rate, rate > 0 {
            result.append(Insight(symbol: "star", text: "\(best.habit.name) is your most consistent habit at \(Formatting.percentPlain(rate))."))
        }
        if stats.count >= 2, let weakest = stats.min(by: { ($0.rate ?? 0) < ($1.rate ?? 0) }), let rate = weakest.rate, rate < 0.5 {
            result.append(Insight(symbol: "lightbulb", text: "\(weakest.habit.name) is completed \(Formatting.percentPlain(rate)) of the time. A smaller target might help it stick."))
        }
        return result
    }
}

extension Formatting {
    nonisolated static func percentPlain(_ value: Double) -> String { "\(Int((value * 100).rounded()))%" }
}
