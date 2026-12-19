import Testing
import Foundation
import SwiftData
@testable import Kairo

/// Exercises the services against a real (in-memory) SwiftData store.
@Suite("Persistence and services", .serialized)
@MainActor
struct PersistenceTests {
    let container = PersistenceController.makeContainer(inMemory: true)
    var context: ModelContext { container.mainContext }

    private func makeHabit(_ name: String = "Water", target: Double? = nil) -> Habit {
        var draft = HabitDraft()
        draft.name = name
        draft.startDate = Date().addingTimeInterval(-86_400 * 10)
        if let target {
            draft.isQuantifiable = true
            draft.targetValue = target
            draft.targetUnit = "liters"
        }
        return HabitService(context: context).create(from: draft, sortOrder: 0)
    }

    @Test func togglingCreatesAndFlipsACompletion() throws {
        let habit = makeHabit()
        let service = HabitService(context: context)
        service.toggle(habit)
        #expect(habit.isCompleted(on: .today))
        service.toggle(habit)
        #expect(!habit.isCompleted(on: .today))
        // The record is kept (not deleted) so history is never silently lost.
        #expect(try context.fetch(FetchDescriptor<HabitCompletion>()).count == 1)
    }

    @Test func futureDaysCannotBeCompleted() {
        let habit = makeHabit()
        HabitService(context: context).toggle(habit, on: DayKey.today.adding(days: 1))
        #expect(habit.completions?.isEmpty ?? true)
    }

    @Test("Reaching a quantifiable target completes the habit")
    func quantifiableAutoComplete() {
        let habit = makeHabit(target: 2)
        let service = HabitService(context: context)
        service.setProgress(habit, value: 1.5)
        #expect(!habit.isCompleted(on: .today))
        #expect(habit.completion(on: .today)?.completedValue == 1.5)
        service.setProgress(habit, value: 2)
        #expect(habit.isCompleted(on: .today))
        service.setProgress(habit, value: -3)
        #expect(habit.completion(on: .today)?.completedValue == 0)
    }

    @Test func draftValidation() {
        var draft = HabitDraft()
        #expect(!draft.isValid)
        draft.name = "  Read  "
        #expect(draft.isValid && draft.trimmedName == "Read")
        draft.isQuantifiable = true
        draft.targetValue = 0
        #expect(!draft.isValid)
        draft.targetValue = .nan
        #expect(!draft.isValid)
        draft.targetValue = 20
        draft.frequencyKind = .weekdays
        draft.weekdays = []
        #expect(!draft.isValid)
    }

    @Test func snapshotsIgnoreIncompleteRecords() {
        let habit = makeHabit(target: 2)
        HabitService(context: context).setProgress(habit, value: 1)
        let completions = (try? context.fetch(FetchDescriptor<HabitCompletion>())) ?? []
        let snapshot = HabitService.snapshots(habits: [habit], completions: completions).first
        #expect(snapshot?.completedDays.isEmpty == true)
    }

    @Test("Timer: start, pause, resume, finish")
    func taskTimer() throws {
        let service = TaskService(context: context)
        let task = try #require(service.quickAdd(title: "Write report", dueToday: true))
        let t0 = Date(timeIntervalSince1970: 2_000_000)
        service.startTimer(task, now: t0)
        #expect(task.status == .inProgress && task.activeSession != nil)
        service.pauseTimer(task, now: t0.addingTimeInterval(600))
        #expect(task.activeSession == nil && task.actualDuration == 600)
        service.startTimer(task, now: t0.addingTimeInterval(1_000))
        // An open session keeps counting from its stored start, so app restarts lose nothing.
        #expect(task.trackedSeconds(now: t0.addingTimeInterval(1_300)) == 900)
        service.finishTimer(task, now: t0.addingTimeInterval(1_400))
        #expect(task.isCompleted && task.actualDuration == 1_000)
        #expect(task.sessions?.count == 2)
    }

    @Test("Only one task is timed at a time")
    func singleActiveTimer() throws {
        let service = TaskService(context: context)
        let a = try #require(service.quickAdd(title: "A", dueToday: false))
        let b = try #require(service.quickAdd(title: "B", dueToday: false))
        let t0 = Date(timeIntervalSince1970: 3_000_000)
        service.startTimer(a, now: t0)
        service.startTimer(b, now: t0.addingTimeInterval(120))
        #expect(a.activeSession == nil && a.actualDuration == 120)
        #expect(b.activeSession != nil)
    }

    @Test("Completing a recurring task schedules the next one exactly once")
    func recurringTask() throws {
        var draft = TaskDraft(dueToday: true)
        draft.title = "Stand-up notes"
        draft.recurrence = .daily
        let service = TaskService(context: context)
        let task = service.create(from: draft)
        service.toggleCompletion(task)
        service.toggleCompletion(task)
        service.toggleCompletion(task)
        let all = try context.fetch(FetchDescriptor<TodoTask>())
        #expect(all.count == 2)
        let next = try #require(all.first { $0.id != task.id })
        #expect(next.dueDay == DayKey.today.adding(days: 1) && next.recurrence == .daily)
    }

    @Test func taskFilters() throws {
        let service = TaskService(context: context)
        let today = try #require(service.quickAdd(title: "Today", dueToday: true))
        let overdue = try #require(service.quickAdd(title: "Overdue", dueToday: false))
        overdue.dueDate = DayKey.today.adding(days: -2).date()
        let later = try #require(service.quickAdd(title: "Later", dueToday: false))
        later.dueDate = DayKey.today.adding(days: 3).date()
        #expect(TaskFilter.today.matches(today) && TaskFilter.today.matches(overdue) && !TaskFilter.today.matches(later))
        #expect(TaskFilter.upcoming.matches(later))
        #expect(overdue.isOverdue())
        service.toggleCompletion(today)
        #expect(TaskFilter.today.matches(today) && TaskFilter.completed.matches(today) && !TaskFilter.all.matches(today))
    }

    @Test("Export, then restore into an empty store, preserves everything")
    func exportRestoreRoundTrip() throws {
        let habit = makeHabit(target: 2)
        HabitService(context: context).setProgress(habit, value: 2)
        HabitService(context: context).setNotes(habit, notes: "felt great", on: .today)
        _ = TaskService(context: context).quickAdd(title: "Task, with \"quotes\"", dueToday: true)

        let data = try DataTransferService(context: context).exportJSON()
        let archive = try DataTransferService.decode(data)
        #expect(archive.habits.count == 1 && archive.tasks.count == 1)

        // Keep the container alive: a ModelContext does not retain its container.
        let otherContainer = PersistenceController.makeContainer(inMemory: true)
        let other = otherContainer.mainContext
        let result = try DataTransferService(context: other).restore(archive)
        #expect(result.habits == 1 && result.completions == 1 && result.tasks == 1)
        let restored = try #require(try other.fetch(FetchDescriptor<Habit>()).first)
        #expect(restored.id == habit.id)
        #expect(restored.completion(on: .today)?.notes == "felt great")
        #expect(restored.isCompleted(on: .today))

        // Importing the same archive again skips existing items instead of duplicating them.
        let again = try DataTransferService(context: other).importArchive(archive)
        #expect(again.habits == 0 && again.skipped == 2)

        let csv = try DataTransferService(context: context).tasksCSV()
        #expect(csv.contains("\"Task, with \"\"quotes\"\"\""))
    }

    @Test func rejectsNonKairoFiles() {
        #expect(throws: DataTransferError.self) { try DataTransferService.decode(Data("{\"hello\":1}".utf8)) }
    }

    @Test func resetDeletesEverything() throws {
        _ = makeHabit()
        _ = TaskService(context: context).quickAdd(title: "x", dueToday: false)
        try DataTransferService(context: context).resetAll()
        #expect(try context.fetch(FetchDescriptor<Habit>()).isEmpty)
        #expect(try context.fetch(FetchDescriptor<TodoTask>()).isEmpty)
    }
}
