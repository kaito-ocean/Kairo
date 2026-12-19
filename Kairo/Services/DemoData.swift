import Foundation
import SwiftData

/// Development-only sample data, loaded into an in-memory store when Kairo is
/// launched with `-KairoDemoData YES`. It is never written to the user's real
/// store and is not reachable from the app's UI.
enum DemoData {
    private struct Generator {
        var state: UInt64
        mutating func next() -> Double {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return Double(state >> 33) / Double(UInt64(1) << 31)
        }
    }

    static func populate(_ context: ModelContext) {
        let calendar = KairoCalendar.current
        let today = DayKey.today
        var rng = Generator(state: 42)

        struct Spec {
            let name, details, icon: String
            let color: HabitColor
            let frequency: HabitFrequency
            let target: Double?
            let unit: String?
            let daysAgo: Int
            let probability: Double
        }

        let specs: [Spec] = [
            Spec(name: "Drink 2L of water", details: "Stay hydrated through the day.", icon: "drop.fill", color: .blue, frequency: .daily, target: 2, unit: "liters", daysAgo: 330, probability: 0.86),
            Spec(name: "Workout", details: "Strength or cardio, at least 30 minutes.", icon: "figure.run", color: .orange, frequency: .weekdays([2, 4, 6, 7]), target: nil, unit: nil, daysAgo: 300, probability: 0.78),
            Spec(name: "Read 20 pages", details: "Fiction or non-fiction, no screens.", icon: "book.fill", color: .purple, frequency: .daily, target: 20, unit: "pages", daysAgo: 280, probability: 0.7),
            Spec(name: "Deep work (2h)", details: "Focused, uninterrupted work block.", icon: "brain.head.profile", color: .teal, frequency: .weekdays([2, 3, 4, 5, 6]), target: nil, unit: nil, daysAgo: 200, probability: 0.8),
            Spec(name: "Meditate", details: "", icon: "leaf.fill", color: .green, frequency: .interval(2), target: nil, unit: nil, daysAgo: 75, probability: 0.65),
        ]

        for (index, spec) in specs.enumerated() {
            let start = today.adding(days: -spec.daysAgo, calendar: calendar)
            let habit = Habit(name: spec.name, details: spec.details, icon: spec.icon, color: spec.color.rawValue,
                              startDate: start.date(in: calendar), frequency: spec.frequency,
                              targetValue: spec.target, targetUnit: spec.unit, sortOrder: index)
            context.insert(habit)
            var day = start
            while day < today {
                if spec.frequency.isScheduled(on: day, startDay: start, calendar: calendar) {
                    // Consistency improves over time, like a real habit.
                    let progress = Double(start.days(to: day, calendar: calendar)) / Double(max(spec.daysAgo, 1))
                    let chance = spec.probability * (0.75 + 0.3 * progress)
                    if rng.next() < chance {
                        context.insert(HabitCompletion(habit: habit, day: day, completedValue: spec.target, isCompleted: true, at: day.date(in: calendar).addingTimeInterval(3600 * 19)))
                    }
                }
                day = day.adding(days: 1, calendar: calendar)
            }
        }
        // Partial progress today.
        if let water = try? context.fetch(FetchDescriptor<Habit>()).first(where: { $0.name.hasPrefix("Drink") }) {
            context.insert(HabitCompletion(habit: water, day: today, completedValue: 1.5, isCompleted: false))
        }

        let todayDate = today.date(in: calendar)
        func dayOffset(_ d: Int) -> Date { calendar.date(byAdding: .day, value: d, to: todayDate) ?? todayDate }
        let tasks: [(String, Int?, TaskPriority, String?, Int?, Bool)] = [
            ("Prepare quarterly review slides", 0, .high, "Work", 90, false),
            ("Reply to design feedback", 0, .medium, "Work", 20, false),
            ("Book dentist appointment", -1, .urgent, "Personal", nil, false),
            ("Grocery run", 0, .low, "Errands", 45, true),
            ("Plan weekend hike", 2, .low, "Personal", nil, false),
            ("Write project proposal draft", 3, .high, "Work", 120, false),
            ("Renew library books", 5, .medium, "Errands", nil, false),
            ("Organize photo library", nil, .low, "Personal", 60, false),
        ]
        for (title, due, priority, category, estimate, done) in tasks {
            let task = TodoTask(title: title, dueDate: due.map(dayOffset), priority: priority, category: category, estimatedDuration: estimate)
            context.insert(task)
            if done {
                task.status = .completed
                task.completedAt = Date().addingTimeInterval(-3600)
            }
        }
        if let slides = try? context.fetch(FetchDescriptor<TodoTask>()).first(where: { $0.title.hasPrefix("Prepare") }) {
            let session = TaskTimeSession(task: slides, startedAt: Date().addingTimeInterval(-5400))
            context.insert(session)
            session.end(at: Date().addingTimeInterval(-3000))
            slides.actualDuration = slides.trackedSeconds()
            slides.status = .inProgress
        }
        try? context.save()
    }
}
