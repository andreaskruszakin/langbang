import XCTest
@testable import TunnelVision

final class ProfileDashboardServiceTests: XCTestCase {
    func testFetchVisionSummariesCountsCompleted() async throws {
        let userId = UUID()
        let groupA = VisionGroup(id: UUID(), userId: userId, name: "Health", emoji: "💪", colorHex: nil, createdAt: Date())
        let groupB = VisionGroup(id: UUID(), userId: userId, name: "Focus", emoji: "🧠", colorHex: nil, createdAt: Date())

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
        let groupA = VisionGroup(id: UUID(), userId: userId, name: "Health", emoji: nil, colorHex: nil, createdAt: Date())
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

private final class MockHabitRepository: HabitRepositoryProtocol, @unchecked Sendable {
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

    func fetchHabit(id: UUID) async throws -> Habit {
        guard let habit = habitsById[id] else { throw RepositoryStubError.notStubbed }
        return habit
    }
    func fetchHabits(ids: [UUID]) async throws -> [Habit] { ids.compactMap { habitsById[$0] } }
    func fetchHabits(userId: UUID) async throws -> [Habit] { habitsByUser[userId] ?? [] }
    func fetchHabits(userId: UUID, forceRefresh: Bool) async throws -> [Habit] { try await fetchHabits(userId: userId) }
    func fetchHabitOccurrences(userId: UUID, fromDayKey: String, toDayKey: String) async throws -> [HabitOccurrence] {
        let all = occurrencesByUser[userId] ?? []
        return all.filter { $0.dayKey >= fromDayKey && $0.dayKey <= toDayKey }
    }
    func fetchHabitCompletions(userId: UUID, upToDayKey: String?) async throws -> [HabitCompletion] { completionsByUser[userId] ?? [] }
}

private final class MockVisionRepository: VisionRepositoryProtocol {
    private let groupsByUser: [UUID: [VisionGroup]]

    init(groupsByUser: [UUID: [VisionGroup]] = [:]) {
        self.groupsByUser = groupsByUser
    }

    func fetchVisionGroup(id: UUID) async throws -> VisionGroup { throw RepositoryStubError.notStubbed }
    func fetchVisionGroups(userId: UUID) async throws -> [VisionGroup] { groupsByUser[userId] ?? [] }
    func createVisionGroup(_ group: VisionGroup) async throws -> VisionGroup { group }
    func updateVisionGroup(_ group: VisionGroup) async throws -> VisionGroup { group }
    func deleteVisionGroup(id: UUID) async throws {}

    func fetchVisionCapture(id: UUID) async throws -> VisionCapture { throw RepositoryStubError.notStubbed }
    func fetchVisionCapture(userId: UUID, visionGroupId: UUID, dayKey: String) async throws -> VisionCapture? { nil }
    func fetchVisionCaptures(ids: [UUID]) async throws -> [VisionCapture] { [] }
    func createVisionCapture(_ item: VisionCapture) async throws -> VisionCapture { item }
}

private final class MockEdgeRepository: EdgeRepositoryProtocol, @unchecked Sendable {
    var percentileRank: Int? = nil
    func fetchPercentileRank(userId: UUID) async throws -> Int? { percentileRank }
}
