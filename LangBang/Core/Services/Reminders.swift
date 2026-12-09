import Foundation
import UserNotifications

/// The one daily reminder, a local notification. Nothing leaves the phone. Permission is asked
/// only when the learner turns a reminder on, never at launch.
enum Reminders {
    private static let id = "daily-clips"

    /// Asks the phone for permission. True when the learner allowed it, now or before.
    static func requestPermission() async -> Bool {
        let center = UNUserNotificationCenter.current()
        switch await center.notificationSettings().authorizationStatus {
        case .authorized, .provisional, .ephemeral: return true
        case .denied: return false
        default: return (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        }
    }

    static func isDenied() async -> Bool {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .denied
    }

    /// Replaces any reminder with one at `time` every day, or removes it when `time` is nil.
    static func schedule(_ time: ReminderTime?, word: String?) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [id])
        guard let time else { return }
        let content = UNMutableNotificationContent()
        content.title = "LangBang"
        content.body = message(word: word)
        let trigger = UNCalendarNotificationTrigger(dateMatching: DateComponents(hour: time.hour, minute: time.minute),
                                                    repeats: true)
        center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }

    /// What the reminder says: the newest word, written as the learner met it, misses them.
    /// Onboarding previews the same line before there is a word.
    static func message(word: String?) -> String {
        "\(word ?? "Your first word") misses you. Got two minutes?"
    }
}
