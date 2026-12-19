import Foundation
import SwiftData

/// All task mutations, including the focus timer.
struct TaskService {
    let context: ModelContext

    // MARK: Create / update

    @discardableResult
    func create(from draft: TaskDraft) -> TodoTask {
        let task = TodoTask(title: draft.trimmedTitle)
        draft.apply(to: task)
        context.insert(task)
        save()
        return task
    }

    /// Quick add from a single line of text.
    @discardableResult
    func quickAdd(title: String, dueToday: Bool) -> TodoTask? {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let task = TodoTask(title: trimmed, dueDate: dueToday ? KairoCalendar.current.startOfDay(for: Date()) : nil)
        context.insert(task)
        save()
        return task
    }

    func update(_ task: TodoTask, from draft: TaskDraft) {
        draft.apply(to: task)
        save()
    }

    // MARK: Completion

    func toggleCompletion(_ task: TodoTask, now: Date = Date()) {
        if task.isCompleted {
            task.status = .todo
            task.completedAt = nil
        } else {
            complete(task, now: now)
        }
        save()
    }

    func complete(_ task: TodoTask, now: Date = Date()) {
        task.activeSession?.end(at: now)
        task.status = .completed
        task.completedAt = now
        if !(task.sessions ?? []).isEmpty { task.actualDuration = task.trackedSeconds(now: now) }
        scheduleNextOccurrence(of: task)
    }

    /// Recurring tasks spawn their next instance when completed.
    private func scheduleNextOccurrence(of task: TodoTask) {
        guard task.recurrence != .none else { return }
        let calendar = KairoCalendar.current
        let base = task.dueDay ?? .today
        guard let nextDay = task.recurrence.nextDay(after: base, calendar: calendar) else { return }
        let next = TodoTask(
            title: task.title,
            details: task.details,
            dueDate: nextDay.date(in: calendar),
            priority: task.priority,
            category: task.category,
            estimatedDuration: task.estimatedDuration,
            notes: "",
            reminderDate: nil,
            recurrence: task.recurrence
        )
        // The recurrence moves to the new instance so completing/uncompleting the old one twice cannot spawn duplicates.
        task.recurrence = .none
        context.insert(next)
    }

    func setStatus(_ task: TodoTask, _ status: TaskStatus) {
        switch status {
        case .completed:
            if !task.isCompleted { complete(task) }
        case .todo, .inProgress:
            task.status = status
            task.completedAt = nil
        }
        save()
    }

    // MARK: Timer

    /// Starts (or resumes) the timer. Only one task can be timed at a time.
    func startTimer(_ task: TodoTask, now: Date = Date()) {
        guard task.activeSession == nil else { return }
        let running = (try? context.fetch(FetchDescriptor<TaskTimeSession>(predicate: #Predicate { $0.endedAt == nil }))) ?? []
        for session in running {
            session.end(at: now)
            if let other = session.task { other.actualDuration = other.trackedSeconds(now: now) }
        }
        context.insert(TaskTimeSession(task: task, startedAt: now))
        if task.isCompleted { task.completedAt = nil }
        task.status = .inProgress
        save()
    }

    func pauseTimer(_ task: TodoTask, now: Date = Date()) {
        guard let session = task.activeSession else { return }
        session.end(at: now)
        task.actualDuration = task.trackedSeconds(now: now)
        save()
    }

    /// Stops the timer, saves the actual duration and completes the task.
    func finishTimer(_ task: TodoTask, now: Date = Date()) {
        task.activeSession?.end(at: now)
        task.actualDuration = task.trackedSeconds(now: now)
        if !task.isCompleted { complete(task, now: now) }
        save()
    }

    // MARK: Lifecycle

    func delete(_ task: TodoTask) {
        context.delete(task)
        save()
    }

    @discardableResult
    func duplicate(_ task: TodoTask) -> TodoTask {
        let copy = TodoTask(
            title: task.title,
            details: task.details,
            dueDate: task.dueDate,
            priority: task.priority,
            category: task.category,
            estimatedDuration: task.estimatedDuration,
            notes: task.notes,
            reminderDate: nil,
            recurrence: task.recurrence
        )
        context.insert(copy)
        save()
        return copy
    }

    func save() {
        do { try context.save() } catch { print("Kairo: failed to save tasks – \(error)") }
    }
}

/// Task filters shared by the Tasks page and the dashboard.
enum TaskFilter: String, CaseIterable, Identifiable {
    case all, today, upcoming, completed

    var id: String { rawValue }
    var title: String {
        switch self {
        case .all: "All"
        case .today: "Today"
        case .upcoming: "Upcoming"
        case .completed: "Completed"
        }
    }

    /// - all: every open task
    /// - today: open tasks due today or overdue, plus tasks finished today
    /// - upcoming: open tasks due after today
    /// - completed: finished tasks
    func matches(_ task: TodoTask, today: DayKey = .today) -> Bool {
        let calendar = KairoCalendar.current
        switch self {
        case .all:
            return !task.isCompleted
        case .today:
            if task.isCompleted {
                return task.completedAt.map { DayKey($0, calendar: calendar) == today } ?? false
            }
            return task.dueDay.map { $0 <= today } ?? false
        case .upcoming:
            return !task.isCompleted && (task.dueDay.map { $0 > today } ?? false)
        case .completed:
            return task.isCompleted
        }
    }

    /// Sort: open before done, then overdue/earliest due, then priority, then newest.
    static func sort(_ a: TodoTask, _ b: TodoTask) -> Bool {
        if a.isCompleted != b.isCompleted { return !a.isCompleted }
        if a.isCompleted { return (a.completedAt ?? .distantPast) > (b.completedAt ?? .distantPast) }
        switch (a.dueDate, b.dueDate) {
        case let (x?, y?) where DayKey(x) != DayKey(y): return x < y
        case (.some, nil): return true
        case (nil, .some): return false
        default: break
        }
        if a.priority != b.priority { return a.priority > b.priority }
        return a.createdAt > b.createdAt
    }
}

/// Editable form state for creating or editing a task.
struct TaskDraft: Equatable {
    var title = ""
    var details = ""
    var hasDueDate = false
    var dueDate = Date()
    var priority = TaskPriority.medium
    var category = ""
    var hasEstimate = false
    var estimatedMinutes = 30
    var hasReminder = false
    var reminderDate = Date().addingTimeInterval(3600)
    var recurrence = TaskRecurrence.none
    var notes = ""

    init(dueToday: Bool = false) {
        hasDueDate = dueToday
    }

    init(task: TodoTask) {
        title = task.title
        details = task.details
        hasDueDate = task.dueDate != nil
        dueDate = task.dueDate ?? Date()
        priority = task.priority
        category = task.category ?? ""
        hasEstimate = task.estimatedDuration != nil
        estimatedMinutes = task.estimatedDuration ?? 30
        hasReminder = task.reminderDate != nil
        reminderDate = task.reminderDate ?? reminderDate
        recurrence = task.recurrence
        notes = task.notes
    }

    var trimmedTitle: String { title.trimmingCharacters(in: .whitespacesAndNewlines) }

    var problems: [String] {
        var result: [String] = []
        if trimmedTitle.isEmpty { result.append("Give your task a title.") }
        if hasEstimate && !(1...1440).contains(estimatedMinutes) { result.append("Estimates must be between 1 minute and 24 hours.") }
        if recurrence != .none && !hasDueDate { result.append("Repeating tasks need a due date.") }
        return result
    }

    var isValid: Bool { problems.isEmpty }

    func apply(to task: TodoTask) {
        task.title = trimmedTitle
        task.details = details.trimmingCharacters(in: .whitespacesAndNewlines)
        task.dueDate = hasDueDate ? KairoCalendar.current.startOfDay(for: dueDate) : nil
        task.priority = priority
        let cat = category.trimmingCharacters(in: .whitespacesAndNewlines)
        task.category = cat.isEmpty ? nil : cat
        task.estimatedDuration = hasEstimate ? estimatedMinutes : nil
        task.reminderDate = hasReminder ? reminderDate : nil
        task.recurrence = hasDueDate ? recurrence : .none
        task.notes = notes
    }
}
