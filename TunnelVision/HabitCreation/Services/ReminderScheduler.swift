import Foundation

/// Schedules and cancels local reminders for habits.
protocol ReminderScheduler {
    /// Schedule reminders with full context for personalized notifications
    func schedule(
        id: UUID,
        name: String,
        emoji: String?,
        days: Set<Int>,
        time: DateComponents,
        habitType: HabitType,
        currentStreak: Int,
        goal: String?,
        visionTag: String?,
        enablePreReminder: Bool
    ) async
    
    /// Legacy schedule (backwards compatible)
    func schedule(id: UUID, name: String, emoji: String?, days: Set<Int>, time: DateComponents) async
    
    func cancel(id: UUID) async
    func updateQuietHours(start: DateComponents?, end: DateComponents?)
    func snooze(id: UUID, minutes: Int) async
}

/// Local implementation backed by NotificationsManager with dynamic copy.
struct LocalReminderScheduler: ReminderScheduler {
    
    /// Full context scheduling for personalized notifications
    func schedule(
        id: UUID,
        name: String,
        emoji: String?,
        days: Set<Int>,
        time: DateComponents,
        habitType: HabitType,
        currentStreak: Int,
        goal: String?,
        visionTag: String?,
        enablePreReminder: Bool = false
    ) async {
        // Schedule main reminder
        await NotificationsManager.scheduleHabitReminder(
            identifier: id.uuidString,
            habitName: name,
            emoji: emoji,
            days: days,
            time: time,
            habitType: habitType,
            currentStreak: currentStreak,
            goal: goal,
            visionTag: visionTag
        )
        
        // Schedule pre-reminder (15 min heads up) for schedule habits
        if enablePreReminder && habitType == .schedule {
            await NotificationsManager.schedulePreReminder(
                identifier: id.uuidString,
                habitName: name,
                emoji: emoji,
                days: days,
                mainTime: time
            )
        }
    }
    
    /// Legacy schedule (backwards compatible) - uses defaults for new params
    func schedule(id: UUID, name: String, emoji: String?, days: Set<Int>, time: DateComponents) async {
        await NotificationsManager.scheduleHabitReminder(
            identifier: id.uuidString,
            habitName: name,
            emoji: emoji,
            days: days,
            time: time,
            habitType: .schedule,
            currentStreak: 0,
            goal: nil,
            visionTag: nil
        )
    }

    func cancel(id: UUID) async {
        NotificationsManager.cancelForHabit(identifier: id.uuidString)
    }
    
    func updateQuietHours(start: DateComponents?, end: DateComponents?) {
        let defaults = UserDefaults.standard
        defaults.set(start?.hour, forKey: "reminderQuietStartHour")
        defaults.set(start?.minute, forKey: "reminderQuietStartMinute")
        defaults.set(end?.hour, forKey: "reminderQuietEndHour")
        defaults.set(end?.minute, forKey: "reminderQuietEndMinute")
    }
    
    func snooze(id: UUID, minutes: Int) async {
        let now = Date()
        guard let fire = Calendar.current.date(byAdding: .minute, value: minutes, to: now) else { return }
        let comps = Calendar.current.dateComponents([.hour, .minute], from: fire)
        
        // Use snooze-specific identifier
        await NotificationsManager.scheduleHabitReminder(
            identifier: id.uuidString + ".snooze",
            habitName: "Reminder",
            emoji: nil,
            days: [Calendar.current.component(.weekday, from: fire)],
            time: comps
        )
    }
}
