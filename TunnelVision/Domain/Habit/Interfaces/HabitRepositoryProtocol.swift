import Foundation

public protocol HabitRepositoryProtocol: Sendable {

    // MARK: - Standard Habit CRUD
    func fetchHabit(id: UUID) async throws -> Habit
    func fetchHabit(id: UUID, forceRefresh: Bool) async throws -> Habit
    func fetchHabits(ids: [UUID]) async throws -> [Habit]
    func fetchHabits(userId: UUID) async throws -> [Habit]
    func fetchHabits(userId: UUID, forceRefresh: Bool) async throws -> [Habit]
    func fetchCachedHabitCount(userId: UUID) async -> Int?
    func createHabit(_ item: Habit) async throws -> Habit
    func deleteHabit(id: UUID) async throws

    // MARK: - Specialized Blocking Query
    func fetchHabitsWithBlocks(userId: UUID) async throws -> [(habit: Habit, blocks: [HabitBlock])]

    // MARK: - Standard Habit Occurrence CRUD
    func fetchHabitOccurrence(id: UUID) async throws -> HabitOccurrence
    func fetchHabitOccurrences(habitId: UUID, dayKey: String) async throws -> [HabitOccurrence]
    func fetchHabitOccurrences(habitId: UUID, fromDayKey: String, toDayKey: String) async throws -> [HabitOccurrence]
    func fetchHabitOccurrences(userId: UUID, fromDayKey: String, toDayKey: String) async throws -> [HabitOccurrence]
    func createHabitOccurrence(_ item: HabitOccurrence) async throws -> HabitOccurrence
    func updateHabitOccurrence(_ item: HabitOccurrence) async throws -> HabitOccurrence
    func deleteHabitOccurrence(id: UUID) async throws

    // MARK: - Standard Habit Progress CRUD
    func fetchHabitProgress(id: UUID) async throws -> HabitOccurrence.ProgressData
    func fetchHabitProgress(occurrenceId: UUID) async throws -> [HabitOccurrence.ProgressData]
    func createHabitProgress(_ item: HabitOccurrence.ProgressData, occurrenceId: UUID) async throws -> HabitOccurrence.ProgressData
    func updateHabitProgress(_ item: HabitOccurrence.ProgressData) async throws -> HabitOccurrence.ProgressData
    func deleteHabitProgress(id: UUID) async throws
    func deleteHabitProgress(occurrenceId: UUID) async throws

    // MARK: - Standard Habit Block CRUD
    func fetchHabitBlocks(habitId: UUID) async throws -> [HabitBlock]
    func createHabitBlock(_ item: HabitBlock) async throws -> HabitBlock
    func updateHabitBlock(_ item: HabitBlock) async throws -> HabitBlock
    func deleteHabitBlock(habitId: UUID, itemType: String?) async throws

    // MARK: - Standard Habit Component CRUD
    // Track Goal
    func fetchHabitTrackGoal(habitId: UUID) async throws -> Habit.TrackGoalData?
    func createHabitTrackGoal(_ item: Habit.TrackGoalData, habitId: UUID) async throws -> Habit.TrackGoalData
    func updateHabitTrackGoal(_ item: Habit.TrackGoalData, habitId: UUID) async throws -> Habit.TrackGoalData
    func deleteHabitTrackGoal(habitId: UUID) async throws
    
    // Schedule
    func fetchHabitSchedule(habitId: UUID) async throws -> Habit.ScheduleData?
    func createHabitSchedule(_ item: Habit.ScheduleData, habitId: UUID) async throws -> Habit.ScheduleData
    func updateHabitSchedule(_ item: Habit.ScheduleData, habitId: UUID) async throws -> Habit.ScheduleData
    func deleteHabitSchedule(habitId: UUID) async throws
    
    // Timer
    func fetchHabitTimer(habitId: UUID) async throws -> Habit.TimerData?
    func createHabitTimer(_ item: Habit.TimerData, habitId: UUID) async throws -> Habit.TimerData
    func updateHabitTimer(_ item: Habit.TimerData, habitId: UUID) async throws -> Habit.TimerData
    func deleteHabitTimer(habitId: UUID) async throws
    
    // Recurrence
    func fetchHabitRecurrence(habitId: UUID) async throws -> Habit.RecurrenceData?
    func createHabitRecurrence(_ item: Habit.RecurrenceData, habitId: UUID) async throws -> Habit.RecurrenceData
    func updateHabitRecurrence(_ item: Habit.RecurrenceData, habitId: UUID) async throws
    func deleteHabitRecurrence(habitId: UUID) async throws
    
    // Reminders
    func fetchHabitReminders(habitId: UUID) async throws -> [Habit.ReminderData]
    func createHabitReminder(_ item: Habit.ReminderData, habitId: UUID) async throws -> Habit.ReminderData
    func updateHabitReminder(_ item: Habit.ReminderData) async throws -> Habit.ReminderData
    func deleteHabitReminder(id: UUID) async throws
    func deleteHabitReminders(habitId: UUID) async throws

    // MARK: - Standardized Query Methods (Domain Models)
    func fetchHabitCompletions(userId: UUID, upToDayKey: String?) async throws -> [HabitCompletion]
    func fetchHabitCompletions(habitId: UUID) async throws -> [HabitCompletion]
    func fetchHabitSkips(habitId: UUID) async throws -> [HabitSkip]
    func fetchHabitStats(userId: UUID) async throws -> HabitStats
    func fetchHabitCount(userId: UUID, visionGroupId: UUID) async throws -> Int

    // MARK: - Buddy Up
    func fetchHabitBuddies(habitIds: [UUID]) async throws -> [UUID: HabitFriend]
    func upsertHabitBuddy(habitId: UUID, buddyId: UUID) async throws -> HabitFriend
    func deleteHabitBuddy(habitId: UUID) async throws
    func createHabitBuddyInvite(habitId: UUID, inviteeUserId: UUID) async throws
    func fetchIncomingHabitBuddyInvites(userId: UUID) async throws -> [HabitBuddyInvite]
    func acceptHabitBuddyInvite(inviteId: UUID) async throws
    func declineHabitBuddyInvite(inviteId: UUID) async throws
    func fetchHabitBuddyDayProgress(habitId: UUID, fromDayKey: String, toDayKey: String) async throws -> [HabitBuddyDayProgress]
    
    // MARK: - Specialized Methods (Pillar Verbs Only)
    func createHabit(from draft: HabitDraft, userId: UUID, habitId: UUID) async throws -> UUID
    func updateHabit(id: UUID, from draft: HabitDraft) async throws
    func updateHabits(userId: UUID, fromOldVisionId: UUID, toNewVisionId: UUID) async throws -> Int
    func updateHabitProgress(habitId: UUID, dayKey: String, value: Double, unit: String, completed: Bool, isSkipped: Bool) async throws
    func createHabitProgress(occurrenceId: UUID, value: Double, unit: String, completed: Bool, completedAt: String?) async throws -> HabitOccurrence.ProgressData
    func fetchHabitOccurrenceId(habitId: UUID, dayKey: String) async throws -> UUID?
    func getOrCreateOccurrence(habitId: UUID, dayKey: String) async throws -> HabitOccurrence
    func createHabitOccurrence(habitId: UUID, dayKey: String) async throws -> HabitOccurrence
    func createHabitOccurrence(habitId: UUID, dayKey: String, startAt: Date?) async throws -> HabitOccurrence
    func updateHabitOccurrence(id: UUID, startAt: Date?, endAt: Date?) async throws -> HabitOccurrence
    func fetchHabitBuddyProgress(habitId: UUID, fromDayKey: String, toDayKey: String) async throws -> [HabitBuddyProgress]
    
    // MARK: - Batch Operations (Performance Optimization)
    
    /// Batch-creates missing habit occurrences for all user habits within a date range.
    /// Much faster than creating occurrences one-by-one on cold start.
    /// - Parameters:
    ///   - startDate: Start of the date range (inclusive)
    ///   - endDate: End of the date range (inclusive)
    /// - Returns: Number of occurrences created
    func ensureOccurrences(startDate: Date, endDate: Date) async throws -> Int
    
    // MARK: - Leaderboard Query
    func fetchWeeklyHabitProgress(userIds: [UUID], startKey: String, endKey: String) async throws -> [HabitWeeklyProgress]
}
