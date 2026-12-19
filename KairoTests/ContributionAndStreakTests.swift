import Testing
import Foundation
@testable import Kairo

@Suite("Contribution graph intensity")
struct ContributionTests {
    let calendar = TestCalendar.make()
    let start = DayKey(year: 2026, month: 3, day: 2) // Monday

    @Test(arguments: [
        (0, 0, ContributionLevel.unscheduled),
        (0, 3, .none),
        (1, 3, .low),
        (1, 4, .low),
        (2, 4, .medium),
        (2, 3, .high),
        (3, 4, .high),
        (4, 4, .complete),
        (1, 1, .complete),
    ])
    func levelThresholds(completed: Int, planned: Int, expected: ContributionLevel) {
        #expect(ContributionLevel.from(completed: completed, planned: planned) == expected)
    }

    @Test("Days with nothing scheduled are not failures")
    func unscheduledDays() {
        let weekendOnly = HabitSnapshot(name: "Hike", startDay: start, frequency: .weekdays([1, 7]))
        let monday = ContributionCalculator.contribution(habits: [weekendOnly], day: start, today: start.adding(days: 10, calendar: calendar), calendar: calendar)
        #expect(monday.planned == 0)
        #expect(monday.level == .unscheduled)
    }

    @Test("Counts completed vs planned per day")
    func dailyCounts() {
        let today = start.adding(days: 6, calendar: calendar)
        let water = HabitSnapshot(name: "Water", startDay: start, completedDays: [start, start.adding(days: 1, calendar: calendar)])
        let workout = HabitSnapshot(name: "Workout", startDay: start, frequency: .weekdays([2, 4, 6]), completedDays: [start])
        let read = HabitSnapshot(name: "Read", startDay: start)
        let days = ContributionCalculator.contributions(habits: [water, workout, read], range: DayRange(start: start, end: today), today: today, calendar: calendar)
        #expect(days[0].planned == 3 && days[0].completed == 2)   // Monday: all three planned
        #expect(days[1].planned == 2 && days[1].completed == 1)   // Tuesday: no workout planned
        #expect(days[1].level == .medium)
        #expect(days[2].completed == 0 && days[2].level == .none)
    }

    @Test("Completions on unplanned days still count (frequency changes keep history)")
    func completedOnUnplannedDay() {
        let tuesday = start.adding(days: 1, calendar: calendar)
        let habit = HabitSnapshot(name: "Gym", startDay: start, frequency: .weekdays([2]), completedDays: [tuesday])
        let c = ContributionCalculator.contribution(habits: [habit], day: tuesday, today: tuesday, calendar: calendar)
        #expect(c.planned == 1 && c.completed == 1 && c.level == .complete)
    }

    @Test("Archived habits stop being planned but keep their history")
    func archivedHabits() {
        let archivedOn = start.adding(days: 3, calendar: calendar)
        let habit = HabitSnapshot(name: "Old", startDay: start, endDay: archivedOn, completedDays: [start])
        #expect(habit.isPlanned(on: start, calendar: calendar))
        #expect(habit.isPlanned(on: start.adding(days: 2, calendar: calendar), calendar: calendar))
        #expect(!habit.isPlanned(on: archivedOn, calendar: calendar))
    }

    @Test func futureDaysAreMarked() {
        let habit = HabitSnapshot(name: "Water", startDay: start)
        let c = ContributionCalculator.contribution(habits: [habit], day: start.adding(days: 1, calendar: calendar), today: start, calendar: calendar)
        #expect(c.isFuture && c.planned == 0 && c.level == .unscheduled)
    }

    @Test func dashboardRangesHaveExpectedLengths() {
        let today = DayKey(year: 2026, month: 12, day: 18)
        #expect(ContributionRange.days30.range(today: today, calendar: calendar).count(calendar: calendar) == 30)
        #expect(ContributionRange.days90.range(today: today, calendar: calendar).count(calendar: calendar) == 90)
        #expect(ContributionRange.months12.range(today: today, calendar: calendar).count(calendar: calendar) == 365)
        let year = ContributionRange.calendarYear.range(today: today, calendar: calendar)
        #expect(year.start == DayKey(year: 2026, month: 1, day: 1) && year.end == DayKey(year: 2026, month: 12, day: 31))
        #expect(ContributionRange.calendarYear.statsRange(today: today, calendar: calendar).end == today)
    }
}

@Suite("Streaks")
struct StreakTests {
    let calendar = TestCalendar.make()
    let start = DayKey(year: 2026, month: 3, day: 2) // Monday

    private func days(_ offsets: [Int]) -> Set<DayKey> { Set(offsets.map { start.adding(days: $0, calendar: calendar) }) }

    @Test func consecutiveDailyCompletions() {
        let habit = HabitSnapshot(name: "Read", startDay: start, completedDays: days([0, 1, 2, 3, 4]))
        let r = StreakCalculator.streaks(for: habit, today: start.adding(days: 4, calendar: calendar), calendar: calendar)
        #expect(r.current == 5 && r.longest == 5)
    }

    @Test("A missed day resets the current streak")
    func missedDayBreaksStreak() {
        let habit = HabitSnapshot(name: "Read", startDay: start, completedDays: days([0, 1, 2, 4, 5]))
        let r = StreakCalculator.streaks(for: habit, today: start.adding(days: 5, calendar: calendar), calendar: calendar)
        #expect(r.current == 2 && r.longest == 3)
    }

    @Test("An incomplete today does not break the streak yet")
    func todayIsPending() {
        let habit = HabitSnapshot(name: "Read", startDay: start, completedDays: days([0, 1, 2]))
        let r = StreakCalculator.streaks(for: habit, today: start.adding(days: 3, calendar: calendar), calendar: calendar)
        #expect(r.current == 3)
    }

    @Test("Unscheduled days are skipped, not counted as misses")
    func unscheduledDaysSkipped() {
        // Mon/Wed/Fri habit completed on each scheduled day for two weeks.
        let habit = HabitSnapshot(name: "Gym", startDay: start, frequency: .weekdays([2, 4, 6]), completedDays: days([0, 2, 4, 7, 9, 11]))
        let r = StreakCalculator.streaks(for: habit, today: start.adding(days: 12, calendar: calendar), calendar: calendar)
        #expect(r.current == 6 && r.longest == 6)
    }

    @Test func activityStreakAcrossHabits() {
        let a = HabitSnapshot(name: "A", startDay: start, completedDays: days([0, 2]))
        let b = HabitSnapshot(name: "B", startDay: start, completedDays: days([1, 3]))
        let r = StreakCalculator.activityStreak(habits: [a, b], today: start.adding(days: 3, calendar: calendar), calendar: calendar)
        #expect(r.current == 4)
        let none = StreakCalculator.activityStreak(habits: [], today: start, calendar: calendar)
        #expect(none.current == 0 && none.longest == 0)
    }
}
