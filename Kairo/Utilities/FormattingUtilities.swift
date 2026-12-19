import Foundation

/// User-facing formatting that honors the date/time preferences in Settings.
nonisolated enum Formatting {
    enum DateStyleOption: String, CaseIterable, Identifiable {
        case short, medium, long
        var id: String { rawValue }
        var title: String {
            switch self {
            case .short: "Short (3/4/26)"
            case .medium: "Medium (Mar 4, 2026)"
            case .long: "Long (March 4, 2026)"
            }
        }
    }

    static var dateStyle: DateStyleOption {
        DateStyleOption(rawValue: UserDefaults.standard.string(forKey: SettingsKey.dateStyle) ?? "") ?? .medium
    }

    static var uses24HourTime: Bool {
        UserDefaults.standard.object(forKey: SettingsKey.use24HourTime) as? Bool ?? false
    }

    static func date(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.calendar = KairoCalendar.current
        switch dateStyle {
        case .short: formatter.dateStyle = .short
        case .medium: formatter.dateStyle = .medium
        case .long: formatter.dateStyle = .long
        }
        formatter.timeStyle = .none
        return formatter.string(from: date)
    }

    static func day(_ day: DayKey) -> String { date(day.date()) }

    /// "Wednesday, March 4, 2026"
    static func fullDay(_ day: DayKey) -> String {
        day.date().formatted(.dateTime.weekday(.wide).month(.wide).day().year())
    }

    static func time(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale.current
        formatter.dateFormat = uses24HourTime ? "HH:mm" : "h:mm a"
        return formatter.string(from: date)
    }

    static func dateTime(_ value: Date) -> String { "\(date(value)), \(time(value))" }

    /// Relative due-date label: "Today", "Tomorrow", "Yesterday", "Mon", or a date.
    static func relativeDay(_ value: Date, today: DayKey = .today) -> String {
        let day = DayKey(value, calendar: KairoCalendar.current)
        let diff = today.days(to: day)
        switch diff {
        case 0: return "Today"
        case 1: return "Tomorrow"
        case -1: return "Yesterday"
        case 2...6: return value.formatted(.dateTime.weekday(.wide))
        default:
            return day.year == today.year
                ? value.formatted(.dateTime.month(.abbreviated).day())
                : date(value)
        }
    }

    /// 0.756 → "76%"
    static func percent(_ value: Double?) -> String {
        guard let value, value.isFinite else { return "—" }
        return "\(Int((value * 100).rounded()))%"
    }

    /// Seconds → "1:05:09" or "05:09"
    static func clock(_ seconds: Int) -> String {
        let s = max(seconds, 0)
        let h = s / 3600, m = (s % 3600) / 60, sec = s % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, sec) : String(format: "%02d:%02d", m, sec)
    }

    /// Seconds → "1h 5m" / "12m" / "40s"
    static func duration(seconds: Int) -> String {
        let s = max(seconds, 0)
        if s < 60 { return "\(s)s" }
        let h = s / 3600, m = (s % 3600) / 60
        if h == 0 { return "\(m)m" }
        return m == 0 ? "\(h)h" : "\(h)h \(m)m"
    }

    static func duration(minutes: Int) -> String { duration(seconds: minutes * 60) }

    /// 2.0 → "2", 1.5 → "1.5"
    static func number(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...2)))
    }

    static func days(_ count: Int) -> String { count == 1 ? "1 day" : "\(count) days" }
}
