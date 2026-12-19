import Foundation
import SwiftData

/// Portable representation of all Kairo data, used for export, import, backup and restore.
nonisolated struct KairoArchive: Codable, Sendable {
    struct CompletionRecord: Codable, Sendable {
        var id: UUID
        var dayKey: Int
        var completionDate: Date
        var completedValue: Double?
        var isCompleted: Bool
        var notes: String?
    }

    struct HabitRecord: Codable, Sendable {
        var id: UUID
        var name: String
        var details: String
        var icon: String
        var color: String
        var createdAt: Date
        var startDate: Date
        var frequency: HabitFrequency
        var targetValue: Double?
        var targetUnit: String?
        var reminderMinutes: Int?
        var isArchived: Bool
        var archivedAt: Date?
        var sortOrder: Int
        var completions: [CompletionRecord]
    }

    struct SessionRecord: Codable, Sendable {
        var id: UUID
        var startedAt: Date
        var endedAt: Date?
        var duration: Int
    }

    struct TaskRecord: Codable, Sendable {
        var id: UUID
        var title: String
        var details: String
        var createdAt: Date
        var dueDate: Date?
        var completedAt: Date?
        var priority: TaskPriority
        var status: TaskStatus
        var estimatedDuration: Int?
        var actualDuration: Int?
        var category: String?
        var notes: String
        var reminderDate: Date?
        var recurrence: TaskRecurrence
        var sessions: [SessionRecord]
    }

    var format = "kairo-archive"
    var version = 1
    var exportedAt = Date()
    var habits: [HabitRecord]
    var tasks: [TaskRecord]
}

enum DataTransferError: LocalizedError {
    case notKairoArchive
    case unsupportedVersion(Int)

    var errorDescription: String? {
        switch self {
        case .notKairoArchive: "This file is not a Kairo export or backup."
        case .unsupportedVersion(let v): "This file was made by a newer version of Kairo (format \(v))."
        }
    }
}

struct DataTransferService {
    let context: ModelContext

    struct ImportResult {
        var habits = 0
        var completions = 0
        var tasks = 0
        var skipped = 0
    }

    // MARK: Export

    func makeArchive() throws -> KairoArchive {
        let habits = try context.fetch(FetchDescriptor<Habit>(sortBy: [SortDescriptor(\.sortOrder)]))
        let tasks = try context.fetch(FetchDescriptor<TodoTask>(sortBy: [SortDescriptor(\.createdAt)]))
        return KairoArchive(
            habits: habits.map { h in
                KairoArchive.HabitRecord(
                    id: h.id, name: h.name, details: h.details, icon: h.icon, color: h.color,
                    createdAt: h.createdAt, startDate: h.startDate, frequency: h.frequency,
                    targetValue: h.targetValue, targetUnit: h.targetUnit, reminderMinutes: h.reminderMinutes,
                    isArchived: h.isArchived, archivedAt: h.archivedAt, sortOrder: h.sortOrder,
                    completions: (h.completions ?? []).sorted { $0.dayKey < $1.dayKey }.map {
                        KairoArchive.CompletionRecord(id: $0.id, dayKey: $0.dayKey, completionDate: $0.completionDate,
                                                      completedValue: $0.completedValue, isCompleted: $0.isCompleted, notes: $0.notes)
                    }
                )
            },
            tasks: tasks.map { t in
                KairoArchive.TaskRecord(
                    id: t.id, title: t.title, details: t.details, createdAt: t.createdAt, dueDate: t.dueDate,
                    completedAt: t.completedAt, priority: t.priority, status: t.status,
                    estimatedDuration: t.estimatedDuration, actualDuration: t.actualDuration, category: t.category,
                    notes: t.notes, reminderDate: t.reminderDate, recurrence: t.recurrence,
                    sessions: (t.sessions ?? []).sorted { $0.startedAt < $1.startedAt }.map {
                        KairoArchive.SessionRecord(id: $0.id, startedAt: $0.startedAt, endedAt: $0.endedAt, duration: $0.duration)
                    }
                )
            }
        )
    }

    func exportJSON() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(makeArchive())
    }

    /// Habit history as CSV: one row per logged day.
    func habitHistoryCSV() throws -> String {
        let archive = try makeArchive()
        var lines = ["date,habit,completed,value,unit,notes"]
        for habit in archive.habits {
            for c in habit.completions {
                let date = DayKey(rawValue: c.dayKey)?.description ?? ""
                lines.append([date, habit.name, c.isCompleted ? "yes" : "no",
                              c.completedValue.map { Formatting.number($0) } ?? "",
                              habit.targetUnit ?? "", c.notes ?? ""].map(Self.csvField).joined(separator: ","))
            }
        }
        return lines.joined(separator: "\n") + "\n"
    }

    func tasksCSV() throws -> String {
        let archive = try makeArchive()
        let iso = ISO8601DateFormatter()
        var lines = ["title,status,priority,category,due,created,completed,estimated_minutes,actual_seconds,notes"]
        for t in archive.tasks {
            lines.append([t.title, t.status.title, t.priority.title, t.category ?? "",
                          t.dueDate.map { DayKey($0).description } ?? "", iso.string(from: t.createdAt),
                          t.completedAt.map { iso.string(from: $0) } ?? "",
                          t.estimatedDuration.map(String.init) ?? "", t.actualDuration.map(String.init) ?? "",
                          t.notes].map(Self.csvField).joined(separator: ","))
        }
        return lines.joined(separator: "\n") + "\n"
    }

    nonisolated static func csvField(_ value: String) -> String {
        if value.contains(where: { $0 == "," || $0 == "\"" || $0 == "\n" || $0 == "\r" }) {
            return "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        return value
    }

    // MARK: Import

    static func decode(_ data: Data) throws -> KairoArchive {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let archive: KairoArchive
        do { archive = try decoder.decode(KairoArchive.self, from: data) } catch { throw DataTransferError.notKairoArchive }
        guard archive.format == "kairo-archive" else { throw DataTransferError.notKairoArchive }
        guard archive.version <= 1 else { throw DataTransferError.unsupportedVersion(archive.version) }
        return archive
    }

    /// Merges an archive into the store. Items whose ID already exists are skipped, never overwritten.
    @discardableResult
    func importArchive(_ archive: KairoArchive, mergeWithExisting: Bool = true) throws -> ImportResult {
        var result = ImportResult()
        let existingHabits: Set<UUID> = mergeWithExisting ? Set(try context.fetch(FetchDescriptor<Habit>()).map(\.id)) : []
        let existingTasks: Set<UUID> = mergeWithExisting ? Set(try context.fetch(FetchDescriptor<TodoTask>()).map(\.id)) : []

        for record in archive.habits {
            guard !existingHabits.contains(record.id) else { result.skipped += 1; continue }
            let habit = Habit(name: record.name, details: record.details, icon: record.icon, color: record.color,
                              startDate: record.startDate, frequency: record.frequency, targetValue: record.targetValue,
                              targetUnit: record.targetUnit, reminderMinutes: record.reminderMinutes, sortOrder: record.sortOrder)
            habit.id = record.id
            habit.createdAt = record.createdAt
            habit.isArchived = record.isArchived
            habit.archivedAt = record.archivedAt
            context.insert(habit)
            for c in record.completions {
                guard let day = DayKey(rawValue: c.dayKey) else { continue }
                let completion = HabitCompletion(habit: habit, day: day, completedValue: c.completedValue,
                                                 isCompleted: c.isCompleted, notes: c.notes, at: c.completionDate)
                completion.id = c.id
                context.insert(completion)
                result.completions += 1
            }
            result.habits += 1
        }

        for record in archive.tasks {
            guard !existingTasks.contains(record.id) else { result.skipped += 1; continue }
            let task = TodoTask(title: record.title, details: record.details, dueDate: record.dueDate, priority: record.priority,
                                category: record.category, estimatedDuration: record.estimatedDuration, notes: record.notes,
                                reminderDate: record.reminderDate, recurrence: record.recurrence)
            task.id = record.id
            task.createdAt = record.createdAt
            task.completedAt = record.completedAt
            task.status = record.status
            task.actualDuration = record.actualDuration
            context.insert(task)
            for s in record.sessions {
                let session = TaskTimeSession(task: task, startedAt: s.startedAt)
                session.id = s.id
                session.endedAt = s.endedAt
                session.duration = s.duration
                context.insert(session)
            }
            result.tasks += 1
        }
        try context.save()
        return result
    }

    /// Deletes every habit, completion, task and timer session.
    func resetAll() throws {
        try deleteEverything()
        try context.save()
    }

    private func deleteEverything() throws {
        for session in try context.fetch(FetchDescriptor<TaskTimeSession>()) { context.delete(session) }
        for task in try context.fetch(FetchDescriptor<TodoTask>()) { context.delete(task) }
        for completion in try context.fetch(FetchDescriptor<HabitCompletion>()) { context.delete(completion) }
        for habit in try context.fetch(FetchDescriptor<Habit>()) { context.delete(habit) }
    }

    /// Replaces all data with the archive's contents. Deletion and import are
    /// saved together; if anything fails, the existing data is kept.
    @discardableResult
    func restore(_ archive: KairoArchive) throws -> ImportResult {
        do {
            try deleteEverything()
            return try importArchive(archive, mergeWithExisting: false)
        } catch {
            context.rollback()
            throw error
        }
    }
}
