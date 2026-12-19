import Foundation
import SwiftData

/// One stretch of focused work on a task. A session with `endedAt == nil` is
/// running. Because it is persisted, a running timer survives navigation and
/// app restarts: elapsed time is always derived from `startedAt`.
@Model
final class TaskTimeSession {
    #Index<TaskTimeSession>([\.taskID])

    var id: UUID = UUID()
    var taskID: UUID = UUID()
    var startedAt: Date = Date()
    var endedAt: Date?
    /// Seconds; finalized when the session ends.
    var duration: Int = 0

    var task: TodoTask?

    init(task: TodoTask, startedAt: Date = Date()) {
        self.id = UUID()
        self.taskID = task.id
        self.task = task
        self.startedAt = startedAt
    }

    var isRunning: Bool { endedAt == nil }

    func end(at date: Date = Date()) {
        guard endedAt == nil else { return }
        let end = max(date, startedAt)
        endedAt = end
        duration = TimerMath.seconds(from: startedAt, to: end)
    }
}

/// Pure timer arithmetic (unit tested).
nonisolated enum TimerMath {
    struct Interval: Sendable {
        let start: Date
        let end: Date?
    }

    static func seconds(from start: Date, to end: Date) -> Int {
        max(0, Int(end.timeIntervalSince(start).rounded(.down)))
    }

    /// Sum of all intervals; an open interval runs until `now`.
    static func totalSeconds(_ intervals: [Interval], now: Date) -> Int {
        intervals.reduce(0) { $0 + seconds(from: $1.start, to: $1.end ?? now) }
    }
}
