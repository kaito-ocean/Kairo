import Foundation

/// How often a habit is planned.
nonisolated enum HabitFrequency: Hashable, Codable, Sendable {
    /// Every day.
    case daily
    /// Specific weekdays (Calendar weekday numbers, 1 = Sunday … 7 = Saturday).
    case weekdays(Set<Int>)
    /// Custom schedule: every N days, counted from the habit's start date.
    case interval(Int)

    enum Kind: String, CaseIterable, Identifiable, Codable, Sendable {
        case daily, weekdays, interval
        var id: String { rawValue }
        var title: String {
            switch self {
            case .daily: "Every day"
            case .weekdays: "Specific days"
            case .interval: "Custom schedule"
            }
        }
    }

    var kind: Kind {
        switch self {
        case .daily: .daily
        case .weekdays: .weekdays
        case .interval: .interval
        }
    }

    /// Whether the habit is planned on `day`, given the day it started.
    /// Days before the start are never scheduled.
    func isScheduled(on day: DayKey, startDay: DayKey, calendar: Calendar = KairoCalendar.current) -> Bool {
        guard day >= startDay else { return false }
        switch self {
        case .daily:
            return true
        case .weekdays(let set):
            return set.contains(day.weekday(calendar: calendar))
        case .interval(let n):
            let step = max(n, 1)
            return startDay.days(to: day, calendar: calendar) % step == 0
        }
    }

    /// Human readable summary, e.g. "Mon, Wed, Fri" or "Every 3 days".
    func summary(calendar: Calendar = KairoCalendar.current) -> String {
        switch self {
        case .daily:
            return "Every day"
        case .weekdays(let set):
            if set.count == 7 { return "Every day" }
            if set == [2, 3, 4, 5, 6] { return "Weekdays" }
            if set == [1, 7] { return "Weekends" }
            return KairoCalendar.orderedWeekdays(calendar: calendar)
                .filter(set.contains)
                .map { KairoCalendar.shortWeekdaySymbol($0, calendar: calendar) }
                .joined(separator: ", ")
        case .interval(let n):
            return n <= 1 ? "Every day" : "Every \(n) days"
        }
    }

    /// Whether the definition is usable (e.g. at least one weekday picked).
    var isValid: Bool {
        switch self {
        case .daily: true
        case .weekdays(let set): !set.isEmpty && set.allSatisfy { (1...7).contains($0) }
        case .interval(let n): (1...365).contains(n)
        }
    }
}
