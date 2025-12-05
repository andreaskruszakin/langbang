import Foundation

/// Schedules and cancels local reminders for habits.
protocol ReminderScheduler {
    func schedule(id: UUID, name: String, emoji: String?, days: Set<Int>, time: DateComponents) async
    func cancel(id: UUID) async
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
}
