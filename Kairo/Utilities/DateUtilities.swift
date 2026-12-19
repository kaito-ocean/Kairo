import Foundation

/// A calendar day, independent of time of day and time zone.
///
/// Habit history is keyed by `DayKey` rather than by `Date` so that a
/// completion logged on "March 4" stays on March 4 even if the user later
/// travels to another time zone, and so that daylight-saving transitions can
/// never create duplicate or missing days.
nonisolated struct DayKey: Hashable, Comparable, Codable, Sendable, CustomStringConvertible {
    let year: Int
    let month: Int
    let day: Int

    init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    init(_ date: Date, calendar: Calendar = .current) {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        self.init(year: c.year ?? 1970, month: c.month ?? 1, day: c.day ?? 1)
    }

    /// yyyymmdd, e.g. 20260304. Used for storage and indexing.
    var rawValue: Int { year * 10_000 + month * 100 + day }

    init?(rawValue: Int) {
        let y = rawValue / 10_000, m = (rawValue / 100) % 100, d = rawValue % 100
        guard y > 0, (1...12).contains(m), (1...31).contains(d) else { return nil }
        self.init(year: y, month: m, day: d)
    }

    static var today: DayKey { DayKey(Date(), calendar: KairoCalendar.current) }

    /// Start of this day in the given calendar.
    func date(in calendar: Calendar = KairoCalendar.current) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day)) ?? .distantPast
    }

    /// Midday is used for arithmetic so DST shifts can never move us across a day boundary.
    private func midday(in calendar: Calendar) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12)) ?? .distantPast
    }

    func adding(days: Int, calendar: Calendar = KairoCalendar.current) -> DayKey {
        let shifted = calendar.date(byAdding: .day, value: days, to: midday(in: calendar)) ?? midday(in: calendar)
        return DayKey(shifted, calendar: calendar)
    }

    func adding(months: Int, calendar: Calendar = KairoCalendar.current) -> DayKey {
        let shifted = calendar.date(byAdding: .month, value: months, to: midday(in: calendar)) ?? midday(in: calendar)
        return DayKey(shifted, calendar: calendar)
    }

    /// Number of calendar days from `self` to `other` (positive when `other` is later).
    func days(to other: DayKey, calendar: Calendar = KairoCalendar.current) -> Int {
        calendar.dateComponents([.day], from: midday(in: calendar), to: other.midday(in: calendar)).day ?? 0
    }

    /// Calendar weekday, 1 = Sunday … 7 = Saturday.
    func weekday(calendar: Calendar = KairoCalendar.current) -> Int {
        calendar.component(.weekday, from: midday(in: calendar))
    }

    /// First day of the week containing this day, honoring `calendar.firstWeekday`.
    func startOfWeek(calendar: Calendar = KairoCalendar.current) -> DayKey {
        let offset = (weekday(calendar: calendar) - calendar.firstWeekday + 7) % 7
        return adding(days: -offset, calendar: calendar)
    }

    var startOfMonth: DayKey { DayKey(year: year, month: month, day: 1) }

    static func < (lhs: DayKey, rhs: DayKey) -> Bool { lhs.rawValue < rhs.rawValue }

    var description: String { String(format: "%04d-%02d-%02d", year, month, day) }
}

/// Inclusive range of days that can be iterated safely.
nonisolated struct DayRange: Hashable, Sendable, Sequence {
    let start: DayKey
    let end: DayKey

    init(start: DayKey, end: DayKey) {
        self.start = Swift.min(start, end)
        self.end = Swift.max(start, end)
    }

    func contains(_ day: DayKey) -> Bool { day >= start && day <= end }

    func count(calendar: Calendar = KairoCalendar.current) -> Int { start.days(to: end, calendar: calendar) + 1 }

    func days(calendar: Calendar = KairoCalendar.current) -> [DayKey] {
        var result: [DayKey] = []
        var day = start
        while day <= end {
            result.append(day)
            day = day.adding(days: 1, calendar: calendar)
        }
        return result
    }

    func makeIterator() -> IndexingIterator<[DayKey]> { days().makeIterator() }

    /// The equally long range immediately before this one.
    func previous(calendar: Calendar = KairoCalendar.current) -> DayRange {
        let length = count(calendar: calendar)
        let prevEnd = start.adding(days: -1, calendar: calendar)
        return DayRange(start: prevEnd.adding(days: -(length - 1), calendar: calendar), end: prevEnd)
    }

    /// Last `days` days ending at (and including) `end`.
    static func last(_ days: Int, endingAt end: DayKey = .today, calendar: Calendar = KairoCalendar.current) -> DayRange {
        DayRange(start: end.adding(days: -(Swift.max(days, 1) - 1), calendar: calendar), end: end)
    }
}

/// The calendar used throughout Kairo. Honors the "week starts on Monday" preference.
nonisolated enum KairoCalendar {
    static var current: Calendar {
        var calendar = Calendar.current
        let mondayFirst = UserDefaults.standard.object(forKey: SettingsKey.weekStartsOnMonday) as? Bool ?? true
        calendar.firstWeekday = mondayFirst ? 2 : 1
        return calendar
    }

    /// Weekday numbers (1 = Sunday) ordered starting at the calendar's first weekday.
    static func orderedWeekdays(calendar: Calendar = current) -> [Int] {
        (0..<7).map { (calendar.firstWeekday - 1 + $0) % 7 + 1 }
    }

    static func shortWeekdaySymbol(_ weekday: Int, calendar: Calendar = current) -> String {
        calendar.shortWeekdaySymbols[(weekday - 1) % 7]
    }

    static func veryShortWeekdaySymbol(_ weekday: Int, calendar: Calendar = current) -> String {
        calendar.veryShortWeekdaySymbols[(weekday - 1) % 7]
    }
}
