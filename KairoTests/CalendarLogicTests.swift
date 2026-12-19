import Testing
import Foundation
@testable import Kairo

/// Fixed calendars so tests do not depend on the machine's settings.
enum TestCalendar {
    static func make(timeZone: String = "America/New_York", mondayFirst: Bool = true) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: timeZone)!
        calendar.firstWeekday = mondayFirst ? 2 : 1
        return calendar
    }
}

@Suite("DayKey and date ranges")
struct DayKeyTests {
    let calendar = TestCalendar.make()

    @Test func rawValueRoundTrips() {
        let day = DayKey(year: 2026, month: 3, day: 4)
        #expect(day.rawValue == 20260304)
        #expect(DayKey(rawValue: 20260304) == day)
        #expect(DayKey(rawValue: 20261332) == nil)
    }

    @Test func addingDaysAcrossMonthAndYearBoundaries() {
        #expect(DayKey(year: 2026, month: 1, day: 31).adding(days: 1, calendar: calendar) == DayKey(year: 2026, month: 2, day: 1))
        #expect(DayKey(year: 2025, month: 12, day: 31).adding(days: 1, calendar: calendar) == DayKey(year: 2026, month: 1, day: 1))
        #expect(DayKey(year: 2028, month: 2, day: 28).adding(days: 1, calendar: calendar) == DayKey(year: 2028, month: 2, day: 29))
    }

    @Test("Daylight-saving transitions never duplicate or skip days")
    func daylightSavingTransitions() {
        // US DST starts 2026-03-08 and ends 2026-11-01.
        for (start, end) in [(DayKey(year: 2026, month: 3, day: 6), DayKey(year: 2026, month: 3, day: 10)),
                             (DayKey(year: 2026, month: 10, day: 30), DayKey(year: 2026, month: 11, day: 3))] {
            let days = DayRange(start: start, end: end).days(calendar: calendar)
            #expect(days.count == 5)
            #expect(Set(days).count == 5)
            #expect(start.days(to: end, calendar: calendar) == 4)
        }
    }

    @Test("A logged day stays the same day in another time zone")
    func timeZoneIndependence() {
        let tokyo = TestCalendar.make(timeZone: "Asia/Tokyo")
        let key = DayKey(year: 2026, month: 6, day: 15)
        // Stored as yyyymmdd, so re-reading in another zone yields the same day.
        #expect(DayKey(rawValue: key.rawValue) == key)
        #expect(DayKey(key.date(in: tokyo), calendar: tokyo) == key)
        #expect(DayKey(key.date(in: calendar), calendar: calendar) == key)
    }

    @Test func startOfWeekHonorsFirstWeekday() {
        let wednesday = DayKey(year: 2026, month: 3, day: 4)
        #expect(wednesday.startOfWeek(calendar: TestCalendar.make(mondayFirst: true)) == DayKey(year: 2026, month: 3, day: 2))
        #expect(wednesday.startOfWeek(calendar: TestCalendar.make(mondayFirst: false)) == DayKey(year: 2026, month: 3, day: 1))
    }

    @Test func previousRangeHasSameLength() {
        let range = DayRange.last(30, endingAt: DayKey(year: 2026, month: 3, day: 30), calendar: calendar)
        #expect(range.count(calendar: calendar) == 30)
        let previous = range.previous(calendar: calendar)
        #expect(previous.count(calendar: calendar) == 30)
        #expect(previous.end.adding(days: 1, calendar: calendar) == range.start)
    }
}

@Suite("Habit frequency")
struct FrequencyTests {
    let calendar = TestCalendar.make()
    let start = DayKey(year: 2026, month: 3, day: 2) // Monday

    @Test func dailyIsScheduledFromStartOnly() {
        #expect(HabitFrequency.daily.isScheduled(on: start, startDay: start, calendar: calendar))
        #expect(!HabitFrequency.daily.isScheduled(on: start.adding(days: -1, calendar: calendar), startDay: start, calendar: calendar))
    }

    @Test func specificWeekdays() {
        let mwf = HabitFrequency.weekdays([2, 4, 6])
        let scheduled = (0..<7).map { mwf.isScheduled(on: start.adding(days: $0, calendar: calendar), startDay: start, calendar: calendar) }
        #expect(scheduled == [true, false, true, false, true, false, false])
    }

    @Test func intervalCountsFromStart() {
        let every3 = HabitFrequency.interval(3)
        let scheduled = (0..<7).map { every3.isScheduled(on: start.adding(days: $0, calendar: calendar), startDay: start, calendar: calendar) }
        #expect(scheduled == [true, false, false, true, false, false, true])
    }

    @Test func validation() {
        #expect(!HabitFrequency.weekdays([]).isValid)
        #expect(!HabitFrequency.interval(0).isValid)
        #expect(HabitFrequency.interval(2).isValid)
    }

    @Test func taskRecurrenceSkipsWeekends() {
        let friday = DayKey(year: 2026, month: 3, day: 6)
        #expect(TaskRecurrence.weekdays.nextDay(after: friday, calendar: calendar) == DayKey(year: 2026, month: 3, day: 9))
        #expect(TaskRecurrence.monthly.nextDay(after: DayKey(year: 2026, month: 1, day: 31), calendar: calendar) == DayKey(year: 2026, month: 2, day: 28))
        #expect(TaskRecurrence.none.nextDay(after: friday, calendar: calendar) == nil)
    }
}
