import XCTest
@testable import TunnelVision

final class VisionServiceTests: XCTestCase {
    func testCountHabitsUsesSessionUser() async throws {
        let userId = UUID()
        let visionId = UUID()
        let habitRepository = StubHabitRepository(count: 7)
        let visionRepository = StubVisionRepository()
        let sessionProvider = StubSessionProvider(userId: userId)

        let service = VisionService(
            habitRepository: habitRepository,
            visionRepository: visionRepository,
            sessionProvider: sessionProvider
        )

        let count = try await service.countHabits(in: visionId)
        XCTAssertEqual(count, 7)
        XCTAssertEqual(habitRepository.lastCountCall?.userId, userId)
        XCTAssertEqual(habitRepository.lastCountCall?.visionId, visionId)
    }
}

private final class StubSessionProvider: AuthSessionProviding {
    private let session: UserSession?

    init(userId: UUID?) {
        if let userId {
            self.session = UserSession(userId: userId, email: nil)
        } else {
            self.session = nil
        }
    }

    func getCurrentSession() -> UserSession? {
        session
    }
}

private final class StubVisionRepository: VisionRepositoryProtocol {
    func fetchVisionGroup(id: UUID) async throws -> VisionGroup { unimplemented() }
    func fetchVisionGroups(userId: UUID) async throws -> [VisionGroup] { unimplemented() }
    func createVisionGroup(_ group: VisionGroup) async throws -> VisionGroup { unimplemented() }
    func updateVisionGroup(_ group: VisionGroup) async throws -> VisionGroup { unimplemented() }
    func deleteVisionGroup(id: UUID) async throws { unimplemented() }
    func fetchVisionCapture(id: UUID) async throws -> VisionCapture { unimplemented() }
    func fetchVisionCapture(userId: UUID, visionGroupId: UUID, dayKey: String) async throws -> VisionCapture? { unimplemented() }
    func fetchVisionCaptures(ids: [UUID]) async throws -> [VisionCapture] { unimplemented() }
    func createVisionCapture(_ item: VisionCapture) async throws -> VisionCapture { unimplemented() }
}

private final class StubHabitRepository: HabitRepositoryProtocol {
    struct CountCall { let userId: UUID; let visionId: UUID }

    var lastCountCall: CountCall?
    private let countToReturn: Int

    init(count: Int) {
        self.countToReturn = count
    }

    func fetchHabit(id: UUID) async throws -> Habit { unimplemented() }
    func fetchHabit(id: UUID, forceRefresh: Bool) async throws -> Habit { unimplemented() }
    func fetchHabits(ids: [UUID]) async throws -> [Habit] { unimplemented() }
    func fetchHabits(userId: UUID) async throws -> [Habit] { unimplemented() }
    func fetchHabits(userId: UUID, forceRefresh: Bool) async throws -> [Habit] { unimplemented() }
    func createHabit(_ item: Habit) async throws -> Habit { unimplemented() }
    func deleteHabit(id: UUID) async throws { unimplemented() }
    func fetchHabitsWithBlocks(userId: UUID) async throws -> [(habit: Habit, blocks: [HabitBlock])] { unimplemented() }
    func fetchHabitOccurrence(id: UUID) async throws -> HabitOccurrence { unimplemented() }
    func fetchHabitOccurrences(habitId: UUID, dayKey: String) async throws -> [HabitOccurrence] { unimplemented() }
    func fetchHabitOccurrences(habitId: UUID, fromDayKey: String, toDayKey: String) async throws -> [HabitOccurrence] { unimplemented() }
    func fetchHabitOccurrences(userId: UUID, fromDayKey: String, toDayKey: String) async throws -> [HabitOccurrence] { unimplemented() }
    func createHabitOccurrence(_ item: HabitOccurrence) async throws -> HabitOccurrence { unimplemented() }
    func updateHabitOccurrence(_ item: HabitOccurrence) async throws -> HabitOccurrence { unimplemented() }
    func deleteHabitOccurrence(id: UUID) async throws { unimplemented() }
    func fetchHabitProgress(id: UUID) async throws -> HabitOccurrence.ProgressData { unimplemented() }
    func fetchHabitProgress(occurrenceId: UUID) async throws -> [HabitOccurrence.ProgressData] { unimplemented() }
    func createHabitProgress(_ item: HabitOccurrence.ProgressData, occurrenceId: UUID) async throws -> HabitOccurrence.ProgressData { unimplemented() }
    func updateHabitProgress(_ item: HabitOccurrence.ProgressData) async throws -> HabitOccurrence.ProgressData { unimplemented() }
    func deleteHabitProgress(id: UUID) async throws { unimplemented() }
    func deleteHabitProgress(occurrenceId: UUID) async throws { unimplemented() }
    func fetchHabitBlocks(habitId: UUID) async throws -> [HabitBlock] { unimplemented() }
    func createHabitBlock(_ item: HabitBlock) async throws -> HabitBlock { unimplemented() }
    func updateHabitBlock(_ item: HabitBlock) async throws -> HabitBlock { unimplemented() }
    func deleteHabitBlock(habitId: UUID, itemType: String?) async throws { unimplemented() }
    func fetchHabitTrackGoal(habitId: UUID) async throws -> Habit.TrackGoalData? { unimplemented() }
    func createHabitTrackGoal(_ item: Habit.TrackGoalData, habitId: UUID) async throws -> Habit.TrackGoalData { unimplemented() }
    func updateHabitTrackGoal(_ item: Habit.TrackGoalData, habitId: UUID) async throws -> Habit.TrackGoalData { unimplemented() }
    func deleteHabitTrackGoal(habitId: UUID) async throws { unimplemented() }
    func fetchHabitSchedule(habitId: UUID) async throws -> Habit.ScheduleData? { unimplemented() }
    func createHabitSchedule(_ item: Habit.ScheduleData, habitId: UUID) async throws -> Habit.ScheduleData { unimplemented() }
    func updateHabitSchedule(_ item: Habit.ScheduleData, habitId: UUID) async throws -> Habit.ScheduleData { unimplemented() }
    func deleteHabitSchedule(habitId: UUID) async throws { unimplemented() }
    func fetchHabitTimer(habitId: UUID) async throws -> Habit.TimerData? { unimplemented() }
    func createHabitTimer(_ item: Habit.TimerData, habitId: UUID) async throws -> Habit.TimerData { unimplemented() }
    func updateHabitTimer(_ item: Habit.TimerData, habitId: UUID) async throws -> Habit.TimerData { unimplemented() }
    func deleteHabitTimer(habitId: UUID) async throws { unimplemented() }
    func fetchHabitRecurrence(habitId: UUID) async throws -> Habit.RecurrenceData? { unimplemented() }
    func createHabitRecurrence(_ item: Habit.RecurrenceData, habitId: UUID) async throws -> Habit.RecurrenceData { unimplemented() }
    func updateHabitRecurrence(_ item: Habit.RecurrenceData, habitId: UUID) async throws { unimplemented() }
    func deleteHabitRecurrence(habitId: UUID) async throws { unimplemented() }
    func fetchHabitReminders(habitId: UUID) async throws -> [Habit.ReminderData] { unimplemented() }
    func createHabitReminder(_ item: Habit.ReminderData, habitId: UUID) async throws -> Habit.ReminderData { unimplemented() }
    func updateHabitReminder(_ item: Habit.ReminderData) async throws -> Habit.ReminderData { unimplemented() }
    func deleteHabitReminder(id: UUID) async throws { unimplemented() }
    func deleteHabitReminders(habitId: UUID) async throws { unimplemented() }
    func fetchHabitCompletions(userId: UUID, upToDayKey: String?) async throws -> [HabitCompletion] { unimplemented() }
    func fetchHabitCompletions(habitId: UUID) async throws -> [HabitCompletion] { unimplemented() }
    func fetchHabitSkips(habitId: UUID) async throws -> [HabitSkip] { unimplemented() }
    func fetchHabitStats(userId: UUID) async throws -> HabitStats { unimplemented() }

    func fetchHabitCount(userId: UUID, visionGroupId: UUID) async throws -> Int {
        lastCountCall = CountCall(userId: userId, visionId: visionGroupId)
        return countToReturn
    }

    func updateHabits(userId: UUID, fromOldVisionId: UUID, toNewVisionId: UUID) async throws -> Int { unimplemented() }
    func updateHabitProgress(habitId: UUID, dayKey: String, value: Double, unit: String, completed: Bool) async throws { unimplemented() }
    func createHabitProgress(occurrenceId: UUID, value: Double, unit: String, completed: Bool, completedAt: String?) async throws -> HabitOccurrence.ProgressData { unimplemented() }
    func fetchHabitOccurrenceId(habitId: UUID, dayKey: String) async throws -> UUID? { unimplemented() }
    func createHabitOccurrence(habitId: UUID, dayKey: String) async throws -> HabitOccurrence { unimplemented() }
    func createHabitOccurrence(habitId: UUID, dayKey: String, startAt: Date?) async throws -> HabitOccurrence { unimplemented() }
    func updateHabitOccurrence(id: UUID, startAt: Date?, endAt: Date?) async throws -> HabitOccurrence { unimplemented() }
    func insertHabit(payload: [String: AnyCodable]) async throws -> UUID { unimplemented() }
    func updateHabit(id: UUID, payload: [String: AnyCodable]) async throws { unimplemented() }
    func fetchWeeklyHabitProgress(userIds: [UUID], startKey: String, endKey: String) async throws -> [HabitWeeklyProgress] { unimplemented() }

    private func unimplemented() -> Never {
        fatalError("Not implemented")
    }
}
