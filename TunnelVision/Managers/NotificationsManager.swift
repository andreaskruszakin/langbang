import Foundation
import UserNotifications

/// Schedules local reminders for habits.
enum NotificationsManager {
    static func requestAuthorization() async -> Bool {
        let center = UNUserNotificationCenter.current()
        return await withCheckedContinuation { cont in
            center.requestAuthorization(options: [.alert, .sound, .badge]) { allowed, _ in cont.resume(returning: allowed) }
        }
    }

    /// Schedule a local notification at `time` for each weekday in `days` (1=Mon ... 7=Sun).
    /// - Parameters:
    ///   - identifier: Unique habit ID (used as notification identifier prefix)
    ///   - habitName: The habit's display name
    ///   - emoji: The habit's emoji (optional)
    ///   - days: Set of weekdays (1=Mon ... 7=Sun) — note: iOS uses 1=Sun, so we convert
    ///   - time: DateComponents with hour and minute
    static func scheduleHabitReminder(
        identifier: String,
        habitName: String,
        emoji: String?,
        days: Set<Int>,
        time: DateComponents
    ) async {
        let center = UNUserNotificationCenter.current()

        // First, remove any existing notifications for this habit
        cancelForHabit(identifier: identifier)

        // Build notification content
        let content = UNMutableNotificationContent()
        let emojiPrefix = emoji.map { "\($0) " } ?? ""
        content.title = "\(emojiPrefix)Time for \(habitName)"
        content.body = "Tap to start your habit and keep your streak going!"
        content.sound = .default
        content.categoryIdentifier = "HABIT_REMINDER"

        // Schedule for each selected day
        for day in days {
            // Convert from our 1=Mon...7=Sun to iOS's 1=Sun...7=Sat
            let iosWeekday = (day % 7) + 1

            var comps = DateComponents()
            comps.weekday = iosWeekday
            comps.hour = time.hour
            comps.minute = time.minute

            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)
            let req = UNNotificationRequest(
                identifier: "\(identifier)-\(day)",
                content: content,
                trigger: trigger
            )

            do {
                try await center.add(req)
                #if DEBUG
                print("📅 Scheduled reminder for \(habitName) on day \(day) at \(time.hour ?? 0):\(time.minute ?? 0)")
                #endif
            } catch {
                #if DEBUG
                print("❌ Failed to schedule reminder: \(error.localizedDescription)")
                #endif
            }
        }
    }

    /// Legacy method for backwards compatibility
    static func scheduleWeekdayReminder(identifier: String, days: Set<Int>, time: DateComponents) async {
        await scheduleHabitReminder(
            identifier: identifier,
            habitName: "your habit",
            emoji: nil,
            days: days,
            time: time
        )
    }

    /// Cancel all pending notifications for a habit
    static func cancelForHabit(identifier: String) {
        let ids = (1...7).map { "\(identifier)-\($0)" }
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids)
        #if DEBUG
        print("🗑️ Cancelled reminders for habit \(identifier)")
        #endif
    }

    /// Debug: List all pending notifications
    static func listPendingNotifications() async {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests()
        #if DEBUG
        print("📋 Pending notifications (\(pending.count)):")
        for req in pending {
            print("   - \(req.identifier): \(req.content.title)")
        }
        #endif
    }
}


