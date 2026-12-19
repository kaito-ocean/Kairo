import Foundation
import SwiftData

/// All habit mutations go through here, so every screen behaves the same way.
struct HabitService {
    let context: ModelContext

    // MARK: Snapshots

    /// Builds analysis snapshots. Completions are passed in separately (from a
    /// `@Query`) so views refresh whenever any completion changes.
    static func snapshots(habits: [Habit], completions: [HabitCompletion], calendar: Calendar = KairoCalendar.current) -> [HabitSnapshot] {
        var done: [UUID: Set<DayKey>] = [:]
        for c in completions where c.isCompleted {
            if let day = c.day { done[c.habitID, default: []].insert(day) }
        }
        return habits.map { snapshot(of: $0, completedDays: done[$0.id] ?? [], calendar: calendar) }
    }

    static func snapshot(of habit: Habit, completedDays: Set<DayKey>? = nil, calendar: Calendar = KairoCalendar.current) -> HabitSnapshot {
        let days = completedDays ?? Set((habit.completions ?? []).filter(\.isCompleted).compactMap(\.day))
        return HabitSnapshot(
            id: habit.id,
            name: habit.name,
            icon: habit.icon,
            color: habit.color,
            startDay: DayKey(habit.startDate, calendar: calendar),
            endDay: habit.isArchived ? habit.archivedAt.map { DayKey($0, calendar: calendar) } : nil,
            frequency: habit.frequency,
            completedDays: days
        )
    }

    // MARK: Create / update

    @discardableResult
    func create(from draft: HabitDraft, sortOrder: Int) -> Habit {
        let habit = Habit(name: draft.trimmedName, sortOrder: sortOrder)
        draft.apply(to: habit)
        context.insert(habit)
        save()
        return habit
    }

    func update(_ habit: Habit, from draft: HabitDraft) {
        draft.apply(to: habit)
        save()
    }

    // MARK: Completion

    /// Toggles a simple habit (or marks a quantifiable habit fully done / not done).
    func toggle(_ habit: Habit, on day: DayKey = .today) {
        guard day <= .today else { return }
        if let existing = habit.completion(on: day) {
            existing.isCompleted.toggle()
            if habit.isQuantifiable {
                existing.completedValue = existing.isCompleted ? habit.targetValue : nil
            }
            existing.completionDate = Date()
        } else {
            let completion = HabitCompletion(habit: habit, day: day,
                                             completedValue: habit.isQuantifiable ? habit.targetValue : nil,
                                             isCompleted: true)
            context.insert(completion)
        }
        save()
    }

    /// Logs progress for a quantifiable habit. Reaching the target completes it automatically.
    func setProgress(_ habit: Habit, value: Double, on day: DayKey = .today) {
        guard day <= .today, value.isFinite else { return }
        let clamped = max(0, value)
        let reached = habit.targetValue.map { $0 > 0 && clamped >= $0 } ?? (clamped > 0)
        if let existing = habit.completion(on: day) {
            existing.completedValue = clamped
            existing.isCompleted = reached
            existing.completionDate = Date()
        } else {
            context.insert(HabitCompletion(habit: habit, day: day, completedValue: clamped, isCompleted: reached))
        }
        save()
    }

    func setNotes(_ habit: Habit, notes: String, on day: DayKey) {
        let trimmed = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        if let existing = habit.completion(on: day) {
            existing.notes = trimmed.isEmpty ? nil : trimmed
        } else if !trimmed.isEmpty {
            context.insert(HabitCompletion(habit: habit, day: day, isCompleted: false, notes: trimmed))
        }
        save()
    }

    // MARK: Lifecycle

    func archive(_ habit: Habit) {
        habit.isArchived = true
        habit.archivedAt = Date()
        save()
    }

    func unarchive(_ habit: Habit) {
        habit.isArchived = false
        habit.archivedAt = nil
        save()
    }

    /// Permanently deletes the habit and its history (the UI confirms first and offers archiving instead).
    func delete(_ habit: Habit) {
        context.delete(habit)
        save()
    }

    @discardableResult
    func duplicate(_ habit: Habit, sortOrder: Int) -> Habit {
        let copy = Habit(
            name: "\(habit.name) copy",
            details: habit.details,
            icon: habit.icon,
            color: habit.color,
            startDate: Date(),
            frequency: habit.frequency,
            targetValue: habit.targetValue,
            targetUnit: habit.targetUnit,
            reminderMinutes: habit.reminderMinutes,
            sortOrder: sortOrder
        )
        context.insert(copy)
        save()
        return copy
    }

    func save() {
        do { try context.save() } catch { print("Kairo: failed to save habits – \(error)") }
    }
}

/// Editable form state for creating or editing a habit, with validation.
struct HabitDraft: Equatable {
    var name = ""
    var details = ""
    var icon = "drop.fill"
    var color = HabitColor.purple
    var frequencyKind = HabitFrequency.Kind.daily
    var weekdays: Set<Int> = [2, 3, 4, 5, 6]
    var interval = 2
    var isQuantifiable = false
    var targetValue: Double = 1
    var targetUnit = ""
    var reminderEnabled = false
    var reminderTime = Calendar.current.date(from: DateComponents(hour: 9, minute: 0)) ?? Date()
    var startDate = Date()

    init() {}

    init(habit: Habit) {
        name = habit.name
        details = habit.details
        icon = habit.icon
        color = habit.habitColor
        frequencyKind = habit.frequency.kind
        if case .weekdays(let set) = habit.frequency { weekdays = set }
        if case .interval(let n) = habit.frequency { interval = n }
        isQuantifiable = habit.isQuantifiable
        targetValue = habit.targetValue ?? 1
        targetUnit = habit.targetUnit ?? ""
        if let minutes = habit.reminderMinutes {
            reminderEnabled = true
            reminderTime = Calendar.current.date(from: DateComponents(hour: minutes / 60, minute: minutes % 60)) ?? reminderTime
        }
        startDate = habit.startDate
    }

    var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    var frequency: HabitFrequency {
        switch frequencyKind {
        case .daily: .daily
        case .weekdays: .weekdays(weekdays)
        case .interval: .interval(interval)
        }
    }

    /// Validation messages; empty means the draft can be saved.
    var problems: [String] {
        var result: [String] = []
        if trimmedName.isEmpty { result.append("Give your habit a name.") }
        if trimmedName.count > 80 { result.append("Keep the name under 80 characters.") }
        if !frequency.isValid {
            result.append(frequencyKind == .weekdays ? "Pick at least one day." : "Choose an interval between 1 and 365 days.")
        }
        if isQuantifiable && !(targetValue.isFinite && targetValue > 0 && targetValue < 1_000_000) {
            result.append("The target must be a number greater than zero.")
        }
        return result
    }

    var isValid: Bool { problems.isEmpty }

    func apply(to habit: Habit) {
        habit.name = trimmedName
        habit.details = details.trimmingCharacters(in: .whitespacesAndNewlines)
        habit.icon = icon
        habit.color = color.rawValue
        habit.frequency = frequency
        habit.startDate = KairoCalendar.current.startOfDay(for: startDate)
        if isQuantifiable && targetValue > 0 && targetValue.isFinite {
            habit.targetValue = targetValue
            let unit = targetUnit.trimmingCharacters(in: .whitespaces)
            habit.targetUnit = unit.isEmpty ? nil : unit
        } else {
            habit.targetValue = nil
            habit.targetUnit = nil
        }
        if reminderEnabled {
            let c = Calendar.current.dateComponents([.hour, .minute], from: reminderTime)
            habit.reminderMinutes = (c.hour ?? 9) * 60 + (c.minute ?? 0)
        } else {
            habit.reminderMinutes = nil
        }
    }
}
