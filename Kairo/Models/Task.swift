import Foundation
import SwiftData

nonisolated enum TaskPriority: Int, CaseIterable, Identifiable, Codable, Sendable, Comparable {
    case low = 0, medium = 1, high = 2, urgent = 3

    var id: Int { rawValue }
    var title: String {
        switch self {
        case .low: "Low"
        case .medium: "Medium"
        case .high: "High"
        case .urgent: "Urgent"
        }
    }
    var symbol: String {
        switch self {
        case .low: "arrow.down"
        case .medium: "equal"
        case .high: "arrow.up"
        case .urgent: "exclamationmark.2"
        }
    }

    static func < (lhs: TaskPriority, rhs: TaskPriority) -> Bool { lhs.rawValue < rhs.rawValue }
}

nonisolated enum TaskStatus: String, CaseIterable, Identifiable, Codable, Sendable {
    case todo, inProgress, completed

    var id: String { rawValue }
    var title: String {
        switch self {
        case .todo: "To do"
        case .inProgress: "In progress"
        case .completed: "Completed"
        }
    }
}

nonisolated enum TaskRecurrence: String, CaseIterable, Identifiable, Codable, Sendable {
    case none, daily, weekdays, weekly, monthly

    var id: String { rawValue }
    var title: String {
        switch self {
        case .none: "Does not repeat"
        case .daily: "Every day"
        case .weekdays: "Every weekday"
        case .weekly: "Every week"
        case .monthly: "Every month"
        }
    }

    /// The next due day after `day` for this recurrence, or nil for `.none`.
    func nextDay(after day: DayKey, calendar: Calendar = KairoCalendar.current) -> DayKey? {
        switch self {
        case .none: return nil
        case .daily: return day.adding(days: 1, calendar: calendar)
        case .weekly: return day.adding(days: 7, calendar: calendar)
        case .monthly: return day.adding(months: 1, calendar: calendar)
        case .weekdays:
            var next = day.adding(days: 1, calendar: calendar)
            while [1, 7].contains(next.weekday(calendar: calendar)) { next = next.adding(days: 1, calendar: calendar) }
            return next
        }
    }
}

/// A to-do item. Named `TodoTask` so it never shadows Swift Concurrency's `Task`.
///
/// Units: `estimatedDuration` is in minutes (entered by the user);
/// `actualDuration` is in seconds (measured by the timer).
@Model
final class TodoTask {
    var id: UUID = UUID()
    var title: String = ""
    var details: String = ""
    var createdAt: Date = Date()
    var dueDate: Date?
    var completedAt: Date?
    var priorityRaw: Int = TaskPriority.medium.rawValue
    var statusRaw: String = TaskStatus.todo.rawValue
    var estimatedDuration: Int?
    var actualDuration: Int?
    var category: String?
    var notes: String = ""
    var reminderDate: Date?
    var recurrenceRaw: String = TaskRecurrence.none.rawValue

    @Relationship(deleteRule: .cascade, inverse: \TaskTimeSession.task)
    var sessions: [TaskTimeSession]? = []

    init(
        title: String,
        details: String = "",
        dueDate: Date? = nil,
        priority: TaskPriority = .medium,
        category: String? = nil,
        estimatedDuration: Int? = nil,
        notes: String = "",
        reminderDate: Date? = nil,
        recurrence: TaskRecurrence = .none
    ) {
        self.id = UUID()
        self.title = title
        self.details = details
        self.createdAt = Date()
        self.dueDate = dueDate
        self.priorityRaw = priority.rawValue
        self.category = category
        self.estimatedDuration = estimatedDuration
        self.notes = notes
        self.reminderDate = reminderDate
        self.recurrenceRaw = recurrence.rawValue
    }

    var priority: TaskPriority {
        get { TaskPriority(rawValue: priorityRaw) ?? .medium }
        set { priorityRaw = newValue.rawValue }
    }

    var status: TaskStatus {
        get { TaskStatus(rawValue: statusRaw) ?? .todo }
        set { statusRaw = newValue.rawValue }
    }

    var recurrence: TaskRecurrence {
        get { TaskRecurrence(rawValue: recurrenceRaw) ?? .none }
        set { recurrenceRaw = newValue.rawValue }
    }

    var isCompleted: Bool { status == .completed }

    var dueDay: DayKey? { dueDate.map { DayKey($0, calendar: KairoCalendar.current) } }

    func isOverdue(today: DayKey = .today) -> Bool {
        guard !isCompleted, let dueDay else { return false }
        return dueDay < today
    }

    var activeSession: TaskTimeSession? { sessions?.first { $0.endedAt == nil } }

    /// Total tracked time in seconds, including a running session.
    func trackedSeconds(now: Date = Date()) -> Int {
        TimerMath.totalSeconds((sessions ?? []).map { TimerMath.Interval(start: $0.startedAt, end: $0.endedAt) }, now: now)
    }
}
