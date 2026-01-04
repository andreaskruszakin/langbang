import Foundation
import UserNotifications

/// Schedules local reminders for habits with dynamic, personalized copy
enum NotificationsManager {
    
    // MARK: - Authorization
    
    static func requestAuthorization() async -> Bool {
        let center = UNUserNotificationCenter.current()
        return await withCheckedContinuation { cont in
            center.requestAuthorization(options: [.alert, .sound, .badge]) { allowed, _ in
                cont.resume(returning: allowed)
            }
        }
    }
    
    // MARK: - Main Scheduling
    
    /// Schedule a habit reminder with dynamic copy based on user context
    static func scheduleHabitReminder(
        identifier: String,
        habitName: String,
        emoji: String?,
        days: Set<Int>,
        time: DateComponents,
        habitType: HabitType = .schedule,
        currentStreak: Int = 0,
        goal: String? = nil,
        visionTag: String? = nil
    ) async {
        let center = UNUserNotificationCenter.current()
        cancelForHabit(identifier: identifier)
        
        let sendCount = getSendCount(for: identifier)
        let variant = NotificationCopyBank.selectVariant(
            currentStreak: currentStreak,
            sendCount: sendCount,
            habitType: habitType,
            lastCompletedDaysAgo: nil
        )
        
        guard let template = NotificationCopyBank.variants[variant] else {
            await scheduleLegacyReminder(identifier: identifier, habitName: habitName, emoji: emoji, days: days, time: time)
            return
        }
        
        let timeContext = NotificationCopyBank.getTimeContext(from: time)
        let (title, body) = template.render(
            emoji: emoji,
            habitName: habitName,
            currentStreak: currentStreak > 0 ? currentStreak : nil,
            goal: goal ?? visionTag,
            timeContext: timeContext
        )
        
        let content = buildContent(title: title, body: body, identifier: identifier, habitName: habitName, habitType: habitType, streak: currentStreak, variant: variant, sendCount: sendCount)
        
        for day in days {
            await scheduleForDay(center: center, identifier: identifier, day: day, time: time, content: content, habitName: habitName, variant: variant)
        }
        
        incrementSendCount(for: identifier)
    }
    
    // MARK: - Pre-Reminders
    
    /// Schedule a "heads up" notification 15 minutes before the main reminder
    static func schedulePreReminder(
        identifier: String,
        habitName: String,
        emoji: String?,
        days: Set<Int>,
        mainTime: DateComponents
    ) async {
        guard let hour = mainTime.hour, let minute = mainTime.minute else { return }
        
        let center = UNUserNotificationCenter.current()
        cancelPreReminders(identifier: identifier)
        
        let (preHour, preMinute) = calculatePreReminderTime(hour: hour, minute: minute)
        let content = buildPreReminderContent(habitName: habitName, emoji: emoji, identifier: identifier)
        
        for day in days {
            await schedulePreReminderForDay(center: center, identifier: identifier, day: day, hour: preHour, minute: preMinute, content: content, habitName: habitName)
        }
    }
    
    // MARK: - Cancellation
    
    /// Cancel all notifications for a habit (main + pre-reminders + snooze)
    static func cancelForHabit(identifier: String) {
        let mainIds = (1...7).map { "\(identifier)-\($0)" }
        let preIds = (1...7).map { "\(identifier)-pre-\($0)" }
        let snoozeId = "\(identifier).snooze"
        
        UNUserNotificationCenter.current().removePendingNotificationRequests(
            withIdentifiers: mainIds + preIds + [snoozeId]
        )
        #if DEBUG
        print("🗑️ Cancelled reminders for habit \(identifier)")
        #endif
    }
    
    static func cancelPreReminders(identifier: String) {
        let ids = (1...7).map { "\(identifier)-pre-\($0)" }
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids)
    }
    
    // MARK: - Legacy Support
    
    static func scheduleWeekdayReminder(identifier: String, days: Set<Int>, time: DateComponents) async {
        await scheduleHabitReminder(identifier: identifier, habitName: "your habit", emoji: nil, days: days, time: time)
    }
    
    // MARK: - Debug
    
    static func listPendingNotifications() async {
        let pending = await UNUserNotificationCenter.current().pendingNotificationRequests()
        #if DEBUG
        print("📋 Pending notifications (\(pending.count)):")
        for req in pending {
            let variant = req.content.userInfo["variant"] as? String ?? "legacy"
            print("   - \(req.identifier): \(req.content.title) [\(variant)]")
        }
        #endif
    }
    
    // MARK: - Send Count
    
    static func resetNotificationSendCount(for habitId: String) {
        UserDefaults.standard.removeObject(forKey: "notif_count_\(habitId)")
    }
    
    private static func getSendCount(for habitId: String) -> Int {
        UserDefaults.standard.integer(forKey: "notif_count_\(habitId)")
    }
    
    private static func incrementSendCount(for habitId: String) {
        let key = "notif_count_\(habitId)"
        UserDefaults.standard.set(getSendCount(for: habitId) + 1, forKey: key)
    }
}

// MARK: - Private Helpers

private extension NotificationsManager {
    
    static func buildContent(
        title: String,
        body: String,
        identifier: String,
        habitName: String,
        habitType: HabitType,
        streak: Int,
        variant: NotificationVariant,
        sendCount: Int
    ) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        content.categoryIdentifier = "HABIT_REMINDER"
        content.userInfo = [
            "habitId": identifier,
            "habitName": habitName,
            "habitType": habitType.rawValue,
            "streak": streak,
            "variant": variant.rawValue,
            "sendCount": sendCount
        ]
        return content
    }
    
    static func buildPreReminderContent(habitName: String, emoji: String?, identifier: String) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        let emojiPrefix = emoji.map { "\($0) " } ?? ""
        content.title = "\(emojiPrefix)\(habitName) in 15 minutes"
        content.body = "Get ready! Set up your space now 🎯"
        content.sound = nil  // Silent
        content.categoryIdentifier = "HABIT_PRE_REMINDER"
        content.userInfo = ["habitId": identifier, "habitName": habitName, "isPreReminder": true]
        return content
    }
    
    static func calculatePreReminderTime(hour: Int, minute: Int) -> (Int, Int) {
        var preMinute = minute - 15
        var preHour = hour
        if preMinute < 0 {
            preMinute += 60
            preHour = preHour > 0 ? preHour - 1 : 23
        }
        return (preHour, preMinute)
    }
    
    static func scheduleForDay(
        center: UNUserNotificationCenter,
        identifier: String,
        day: Int,
        time: DateComponents,
        content: UNMutableNotificationContent,
        habitName: String,
        variant: NotificationVariant
    ) async {
        let iosWeekday = (day % 7) + 1
        var comps = DateComponents()
        comps.weekday = iosWeekday
        comps.hour = time.hour
        comps.minute = time.minute
        
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)
        let req = UNNotificationRequest(identifier: "\(identifier)-\(day)", content: content, trigger: trigger)
        
        do {
            try await center.add(req)
            #if DEBUG
            print("📅 Scheduled \(variant.rawValue) for \(habitName) on day \(day)")
            #endif
        } catch {
            #if DEBUG
            print("❌ Failed to schedule: \(error.localizedDescription)")
            #endif
        }
    }
    
    static func schedulePreReminderForDay(
        center: UNUserNotificationCenter,
        identifier: String,
        day: Int,
        hour: Int,
        minute: Int,
        content: UNMutableNotificationContent,
        habitName: String
    ) async {
        let iosWeekday = (day % 7) + 1
        var comps = DateComponents()
        comps.weekday = iosWeekday
        comps.hour = hour
        comps.minute = minute
        
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)
        let req = UNNotificationRequest(identifier: "\(identifier)-pre-\(day)", content: content, trigger: trigger)
        
        do {
            try await center.add(req)
            #if DEBUG
            print("⏰ Scheduled pre-reminder for \(habitName) on day \(day)")
            #endif
        } catch {
            #if DEBUG
            print("❌ Failed to schedule pre-reminder: \(error.localizedDescription)")
            #endif
        }
    }
    
    static func scheduleLegacyReminder(
        identifier: String,
        habitName: String,
        emoji: String?,
        days: Set<Int>,
        time: DateComponents
    ) async {
        let center = UNUserNotificationCenter.current()
        let content = UNMutableNotificationContent()
        content.title = "\(emoji.map { "\($0) " } ?? "")Time for \(habitName)"
        content.body = "Tap to start your habit and keep your streak going!"
        content.sound = .default
        content.categoryIdentifier = "HABIT_REMINDER"
        
        for day in days {
            var comps = DateComponents()
            comps.weekday = (day % 7) + 1
            comps.hour = time.hour
            comps.minute = time.minute
            
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)
            let req = UNNotificationRequest(identifier: "\(identifier)-\(day)", content: content, trigger: trigger)
            try? await center.add(req)
        }
    }
}
