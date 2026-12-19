import Foundation
import SwiftData

/// One day's record for one habit.
///
/// `dayKey` (yyyymmdd in the user's calendar at the time of logging) is the
/// authoritative day; `completionDate` keeps the exact timestamp. Keying by
/// day means time-zone changes never move history to another day.
@Model
final class HabitCompletion {
    #Index<HabitCompletion>([\.dayKey], [\.habitID])

    var id: UUID = UUID()
    var habitID: UUID = UUID()
    var completionDate: Date = Date()
    var dayKey: Int = 0
    /// Logged amount for quantifiable habits (e.g. 1.5 liters).
    var completedValue: Double?
    var isCompleted: Bool = false
    var notes: String?

    var habit: Habit?

    init(habit: Habit, day: DayKey, completedValue: Double? = nil, isCompleted: Bool, notes: String? = nil, at date: Date = Date()) {
        self.id = UUID()
        self.habitID = habit.id
        self.habit = habit
        self.dayKey = day.rawValue
        self.completionDate = date
        self.completedValue = completedValue
        self.isCompleted = isCompleted
        self.notes = notes
    }

    var day: DayKey? { DayKey(rawValue: dayKey) }
}
