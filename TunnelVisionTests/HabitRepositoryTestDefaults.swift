import Foundation
@testable import TunnelVision

/// Thrown by a test double for a call its test did not expect.
enum RepositoryStubError: Error { case notStubbed }

/// Default answers for every repository call, so a test double only writes the few methods its test
/// cares about. Lists come back empty, optionals nil, and single-record fetches throw.
extension HabitRepositoryProtocol {
    func fetchHabit(id: UUID) async throws -> Habit { throw RepositoryStubError.notStubbed }
    func fetchHabit(id: UUID, forceRefresh: Bool) async throws -> Habit { throw RepositoryStubError.notStubbed }
    func fetchHabits(ids: [UUID]) async throws -> [Habit] { [] }
    func fetchHabits(userId: UUID) async throws -> [Habit] { [] }
    func fetchHabits(userId: UUID, forceRefresh: Bool) async throws -> [Habit] { [] }
    func fetchCachedHabitCount(userId: UUID) async -> Int? { nil }
    func createHabit(_ item: Habit) async throws -> Habit { throw RepositoryStubError.notStubbed }
    func deleteHabit(id: UUID) async throws {}
    func fetchHabitsWithBlocks(userId: UUID) async throws -> [(habit: Habit, blocks: [HabitBlock])] { [] }
    func fetchHabitOccurrence(id: UUID) async throws -> HabitOccurrence { throw RepositoryStubError.notStubbed }
    func fetchHabitOccurrences(habitId: UUID, dayKey: String) async throws -> [HabitOccurrence] { [] }
    func fetchHabitOccurrences(habitId: UUID, fromDayKey: String, toDayKey: String) async throws -> [HabitOccurrence] { [] }
    func fetchHabitOccurrences(userId: UUID, fromDayKey: String, toDayKey: String) async throws -> [HabitOccurrence] { [] }
    func createHabitOccurrence(_ item: HabitOccurrence) async throws -> HabitOccurrence { throw RepositoryStubError.notStubbed }
    func updateHabitOccurrence(_ item: HabitOccurrence) async throws -> HabitOccurrence { throw RepositoryStubError.notStubbed }
    func deleteHabitOccurrence(id: UUID) async throws {}
    func fetchHabitProgress(id: UUID) async throws -> HabitOccurrence.ProgressData { throw RepositoryStubError.notStubbed }
    func fetchHabitProgress(occurrenceId: UUID) async throws -> [HabitOccurrence.ProgressData] { [] }
    func createHabitProgress(_ item: HabitOccurrence.ProgressData, occurrenceId: UUID) async throws -> HabitOccurrence.ProgressData { throw RepositoryStubError.notStubbed }
    func updateHabitProgress(_ item: HabitOccurrence.ProgressData) async throws -> HabitOccurrence.ProgressData { throw RepositoryStubError.notStubbed }
    func deleteHabitProgress(id: UUID) async throws {}
    func deleteHabitProgress(occurrenceId: UUID) async throws {}
    func fetchHabitBlocks(habitId: UUID) async throws -> [HabitBlock] { [] }
    func createHabitBlock(_ item: HabitBlock) async throws -> HabitBlock { throw RepositoryStubError.notStubbed }
    func updateHabitBlock(_ item: HabitBlock) async throws -> HabitBlock { throw RepositoryStubError.notStubbed }
    func deleteHabitBlock(habitId: UUID, itemType: String?) async throws {}
    func fetchHabitTrackGoal(habitId: UUID) async throws -> Habit.TrackGoalData? { nil }
    func createHabitTrackGoal(_ item: Habit.TrackGoalData, habitId: UUID) async throws -> Habit.TrackGoalData { throw RepositoryStubError.notStubbed }
    func updateHabitTrackGoal(_ item: Habit.TrackGoalData, habitId: UUID) async throws -> Habit.TrackGoalData { throw RepositoryStubError.notStubbed }
    func deleteHabitTrackGoal(habitId: UUID) async throws {}
    func fetchHabitSchedule(habitId: UUID) async throws -> Habit.ScheduleData? { nil }
    func createHabitSchedule(_ item: Habit.ScheduleData, habitId: UUID) async throws -> Habit.ScheduleData { throw RepositoryStubError.notStubbed }
    func updateHabitSchedule(_ item: Habit.ScheduleData, habitId: UUID) async throws -> Habit.ScheduleData { throw RepositoryStubError.notStubbed }
    func deleteHabitSchedule(habitId: UUID) async throws {}
    func fetchHabitTimer(habitId: UUID) async throws -> Habit.TimerData? { nil }
    func createHabitTimer(_ item: Habit.TimerData, habitId: UUID) async throws -> Habit.TimerData { throw RepositoryStubError.notStubbed }
    func updateHabitTimer(_ item: Habit.TimerData, habitId: UUID) async throws -> Habit.TimerData { throw RepositoryStubError.notStubbed }
    func deleteHabitTimer(habitId: UUID) async throws {}
    func fetchHabitRecurrence(habitId: UUID) async throws -> Habit.RecurrenceData? { nil }
    func createHabitRecurrence(_ item: Habit.RecurrenceData, habitId: UUID) async throws -> Habit.RecurrenceData { throw RepositoryStubError.notStubbed }
    func updateHabitRecurrence(_ item: Habit.RecurrenceData, habitId: UUID) async throws {}
    func deleteHabitRecurrence(habitId: UUID) async throws {}
    func fetchHabitReminders(habitId: UUID) async throws -> [Habit.ReminderData] { [] }
    func createHabitReminder(_ item: Habit.ReminderData, habitId: UUID) async throws -> Habit.ReminderData { throw RepositoryStubError.notStubbed }
    func updateHabitReminder(_ item: Habit.ReminderData) async throws -> Habit.ReminderData { throw RepositoryStubError.notStubbed }
    func deleteHabitReminder(id: UUID) async throws {}
    func deleteHabitReminders(habitId: UUID) async throws {}
    func fetchHabitCompletions(userId: UUID, upToDayKey: String?) async throws -> [HabitCompletion] { [] }
    func fetchHabitCompletions(habitId: UUID) async throws -> [HabitCompletion] { [] }
    func fetchHabitSkips(habitId: UUID) async throws -> [HabitSkip] { [] }
    func fetchHabitStats(userId: UUID) async throws -> HabitStats { throw RepositoryStubError.notStubbed }
    func fetchHabitCount(userId: UUID, visionGroupId: UUID) async throws -> Int { 0 }
    func fetchHabitBuddies(habitIds: [UUID]) async throws -> [UUID: HabitFriend] { [:] }
    func upsertHabitBuddy(habitId: UUID, buddyId: UUID) async throws -> HabitFriend { throw RepositoryStubError.notStubbed }
    func deleteHabitBuddy(habitId: UUID) async throws {}
    func createHabitBuddyInvite(habitId: UUID, inviteeUserId: UUID) async throws {}
    func fetchIncomingHabitBuddyInvites(userId: UUID) async throws -> [HabitBuddyInvite] { [] }
    func acceptHabitBuddyInvite(inviteId: UUID) async throws {}
    func declineHabitBuddyInvite(inviteId: UUID) async throws {}
    func fetchHabitBuddyDayProgress(habitId: UUID, fromDayKey: String, toDayKey: String) async throws -> [HabitBuddyDayProgress] { [] }
    func createHabit(from draft: HabitDraft, userId: UUID, habitId: UUID) async throws -> UUID { throw RepositoryStubError.notStubbed }
    func updateHabit(id: UUID, from draft: HabitDraft) async throws {}
    func updateHabits(userId: UUID, fromOldVisionId: UUID, toNewVisionId: UUID) async throws -> Int { 0 }
    func updateHabitProgress(habitId: UUID, dayKey: String, value: Double, unit: String, completed: Bool, isSkipped: Bool) async throws {}
    func createHabitProgress(occurrenceId: UUID, value: Double, unit: String, completed: Bool, completedAt: String?) async throws -> HabitOccurrence.ProgressData { throw RepositoryStubError.notStubbed }
    func fetchHabitOccurrenceId(habitId: UUID, dayKey: String) async throws -> UUID? { nil }
    func getOrCreateOccurrence(habitId: UUID, dayKey: String) async throws -> HabitOccurrence { throw RepositoryStubError.notStubbed }
    func createHabitOccurrence(habitId: UUID, dayKey: String) async throws -> HabitOccurrence { throw RepositoryStubError.notStubbed }
    func createHabitOccurrence(habitId: UUID, dayKey: String, startAt: Date?) async throws -> HabitOccurrence { throw RepositoryStubError.notStubbed }
    func updateHabitOccurrence(id: UUID, startAt: Date?, endAt: Date?) async throws -> HabitOccurrence { throw RepositoryStubError.notStubbed }
    func fetchHabitBuddyProgress(habitId: UUID, fromDayKey: String, toDayKey: String) async throws -> [HabitBuddyProgress] { [] }
    func ensureOccurrences(startDate: Date, endDate: Date) async throws -> Int { 0 }
    func fetchWeeklyHabitProgress(userIds: [UUID], startKey: String, endKey: String) async throws -> [HabitWeeklyProgress] { [] }
}
