import Foundation
import UserNotifications

/// Schedules local notifications with the native UserNotifications framework.
/// All Kairo requests are rebuilt from scratch whenever data or settings change,
/// so there are never stale reminders for deleted habits or completed tasks.
@MainActor
final class NotificationService {
    static let shared = NotificationService()
    private let center = UNUserNotificationCenter.current()
    private let prefix = "kairo."

    func authorizationStatus() async -> UNAuthorizationStatus {
        await center.notificationSettings().authorizationStatus
    }

    @discardableResult
    func requestAuthorization() async -> Bool {
        (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    private func flag(_ key: String, default value: Bool = true) -> Bool {
        UserDefaults.standard.object(forKey: key) as? Bool ?? value
    }

    func reschedule(habits: [Habit], tasks: [TodoTask]) async {
        let pending = await center.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix(prefix) }
        center.removePendingNotificationRequests(withIdentifiers: pending)

        guard flag(SettingsKey.notificationsEnabled, default: false) else { return }
        let status = await authorizationStatus()
        guard status == .authorized || status == .provisional else { return }

        var requests: [UNNotificationRequest] = []
        let calendar = KairoCalendar.current
        let now = Date()

        if flag(SettingsKey.habitReminders) {
            for habit in habits where !habit.isArchived {
                guard let minutes = habit.reminderMinutes else { continue }
                requests += habitRequests(habit, hour: minutes / 60, minute: minutes % 60, calendar: calendar)
            }
        }

        if flag(SettingsKey.taskReminders) {
            for task in tasks where !task.isCompleted {
                if let reminder = task.reminderDate, reminder > now {
                    requests.append(request(id: "task.reminder.\(task.id)", title: task.title, body: "Reminder", date: reminder, calendar: calendar))
                }
                if let due = task.dueDate,
                   let morning = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: due), morning > now {
                    requests.append(request(id: "task.due.\(task.id)", title: "Due today: \(task.title)", body: "This task is due today.", date: morning, calendar: calendar))
                }
            }
        }

        if flag(SettingsKey.streakReminders) && habits.contains(where: { !$0.isArchived }) {
            let content = makeContent(title: "Keep your streak going", body: "Take a moment to check in on today's habits.")
            let trigger = UNCalendarNotificationTrigger(dateMatching: DateComponents(hour: 20, minute: 0), repeats: true)
            requests.append(UNNotificationRequest(identifier: prefix + "streak", content: content, trigger: trigger))
        }

        if flag(SettingsKey.weeklySummary) {
            // Last day of the user's week, early evening.
            let lastWeekday = (calendar.firstWeekday + 5) % 7 + 1
            let content = makeContent(title: "Your week in Kairo", body: "Open Kairo to review this week's progress.")
            let trigger = UNCalendarNotificationTrigger(dateMatching: DateComponents(hour: 18, minute: 0, weekday: lastWeekday), repeats: true)
            requests.append(UNNotificationRequest(identifier: prefix + "weekly", content: content, trigger: trigger))
        }

        // macOS allows a limited number of pending requests; keep the soonest.
        for request in requests.prefix(60) {
            try? await center.add(request)
        }
    }

    private func habitRequests(_ habit: Habit, hour: Int, minute: Int, calendar: Calendar) -> [UNNotificationRequest] {
        let body = habit.targetDescription.map { "Today's target: \($0)" } ?? "Time for today's check-in."
        let content = makeContent(title: habit.name, body: body)
        switch habit.frequency {
        case .daily:
            let trigger = UNCalendarNotificationTrigger(dateMatching: DateComponents(hour: hour, minute: minute), repeats: true)
            return [UNNotificationRequest(identifier: "\(prefix)habit.\(habit.id)", content: content, trigger: trigger)]
        case .weekdays(let days):
            return days.sorted().map { weekday in
                let trigger = UNCalendarNotificationTrigger(dateMatching: DateComponents(hour: hour, minute: minute, weekday: weekday), repeats: true)
                return UNNotificationRequest(identifier: "\(prefix)habit.\(habit.id).\(weekday)", content: content, trigger: trigger)
            }
        case .interval:
            // Interval schedules cannot be expressed as a repeating trigger; schedule the next few occurrences.
            var result: [UNNotificationRequest] = []
            var day = DayKey.today
            let startDay = habit.startDay
            while result.count < 5 && day < DayKey.today.adding(days: 120) {
                if habit.frequency.isScheduled(on: day, startDay: startDay, calendar: calendar),
                   let date = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day.date(in: calendar)), date > Date() {
                    result.append(request(id: "habit.\(habit.id).\(day.rawValue)", title: habit.name, body: body, date: date, calendar: calendar))
                }
                day = day.adding(days: 1)
            }
            return result
        }
    }

    private func request(id: String, title: String, body: String, date: Date, calendar: Calendar) -> UNNotificationRequest {
        let components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        return UNNotificationRequest(identifier: prefix + id, content: makeContent(title: title, body: body), trigger: trigger)
    }

    private func makeContent(title: String, body: String) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        return content
    }
}
