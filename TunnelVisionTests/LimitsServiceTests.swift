import XCTest
@testable import TunnelVision

final class LimitsServiceTests: XCTestCase {
    func testFetchRequestsIncludesOnlyHabitsScheduledForSenderToday() async throws {
        let viewerId = UUID()
        let senderId = UUID()
        let now = makeDate("2026-04-10T12:00:00Z")
        let dayKey = "2026-04-10"

        let dailyHabit = makeHabit(
            id: UUID(),
            userId: senderId,
            title: "Read",
            timezone: "UTC",
            recurrence: .init(frequency: .daily, days: [])
        )
        let fridayHabit = makeHabit(
            id: UUID(),
            userId: senderId,
            title: "Workout",
            timezone: "UTC",
            recurrence: .init(frequency: .custom, days: [5])
        )
        let saturdayHabit = makeHabit(
            id: UUID(),
            userId: senderId,
            title: "Deep clean",
            timezone: "UTC",
            recurrence: .init(frequency: .custom, days: [6])
        )

        let service = LimitsService(
            limitsRepository: StubLimitsRepository(
                publicCompletionsByDayKey: [
                    dayKey: [
                        (habitId: dailyHabit.id, completed: true),
                        (habitId: saturdayHabit.id, completed: true)
                    ]
                ]
            ),
            unlockRequestRepository: StubUnlockRequestRepository(
                incomingRows: [
                    makeIncomingRow(requesterId: senderId, approverId: viewerId)
                ]
            ),
            profileRepository: StubProfileRepository(
                profilesById: [senderId: makeUser(id: senderId, username: "friend")]
            ),
            habitRepository: StubHabitRepository(
                habitsByUser: [senderId: [dailyHabit, fridayHabit, saturdayHabit]]
            ),
            sessionProvider: StubSessionProvider(userId: viewerId),
            nowProvider: { now }
        )

        let requests = try await service.fetchRequests()
        let habits = try XCTUnwrap(requests.incoming.first?.senderHabits)

        XCTAssertEqual(habits.map(\.name), ["Read", "Workout"])
        XCTAssertEqual(habits.first(where: { $0.name == "Read" })?.isCompleted, true)
        XCTAssertEqual(habits.first(where: { $0.name == "Workout" })?.isCompleted, false)
        XCTAssertFalse(habits.contains(where: { $0.name == "Deep clean" }))
    }

    func testFetchRequestsResolvesTodayUsingSenderHabitTimezone() async throws {
        let viewerId = UUID()
        let senderId = UUID()
        let now = makeDate("2026-04-10T00:30:00Z")
        let senderDayKey = "2026-04-09"

        let thursdayHabit = makeHabit(
            id: UUID(),
            userId: senderId,
            title: "Journal",
            timezone: "America/Los_Angeles",
            recurrence: .init(frequency: .custom, days: [4])
        )
        let fridayHabit = makeHabit(
            id: UUID(),
            userId: senderId,
            title: "Plan week",
            timezone: "America/Los_Angeles",
            recurrence: .init(frequency: .custom, days: [5])
        )

        let limitsRepository = StubLimitsRepository(
            publicCompletionsByDayKey: [
                senderDayKey: [(habitId: thursdayHabit.id, completed: true)]
            ]
        )

        let service = LimitsService(
            limitsRepository: limitsRepository,
            unlockRequestRepository: StubUnlockRequestRepository(
                incomingRows: [
                    makeIncomingRow(requesterId: senderId, approverId: viewerId)
                ]
            ),
            profileRepository: StubProfileRepository(
                profilesById: [senderId: makeUser(id: senderId, username: "friend")]
            ),
            habitRepository: StubHabitRepository(
                habitsByUser: [senderId: [thursdayHabit, fridayHabit]]
            ),
            sessionProvider: StubSessionProvider(userId: viewerId),
            nowProvider: { now }
        )

        let requests = try await service.fetchRequests()
        let habits = try XCTUnwrap(requests.incoming.first?.senderHabits)

        XCTAssertEqual(limitsRepository.requestedDayKeys, [senderDayKey])
        XCTAssertEqual(habits.map(\.name), ["Journal"])
        XCTAssertEqual(habits.first?.isCompleted, true)
    }
}

// MARK: - Test Helpers

private func makeDate(_ iso8601: String) -> Date {
    let formatter = ISO8601DateFormatter()
    formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]

    if let date = formatter.date(from: iso8601) {
        return date
    }

    formatter.formatOptions = [.withInternetDateTime]
    return formatter.date(from: iso8601) ?? Date(timeIntervalSince1970: 0)
}

private func makeHabit(
    id: UUID,
    userId: UUID,
    title: String,
    timezone: String,
    recurrence: Habit.RecurrenceData
) -> Habit {
    Habit(
        id: id,
        userId: userId,
        title: title,
        emoji: "🔥",
        habitType: .track,
        timezone: timezone,
        visibility: .public,
        visionGroupId: nil,
        createdAt: Date(),
        updatedAt: Date(),
        schedule: nil,
        timer: nil,
        trackGoal: nil,
        recurrence: recurrence,
        reminders: []
    )
}

private func makeIncomingRow(requesterId: UUID, approverId: UUID) -> UnlockRequestRow {
    UnlockRequestRow(
        id: UUID(),
        requesterId: requesterId,
        approverId: approverId,
        timeRequestedMinutes: 15,
        pleaMessage: "please",
        responseMessage: nil,
        status: "pending",
        createdAt: Date()
    )
}

private func makeUser(id: UUID, username: String) -> AppUser {
    AppUser(
        id: id,
        username: username,
        displayName: username,
        email: "\(username)@example.com",
        phoneNumber: nil,
        profileImageUrl: nil,
        createdAt: Date(),
        updatedAt: Date(),
        isPremium: false,
        showHabitsOnPublicProfile: true,
        stats: UserStats()
    )
}

// MARK: - Stubs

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

private final class StubLimitsRepository: LimitsRepositoryProtocol, @unchecked Sendable {
    let publicCompletionsByDayKey: [String: [(habitId: UUID, completed: Bool)]]
    private(set) var requestedDayKeys: [String] = []

    init(publicCompletionsByDayKey: [String: [(habitId: UUID, completed: Bool)]]) {
        self.publicCompletionsByDayKey = publicCompletionsByDayKey
    }

    func fetchPublicHabitCompletions(userId: UUID, dayKey: String) async throws -> [(habitId: UUID, completed: Bool)] {
        requestedDayKeys.append(dayKey)
        return publicCompletionsByDayKey[dayKey] ?? []
    }

    func fetchDailyLimits(userId: UUID) async throws -> [DailyLimit] { throw RepositoryStubError.notStubbed }
    func createDailyLimit(userId: UUID, appName: String, appBundleId: String?, minutesPerDay: Int, activeDays: Set<Weekday>, appTokens: [String], categoryTokens: [String], webDomainTokens: [String]) async throws -> DailyLimit { throw RepositoryStubError.notStubbed }
    func deleteDailyLimit(id: UUID) async throws { throw RepositoryStubError.notStubbed }
    func fetchFocusSchedules(userId: UUID) async throws -> [FocusSchedule] { throw RepositoryStubError.notStubbed }
    func createFocusSchedule(userId: UUID, name: String, emoji: String, startHour: Int, startMinute: Int, endHour: Int, endMinute: Int, activeDays: Set<Weekday>, blockedApps: [(name: String, bundleId: String?, appTokens: [String], categoryTokens: [String], webDomainTokens: [String])]) async throws -> FocusSchedule { throw RepositoryStubError.notStubbed }
    func updateFocusScheduleActive(id: UUID, isActive: Bool) async throws { throw RepositoryStubError.notStubbed }
    func deleteFocusSchedule(id: UUID) async throws { throw RepositoryStubError.notStubbed }
    func fetchAlwaysBlockedApps(userId: UUID) async throws -> [BlockedAppInfo] { throw RepositoryStubError.notStubbed }
    func addAlwaysBlockedApp(userId: UUID, appName: String, appBundleId: String?, activeDays: Set<Weekday>, appTokens: [String], categoryTokens: [String], webDomainTokens: [String]) async throws -> BlockedAppInfo { throw RepositoryStubError.notStubbed }
    func removeAlwaysBlockedApp(id: UUID) async throws { throw RepositoryStubError.notStubbed }
    func notifyFriendsOfLimitChange(userId: UUID, action: String, appName: String?) async throws { }
}

private final class StubUnlockRequestRepository: UnlockRequestRepositoryProtocol {
    let incomingRows: [UnlockRequestRow]
    let outgoingRows: [UnlockRequestRow]

    init(incomingRows: [UnlockRequestRow] = [], outgoingRows: [UnlockRequestRow] = []) {
        self.incomingRows = incomingRows
        self.outgoingRows = outgoingRows
    }

    func fetchIncomingRequests(approverId: UUID) async throws -> [UnlockRequestRow] { incomingRows }
    func fetchOutgoingRequests(requesterId: UUID) async throws -> [UnlockRequestRow] { outgoingRows }
    func createUnlockRequest(requesterId: UUID, approverId: UUID, requestedApplicationToken: String?, requestedCategoryToken: String?, timeMinutes: Int, plea: String) async throws -> UnlockRequestRow { throw RepositoryStubError.notStubbed }
    func deleteRequest(id: UUID) async throws { throw RepositoryStubError.notStubbed }
    func respondToRequest(id: UUID, status: String, responseMessage: String?) async throws { throw RepositoryStubError.notStubbed }
    func sendNotification(requestId: UUID) async throws -> UnlockRequestNotificationDelivery { throw RepositoryStubError.notStubbed }
}

private final class StubProfileRepository: ProfileRepositoryProtocol {
    let profilesById: [UUID: AppUser]

    init(profilesById: [UUID: AppUser]) {
        self.profilesById = profilesById
    }

    func fetchProfiles(ids: [UUID]) async throws -> [AppUser] {
        ids.compactMap { profilesById[$0] }
    }

    func fetchProfile(id: UUID) async throws -> AppUser {
        guard let profile = profilesById[id] else { throw RepositoryStubError.notStubbed }
        return profile
    }
    func fetchProfiles(query: String, limit: Int) async throws -> [AppUser] { throw RepositoryStubError.notStubbed }
    func fetchCurrentProfile() async throws -> AppUser? { throw RepositoryStubError.notStubbed }
    func createProfile(_ user: AppUser) async throws -> AppUser { throw RepositoryStubError.notStubbed }
    func updateProfile(_ user: AppUser) async throws -> AppUser { throw RepositoryStubError.notStubbed }
    func updateProfileFields(id: UUID, username: String?, displayName: String?, profileImageUrl: String?, showHabitsOnPublicProfile: Bool?) async throws -> AppUser { throw RepositoryStubError.notStubbed }
    func deleteProfile(id: UUID) async throws { throw RepositoryStubError.notStubbed }
    func createUserReport(_ report: UserReport) async throws -> UserReport { throw RepositoryStubError.notStubbed }
    func fetchUsernameAvailability(username: String) async throws -> Bool { throw RepositoryStubError.notStubbed }
    func createProfileImage(path: String, data: Data, contentType: String, cacheControl: String) async throws { throw RepositoryStubError.notStubbed }
    func fetchProfileImageURL(path: String) async throws -> URL { throw RepositoryStubError.notStubbed }
}

private final class StubHabitRepository: HabitRepositoryProtocol, @unchecked Sendable {
    let habitsByUser: [UUID: [Habit]]

    init(habitsByUser: [UUID: [Habit]]) {
        self.habitsByUser = habitsByUser
    }

    func fetchHabits(userId: UUID) async throws -> [Habit] { habitsByUser[userId] ?? [] }
    func fetchHabits(userId: UUID, forceRefresh: Bool) async throws -> [Habit] { try await fetchHabits(userId: userId) }
}
