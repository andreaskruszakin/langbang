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