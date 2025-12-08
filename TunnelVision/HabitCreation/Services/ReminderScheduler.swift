import Foundation

/// Schedules and cancels local reminders for habits.
protocol ReminderScheduler {
    func schedule(id: UUID, name: String, emoji: String?, days: Set<Int>, time: DateComponents) async
    func cancel(id: UUID) async
    func updateQuietHours(start: DateComponents?, end: DateComponents?)
    func snooze(id: UUID, minutes: Int) async
}

/// Local implementation backed by NotificationsManager.
struct LocalReminderScheduler: ReminderScheduler {
    func schedule(id: UUID, name: String, emoji: String?, days: Set<Int>, time: DateComponents) async {
        await NotificationsManager.scheduleHabitReminder(
            identifier: id.uuidString,
            habitName: name,
            emoji: emoji,
            days: days,
            time: time
        )
    }

    func cancel(id: UUID) async {
        NotificationsManager.cancelForHabit(identifier: id.uuidString)
    }
    
    func updateQuietHours(start: DateComponents?, end: DateComponents?) {
        // Persist simple quiet hours window in UserDefaults for future scheduling decisions.
        let defaults = UserDefaults.standard
        defaults.set(start?.hour, forKey: "reminderQuietStartHour")
        defaults.set(start?.minute, forKey: "reminderQuietStartMinute")
        defaults.set(end?.hour, forKey: "reminderQuietEndHour")
        defaults.set(end?.minute, forKey: "reminderQuietEndMinute")
    }
    
    func snooze(id: UUID, minutes: Int) async {
        // Schedule a one-off reminder minutes from now (best-effort).
        let now = Date()
        guard let fire = Calendar.current.date(byAdding: .minute, value: minutes, to: now) else { return }
        let comps = Calendar.current.dateComponents([.hour, .minute], from: fire)
        await NotificationsManager.scheduleHabitReminder(
            identifier: id.uuidString + ".snooze",
            habitName: "Reminder",
            emoji: nil,
            days: [Calendar.current.component(.weekday, from: fire)],
            time: comps
        )
    }
}
