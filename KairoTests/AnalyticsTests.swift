import Testing
import Foundation
@testable import Kairo

@Suite("Analytics")
struct AnalyticsTests {
    let calendar = TestCalendar.make()
    let start = DayKey(year: 2026, month: 3, day: 2) // Monday

    private func days(_ offsets: some Sequence<Int>) -> Set<DayKey> { Set(offsets.map { start.adding(days: $0, calendar: calendar) }) }

    @Test("Completion rate and previous-period comparison")
    func summaryComparesPeriods() {
        // Week 1: 3 of 7 days done. Week 2: 7 of 7.
        let habit = HabitSnapshot(name: "Water", startDay: start, completedDays: days([0, 1, 2] + Array(7..<14)))
        let today = start.adding(days: 13, calendar: calendar)
        let s = AnalyticsEngine.summary(habits: [habit], range: DayRange.last(7, endingAt: today, calendar: calendar), today: today, calendar: calendar)
        #expect(s.planned == 7 && s.completed == 7)
        #expect(s.rate == 1)
        #expect(s.previousCompleted == 3 && s.previousPlanned == 7)
        #expect(abs((s.rateChange ?? 0) - 4.0 / 7.0) < 0.0001)
        #expect(abs((s.completedChange ?? 0) - 4.0 / 3.0) < 0.0001)
    }

    @Test("No data means no rate rather than 0%")
    func emptySummary() {
        let today = start
        let s = AnalyticsEngine.summary(habits: [], range: DayRange.last(7, endingAt: today, calendar: calendar), today: today, calendar: calendar)
        #expect(s.rate == nil && s.rateChange == nil && s.completedChange == nil)
    }

    @Test func weekdayTotalsFollowWeekOrder() {
        let habit = HabitSnapshot(name: "Water", startDay: start, completedDays: days([0, 7, 2]))
        let today = start.adding(days: 13, calendar: calendar)
        let totals = AnalyticsEngine.weekdayTotals(habits: [habit], range: DayRange(start: start, end: today), today: today, calendar: calendar)
        #expect(totals.map(\.weekday) == [2, 3, 4, 5, 6, 7, 1])
        #expect(totals[0].completed == 2 && totals[0].planned == 2) // Mondays
        #expect(totals[2].completed == 1)                            // Wednesday
    }

    @Test func periodRanges() {
        let today = DayKey(year: 2026, month: 12, day: 18)
        let habit = HabitSnapshot(name: "x", startDay: DayKey(year: 2026, month: 5, day: 1))
        #expect(AnalyticsPeriod.week.range(habits: [habit], today: today, calendar: calendar).count(calendar: calendar) == 7)
        #expect(AnalyticsPeriod.quarter.range(habits: [habit], today: today, calendar: calendar).count(calendar: calendar) == 90)
        #expect(AnalyticsPeriod.all.range(habits: [habit], today: today, calendar: calendar).start == DayKey(year: 2026, month: 5, day: 1))
    }

    @Test("Long ranges aggregate weekly; short ones stay daily")
    func ratePointGranularity() {
        let habit = HabitSnapshot(name: "x", startDay: start, completedDays: days(0..<200))
        let today = start.adding(days: 199, calendar: calendar)
        let daily = AnalyticsEngine.ratePoints(habits: [habit], range: DayRange.last(30, endingAt: today, calendar: calendar), today: today, calendar: calendar)
        let weekly = AnalyticsEngine.ratePoints(habits: [habit], range: DayRange(start: start, end: today), today: today, calendar: calendar)
        #expect(daily.count == 29) // today excluded while in progress
        #expect(weekly.count == 29)
        #expect(weekly.allSatisfy { $0.rate == 1 })
    }

    @Test("Insights are withheld without enough real data")
    func insightsNeedData() {
        let habit = HabitSnapshot(name: "x", startDay: start, completedDays: days([0, 1, 2]))
        let today = start.adding(days: 5, calendar: calendar)
        #expect(AnalyticsEngine.insights(habits: [habit], range: DayRange(start: start, end: today), today: today, calendar: calendar).isEmpty)
    }

    @Test func insightsNameTheMostConsistentHabit() {
        let strong = HabitSnapshot(name: "Reading", startDay: start, completedDays: days(0..<28))
        let weak = HabitSnapshot(name: "Running", startDay: start, completedDays: days(stride(from: 0, to: 28, by: 4)))
        let today = start.adding(days: 27, calendar: calendar)
        let insights = AnalyticsEngine.insights(habits: [strong, weak], range: DayRange(start: start, end: today), today: today, calendar: calendar)
        #expect(insights.contains { $0.text.contains("Reading is your most consistent habit") })
        #expect(insights.contains { $0.text.contains("Running") })
    }

    @Test func timerMath() {
        let t0 = Date(timeIntervalSince1970: 1_000)
        let intervals = [
            TimerMath.Interval(start: t0, end: t0.addingTimeInterval(90)),
            TimerMath.Interval(start: t0.addingTimeInterval(200), end: nil),
        ]
        #expect(TimerMath.totalSeconds(intervals, now: t0.addingTimeInterval(260)) == 150)
        #expect(TimerMath.seconds(from: t0, to: t0.addingTimeInterval(-5)) == 0)
    }
}
