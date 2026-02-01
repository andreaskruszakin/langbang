import XCTest
@testable import TunnelVision

final class ProfileDashboardServiceTests: XCTestCase {
    func testFetchVisionSummariesCountsCompleted() async throws {
        let userId = UUID()
        let groupA = VisionGroup(id: UUID(), userId: userId, name: "Health", emoji: "💪", createdAt: Date())
        let groupB = VisionGroup(id: UUID(), userId: userId, name: "Focus", emoji: "🧠", createdAt: Date())

        let habitA = makeHabit(id: UUID(), userId: userId, title: "Workout", groupId: groupA.id)
        let habitB = makeHabit(id: UUID(), userId: userId, title: "Read", groupId: groupB.id)

        let dayKey = "2026-01-26"
        let occA = makeOccurrence(habitId: habitA.id, dayKey: dayKey, completed: true)
        let occB = makeOccurrence(habitId: habitB.id, dayKey: dayKey, completed: false)

        let habitRepo = MockHabitRepository(
            habitsByUser: [userId: [habitA, habitB]],
            occurrencesByUser: [userId: [occA, occB]]
        )
        let visionRepo = MockVisionRepository(groupsByUser: [userId: [groupA, groupB]])
        let edgeRepo = MockEdgeRepository()

        let service = ProfileDashboardService(
            habitRepository: habitRepo,
            visionRepository: visionRepo,
            edgeRepository: edgeRepo
        )

        let summaries = try await service.fetchVisionSummaries(userId: userId, dayKey: dayKey)

        let byId = Dictionary(uniqueKeysWithValues: summaries.map { ($0.id, $0) })
        XCTAssertEqual(byId[groupA.id]?.total, 1)
        XCTAssertEqual(byId[groupA.id]?.completed, 1)
        XCTAssertEqual(byId[groupB.id]?.total, 1)
        XCTAssertEqual(byId[groupB.id]?.completed, 0)
    }

    func testFetchSetupGroupsBuildsSubtitles() async throws {
        let userId = UUID()
        let groupA = VisionGroup(id: UUID(), userId: userId, name: "Health", emoji: nil, createdAt: Date())
        let habit = makeHabit(
            id: UUID(),
            userId: userId,
            title: "Hydrate",
            groupId: groupA.id,
            recurrence: Habit.RecurrenceData(frequency: .daily, days: [])
        )

        let habitRepo = MockHabitRepository(habitsByUser: [userId: [habit]])
        let visionRepo = MockVisionRepository(groupsByUser: [userId: [groupA]])
        let edgeRepo = MockEdgeRepository()

        let service = ProfileDashboardService(
            habitRepository: habitRepo,
            visionRepository: visionRepo,
            edgeRepository: edgeRepo
        )

        let groups = try await service.fetchSetupGroups(userId: userId)
        XCTAssertEqual(groups.count, 1)
        XCTAssertEqual(groups.first?.items.count, 1)
        XCTAssertEqual(groups.first?.items.first?.subtitle, "Daily")
    }
}

// MARK: - Test Helpers

private func makeHabit(
    id: UUID,
    userId: UUID,
    title: String,
    groupId: UUID?,
    type: HabitType = .track,
    recurrence: Habit.RecurrenceData = Habit.RecurrenceData(frequency: .daily, days: []),
    schedule: Habit.ScheduleData? = nil,
    timer: Habit.TimerData? = nil,
    trackGoal: Habit.TrackGoalData? = nil,
    visibility: Habit.HabitVisibility = .public
) -> Habit {
    Habit(
        id: id,
        userId: userId,
        title: title,
        emoji: "🔥",
        habitType: type,
        timezone: TimeZone.current.identifier,
        visibility: visibility,
        visionGroupId: groupId,
        createdAt: Date(),
        updatedAt: Date(),
        schedule: schedule,
        timer: timer,
        trackGoal: trackGoal,
        recurrence: recurrence,
        reminders: []
    )
}

private func makeOccurrence(habitId: UUID, dayKey: String, completed: Bool) -> HabitOccurrence {
    HabitOccurrence(
        id: UUID(),
        habitId: habitId,
        dayKey: dayKey,
        startAt: nil,
        endAt: nil,
        updatedAt: Date(),
        progress: HabitOccurrence.ProgressData(
            id: UUID(),
            value: 1,
            unit: .reps,
            completed: completed,
            completedAt: nil,
            isSkipped: false,
            updatedAt: Date()
        )
    )
}

// MARK: - Mocks

private final class MockHabitRepository: HabitRepositoryProtocol {
    private let habitsByUser: [UUID: [Habit]]
    private let occurrencesByUser: [UUID: [HabitOccurrence]]
    private let completionsByUser: [UUID: [HabitCompletion]]
    private let habitsById: [UUID: Habit]

    init(
        habitsByUser: [UUID: [Habit]] = [:],
        occurrencesByUser: [UUID: [HabitOccurrence]] = [:],
        completionsByUser: [UUID: [HabitCompletion]] = [:]
    ) {
        self.habitsByUser = habitsByUser
        self.occurrencesByUser = occurrencesByUser
        self.completionsByUser = completionsByUser
        self.habitsById = habitsByUser.values.flatMap { $0 }.reduce(into: [:]) { dict, habit in
            dict[habit.id] = habit
        }
    }

    func fetchHabit(id: UUID) async throws -> Habit { habitsById[id] ?? fatalError("Missing habit") }
    func fetchHabit(id: UUID, forceRefresh: Bool) async throws -> Habit { try await fetchHabit(id: id) }
    func fetchHabits(ids: [UUID]) async throws -> [Habit] { ids.compactMap { habitsById[$0] } }
    func fetchHabits(userId: UUID) async throws -> [Habit] { habitsByUser[userId] ?? [] }
    func fetchHabits(userId: UUID, forceRefresh: Bool) async throws -> [Habit] { try await fetchHabits(userId: userId) }
    func createHabit(_ item: Habit) async throws -> Habit { item }
    func deleteHabit(id: UUID) async throws {}

    func fetchHabitsWithBlocks(userId: UUID) async throws -> [(habit: Habit, blocks: [HabitBlock])] { [] }

    func fetchHabitOccurrence(id: UUID) async throws -> HabitOccurrence { fatalError("Not implemented") }
    func fetchHabitOccurrences(habitId: UUID, dayKey: String) async throws -> [HabitOccurrence] { fatalError("Not implemented") }
    func fetchHabitOccurrences(habitId: UUID, fromDayKey: String, toDayKey: String) async throws -> [HabitOccurrence] { fatalError("Not implemented") }
    func fetchHabitOccurrences(userId: UUID, fromDayKey: String, toDayKey: String) async throws -> [HabitOccurrence] {
        let all = occurrencesByUser[userId] ?? []
        return all.filter { $0.dayKey >= fromDayKey && $0.dayKey <= toDayKey }
    }
    func createHabitOccurrence(_ item: HabitOccurrence) async throws -> HabitOccurrence { item }
    func updateHabitOccurrence(_ item: HabitOccurrence) async throws -> HabitOccurrence { item }
    func deleteHabitOccurrence(id: UUID) async throws {}

    func fetchHabitProgress(id: UUID) async throws -> HabitOccurrence.ProgressData { fatalError("Not implemented") }
    func fetchHabitProgress(occurrenceId: UUID) async throws -> [HabitOccurrence.ProgressData] { fatalError("Not implemented") }
    func createHabitProgress(_ item: HabitOccurrence.ProgressData, occurrenceId: UUID) async throws -> HabitOccurrence.ProgressData { item }
    func updateHabitProgress(_ item: HabitOccurrence.ProgressData) async throws -> HabitOccurrence.ProgressData { item }
    func deleteHabitProgress(id: UUID) async throws {}
    func deleteHabitProgress(occurrenceId: UUID) async throws {}

    func fetchHabitBlocks(habitId: UUID) async throws -> [HabitBlock] { [] }
    func createHabitBlock(_ item: HabitBlock) async throws -> HabitBlock { item }
    func updateHabitBlock(_ item: HabitBlock) async throws -> HabitBlock { item }
    func deleteHabitBlock(habitId: UUID, itemType: String?) async throws {}

    func fetchHabitTrackGoal(habitId: UUID) async throws -> Habit.TrackGoalData? { nil }
    func createHabitTrackGoal(_ item: Habit.TrackGoalData, habitId: UUID) async throws -> Habit.TrackGoalData { item }
    func updateHabitTrackGoal(_ item: Habit.TrackGoalData, habitId: UUID) async throws -> Habit.TrackGoalData { item }
    func deleteHabitTrackGoal(habitId: UUID) async throws {}

    func fetchHabitSchedule(habitId: UUID) async throws -> Habit.ScheduleData? { nil }
    func createHabitSchedule(_ item: Habit.ScheduleData, habitId: UUID) async throws -> Habit.ScheduleData { item }
    func updateHabitSchedule(_ item: Habit.ScheduleData, habitId: UUID) async throws -> Habit.ScheduleData { item }
    func deleteHabitSchedule(habitId: UUID) async throws {}

    func fetchHabitTimer(habitId: UUID) async throws -> Habit.TimerData? { nil }
    func createHabitTimer(_ item: Habit.TimerData, habitId: UUID) async throws -> Habit.TimerData { item }
    func updateHabitTimer(_ item: Habit.TimerData, habitId: UUID) async throws -> Habit.TimerData { item }
    func deleteHabitTimer(habitId: UUID) async throws {}

    func fetchHabitRecurrence(habitId: UUID) async throws -> Habit.RecurrenceData? { nil }
    func createHabitRecurrence(_ item: Habit.RecurrenceData, habitId: UUID) async throws -> Habit.RecurrenceData { item }
    func updateHabitRecurrence(_ item: Habit.RecurrenceData, habitId: UUID) async throws {}
    func deleteHabitRecurrence(habitId: UUID) async throws {}

    func fetchHabitReminders(habitId: UUID) async throws -> [Habit.ReminderData] { [] }
    func createHabitReminder(_ item: Habit.ReminderData, habitId: UUID) async throws -> Habit.ReminderData { item }
    func updateHabitReminder(_ item: Habit.ReminderData) async throws -> Habit.ReminderData { item }
    func deleteHabitReminder(id: UUID) async throws {}
    func deleteHabitReminders(habitId: UUID) async throws {}

    func fetchHabitCompletions(userId: UUID, upToDayKey: String?) async throws -> [HabitCompletion] { completionsByUser[userId] ?? [] }
    func fetchHabitCompletions(habitId: UUID) async throws -> [HabitCompletion] { [] }
    func fetchHabitSkips(habitId: UUID) async throws -> [HabitSkip] { [] }
    func fetchHabitStats(userId: UUID) async throws -> HabitStats { HabitStats(habitsDoneToday: 0) }
    func fetchHabitCount(userId: UUID, visionGroupId: UUID) async throws -> Int { 0 }

    func updateHabits(userId: UUID, fromOldVisionId: UUID, toNewVisionId: UUID) async throws -> Int { 0 }
    func updateHabitProgress(habitId: UUID, dayKey: String, value: Double, unit: String, completed: Bool) async throws {}
    func createHabitProgress(occurrenceId: UUID, value: Double, unit: String, completed: Bool, completedAt: String?) async throws -> HabitOccurrence.ProgressData {
        HabitOccurrence.ProgressData(id: UUID(), value: value, unit: .reps, completed: completed, completedAt: nil, isSkipped: false, updatedAt: Date())
    }
    func fetchHabitOccurrenceId(habitId: UUID, dayKey: String) async throws -> UUID? { nil }
    func createHabitOccurrence(habitId: UUID, dayKey: String) async throws -> HabitOccurrence { fatalError("Not implemented") }
    func createHabitOccurrence(habitId: UUID, dayKey: String, startAt: Date?) async throws -> HabitOccurrence { fatalError("Not implemented") }
    func updateHabitOccurrence(id: UUID, startAt: Date?, endAt: Date?) async throws -> HabitOccurrence { fatalError("Not implemented") }

    func ensureOccurrences(startDate: Date, endDate: Date) async throws -> Int { 0 }
    func insertHabit(payload: [String: AnyCodable]) async throws -> UUID { UUID() }
    func updateHabit(id: UUID, payload: [String: AnyCodable]) async throws {}

    func fetchWeeklyHabitProgress(userIds: [UUID], startKey: String, endKey: String) async throws -> [HabitWeeklyProgress] { [] }
}

private final class MockVisionRepository: VisionRepositoryProtocol {
    private let groupsByUser: [UUID: [VisionGroup]]

    init(groupsByUser: [UUID: [VisionGroup]] = [:]) {
        self.groupsByUser = groupsByUser
    }

    func fetchVisionGroup(id: UUID) async throws -> VisionGroup { fatalError("Not implemented") }
    func fetchVisionGroups(userId: UUID) async throws -> [VisionGroup] { groupsByUser[userId] ?? [] }
    func createVisionGroup(_ group: VisionGroup) async throws -> VisionGroup { group }
    func updateVisionGroup(_ group: VisionGroup) async throws -> VisionGroup { group }
    func deleteVisionGroup(id: UUID) async throws {}

    func fetchVisionCapture(id: UUID) async throws -> VisionCapture { fatalError("Not implemented") }
    func fetchVisionCapture(userId: UUID, visionGroupId: UUID, dayKey: String) async throws -> VisionCapture? { nil }
    func fetchVisionCaptures(ids: [UUID]) async throws -> [VisionCapture] { [] }
    func createVisionCapture(_ item: VisionCapture) async throws -> VisionCapture { item }
}

private final class MockEdgeRepository: EdgeRepositoryProtocol {
    var percentileRank: Int? = nil
    func callStartCAS(habitId: UUID, dayKey: String, startAt: String, ifMatch: Date) async throws -> String { "" }
    func callProgressCAS(habitId: UUID, dayKey: String, value: Double, unit: String, completed: Bool, ifMatch: Date) async throws -> String { "" }
    func callUncompleteCAS(habitId: UUID, dayKey: String, ifMatch: Date) async throws -> String { "" }
    func fetchPercentileRank(userId: UUID) async throws -> Int? { percentileRank }
}
