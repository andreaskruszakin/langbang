import Foundation

public protocol SecondaryRepositoryProtocol {
    // MARK: - Habit
    func updateHabitProgress(id: UUID, payload: UpdateProg) async throws
    func clearHabitOccurrence(id: UUID) async throws
    func updateSkipHabitProgress(id: UUID, payload: UpdateSkipProg) async throws
    func insertSkipHabitProgress(payload: InsertSkipProg) async throws
    func clearSkippedFlag(id: UUID) async throws
    func callStartCAS(habitId: UUID, dayKey: String, startAt: String, ifMatch: Date) async throws -> String
    func callProgressCAS(habitId: UUID, dayKey: String, value: Double, unit: String, completed: Bool, ifMatch: Date) async throws -> String
    func callUncompleteCAS(habitId: UUID, dayKey: String, ifMatch: Date) async throws -> String
    func updateHabitOccurrence(id: UUID, payload: UpdateOcc) async throws
    func updateHabitOccurrence(id: UUID, startAt: String) async throws
    func resetHabitProgress(id: UUID, payload: ResetProgress) async throws
    func insertHabitOccurrence(payload: InsertOcc) async throws
    func updateCompleteHabitProgress(id: UUID, payload: UpdateCompleteProg) async throws
    func insertCompleteHabitProgress(payload: InsertCompleteProg) async throws
    func updateTrackHabitProgress(id: UUID, payload: UpdateTrackProg) async throws
    func insertTrackHabitProgress(payload: InsertTrackProg) async throws
    func fetchHabitTimezone(id: UUID) async throws -> String?
    func fetchOccurrenceId(habitId: UUID, dayKey: String) async throws -> UUID?
    func fetchProgressId(occurrenceId: UUID) async throws -> UUID?
    func fetchTrackGoalValue(habitId: UUID) async throws -> Int?
    func fetchHabitType(id: UUID) async throws -> String?
    func updateOccurrenceEndAt(id: UUID, endAt: String) async throws
    func fetchHabitHeader(id: UUID) async throws -> HabitHeaderRow?
    func fetchHabit(id: UUID) async throws -> HabitRow?
    func fetchHabitTrackGoal(habitId: UUID) async throws -> HabitTrackGoalRow?
    func fetchHabitRecurrence(habitId: UUID) async throws -> HabitRecurrenceRow?
    func fetchHabitRecurrenceDays(habitId: UUID) async throws -> [HabitRecurrenceDayRow]
    func countHabitCompletions(habitId: UUID) async throws -> Int
    func fetchHabitRecurrenceFrequency(habitId: UUID) async throws -> String?
    func fetchHabitCompletionsCount(habitId: UUID) async throws -> Int
    func fetchHabitRecurrenceMeta(userId: UUID) async throws -> [HabitRecurrenceMetaRow]
    func fetchHabitRecurrenceDays(habitIds: [UUID]) async throws -> [HabitRecurrenceDayRow]
    
    // MARK: - Momentum & Streak
    func fetchHabitForMomentum(id: UUID) async throws -> DBHabit?
    func fetchSkippedDayKeys(habitId: UUID) async throws -> [String]
    func fetchCompletedDayKeysByHabit(habitId: UUID) async throws -> [String]
    
    // MARK: - Metrics & Stats
    func fetchHabitCompletionDays(userId: UUID) async throws -> [HabitCompletionDayRow]
    func fetchUserStats(userId: UUID) async throws -> UserStatsRow?
    func fetchVisionGroups(userId: UUID) async throws -> [VisionGroupRow]
}
