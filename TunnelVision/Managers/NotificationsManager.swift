import Foundation
import UserNotifications

/// Schedules simple weekday reminders for habits.
enum NotificationsManager {
    static func requestAuthorization() async -> Bool {
        let center = UNUserNotificationCenter.current()
        return await withCheckedContinuation { cont in
            center.requestAuthorization(options: [.alert, .sound, .badge]) { allowed, _ in cont.resume(returning: allowed) }
        }
    }

    /// Schedule a single local notification at `time` for each weekday in `days` (1=Mon ... 7=Sun).
    static func scheduleWeekdayReminder(identifier: String, days: Set<Int>, time: DateComponents) async {
        let center = UNUserNotificationCenter.current()
        for day in days {
            var comps = DateComponents()
            comps.weekday = day
            comps.hour = time.hour
            comps.minute = time.minute
            let content = UNMutableNotificationContent()
            content.title = "Reminder"
            content.body = "It's time for your habit"
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)
            let req = UNNotificationRequest(identifier: "\(identifier)-\(day)", content: content, trigger: trigger)
            try? await center.add(req)
        }
    }

    static func cancelForHabit(identifier: String) async {
        let ids = (1...7).map { "\(identifier)-\($0)" }
        await UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids)
    }
}


