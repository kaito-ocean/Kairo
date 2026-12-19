import Foundation
import SwiftData

/// A recurring behaviour the user wants to build.
///
/// Notes on the schema:
/// - Every stored property has a default value and there are no unique
///   constraints, so the schema stays compatible with a future CloudKit sync.
/// - `details` is the habit's description (`description` would clash with
///   `CustomStringConvertible` conventions).
/// - The frequency is stored as flat fields and exposed as `HabitFrequency`.
@Model
final class Habit {
    var id: UUID = UUID()
    var name: String = ""
    var details: String = ""
    var icon: String = "star.fill"
    var color: String = HabitColor.purple.rawValue
    var createdAt: Date = Date()
    var startDate: Date = Date()

    var frequencyKindRaw: String = HabitFrequency.Kind.daily.rawValue
    var frequencyWeekdays: [Int] = []
    var frequencyInterval: Int = 1

    /// Quantifiable target (e.g. 2 for "2 liters"). Nil for simple yes/no habits.
    var targetValue: Double?
    var targetUnit: String?

    /// Reminder time as minutes after midnight. Nil = no reminder.
    var reminderMinutes: Int?

    var isArchived: Bool = false
    var archivedAt: Date?
    var sortOrder: Int = 0

    @Relationship(deleteRule: .cascade, inverse: \HabitCompletion.habit)
    var completions: [HabitCompletion]? = []

    init(
        name: String,
        details: String = "",
        icon: String = "star.fill",
        color: String = HabitColor.purple.rawValue,
        startDate: Date = Date(),
        frequency: HabitFrequency = .daily,
        targetValue: Double? = nil,
        targetUnit: String? = nil,
        reminderMinutes: Int? = nil,
        sortOrder: Int = 0
    ) {
        self.id = UUID()
        self.name = name
        self.details = details
        self.icon = icon
        self.color = color
        self.createdAt = Date()
        self.startDate = startDate
        self.targetValue = targetValue
        self.targetUnit = targetUnit
        self.reminderMinutes = reminderMinutes
        self.sortOrder = sortOrder
        self.frequency = frequency
    }

    var frequency: HabitFrequency {
        get {
            switch HabitFrequency.Kind(rawValue: frequencyKindRaw) ?? .daily {
            case .daily: return .daily
            case .weekdays: return .weekdays(Set(frequencyWeekdays))
            case .interval: return .interval(max(frequencyInterval, 1))
            }
        }
        set {
            frequencyKindRaw = newValue.kind.rawValue
            switch newValue {
            case .daily:
                frequencyWeekdays = []
                frequencyInterval = 1
            case .weekdays(let set):
                frequencyWeekdays = set.sorted()
                frequencyInterval = 1
            case .interval(let n):
                frequencyWeekdays = []
                frequencyInterval = max(n, 1)
            }
        }
    }

    var isQuantifiable: Bool { (targetValue ?? 0) > 0 }

    var startDay: DayKey { DayKey(startDate, calendar: KairoCalendar.current) }

    var habitColor: HabitColor { HabitColor.named(color) }

    var sortedCompletions: [HabitCompletion] {
        (completions ?? []).sorted { $0.dayKey > $1.dayKey }
    }

    func completion(on day: DayKey) -> HabitCompletion? {
        completions?.first { $0.dayKey == day.rawValue }
    }

    func isCompleted(on day: DayKey) -> Bool { completion(on: day)?.isCompleted ?? false }

    /// "2 liters", "20 pages" …
    var targetDescription: String? {
        guard let targetValue, targetValue > 0 else { return nil }
        let unit = (targetUnit ?? "").trimmingCharacters(in: .whitespaces)
        return unit.isEmpty ? Formatting.number(targetValue) : "\(Formatting.number(targetValue)) \(unit)"
    }
}
