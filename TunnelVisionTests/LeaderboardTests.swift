import XCTest
@testable import TunnelVision

@MainActor
final class LeaderboardTests: XCTestCase {
    func testViewModelReloadsWhenMetricChanges() async throws {
        let userId = UUID()
        let authStore = MockAuthStore(
            session: UserSession(userId: userId, email: "me@example.com"),
            userProfile: makeUser(id: userId, username: "me")
        )
        let avatarStore = AvatarStore()
        let viewModel = LeaderboardViewModel(
            service: MockLeaderboardService(),
            authStore: authStore,
            avatarStore: avatarStore
        )

        await viewModel.load()
        XCTAssertEqual(viewModel.entries.first?.streaks, 33)

        viewModel.metric = .habitsDone
        await viewModel.load()

        XCTAssertEqual(viewModel.entries.first?.habitsDone, 140)
        let me = try XCTUnwrap(viewModel.entries.first { $0.username == "me" })
        XCTAssertEqual(avatarStore.record(for: me.id.uuidString)?.username, "me")
    }

    func testLeaderboardServiceUsesProfileBackedStreakForStreakMetric() async throws {
        let currentUserId = UUID()
        let friendId = UUID()
        let friendRepository = MockFriendRepository(
            friends: [
                Friend(
                    id: UUID(),
                    requesterId: currentUserId,
                    addresseeId: friendId,
                    status: .accepted,
                    createdAt: Date()
                )
            ]
        )
        let profileRepository = MockProfileRepository(
            usersById: [
                currentUserId: makeUser(
                    id: currentUserId,
                    username: "me",
                    dayStreak: 30,
                    loginStreak: 7
                ),
                friendId: makeUser(
                    id: friendId,
                    username: "friend",
                    dayStreak: 8,
                    loginStreak: 4
                )
            ]
        )
        let habitRepository = MockHabitRepository(
            completionsByUser: [
                currentUserId: makeCompletionDays(count: 7),
                friendId: makeCompletionDays(count: 12)
            ]
        )
        let service = LeaderboardService(
            friendRepository: friendRepository,
            profileRepository: profileRepository,
            habitRepository: habitRepository
        )

        let entries = try await service.fetchLeaderboard(for: currentUserId, metric: .streaks)

        XCTAssertEqual(entries.first?.id, currentUserId)
        XCTAssertEqual(entries.first?.streaks, 30)
        XCTAssertEqual(entries.last?.id, friendId)
        XCTAssertEqual(entries.last?.streaks, 8)
    }

    func testRepositoryPrefersFreshRemoteOverCachedHit() async throws {
        let userId = UUID()
        let cacheRegistry = CacheRegistry()
        let cachedEntries = [LeaderboardEntry(username: "cached", avatarURL: nil, streaks: 3, habitsDone: 1)]
        let freshEntries = [LeaderboardEntry(username: "fresh", avatarURL: nil, streaks: 9, habitsDone: 4)]
        let remote = SequencedLeaderboardRemote(
            results: [
                .success(cachedEntries),
                .success(freshEntries)
            ]
        )
        let repository = SyncingLeaderboardRepository(remote: remote, cacheRegistry: cacheRegistry)

        _ = try await repository.fetchLeaderboard(for: userId, metric: .streaks)
        let secondLoad = try await repository.fetchLeaderboard(for: userId, metric: .streaks)

        XCTAssertEqual(remote.callCount, 2)
        XCTAssertEqual(secondLoad.map(\.username), ["fresh"])
    }

    func testRepositoryScopesCachePerUser() async throws {
        let firstUserId = UUID()
        let secondUserId = UUID()
        let cacheRegistry = CacheRegistry()
        let remote = SequencedLeaderboardRemote(
            results: [
                .success([LeaderboardEntry(username: "first-user", avatarURL: nil, streaks: 5, habitsDone: 2)]),
                .failure(TestError.expectedFailure)
            ]
        )
        let repository = SyncingLeaderboardRepository(remote: remote, cacheRegistry: cacheRegistry)

        _ = try await repository.fetchLeaderboard(for: firstUserId, metric: .streaks)

        do {
            _ = try await repository.fetchLeaderboard(for: secondUserId, metric: .streaks)
            XCTFail("Expected second user to miss cache and surface the remote failure")
        } catch {
            XCTAssertEqual(error as? TestError, .expectedFailure)
        }
    }
}

private enum TestError: Error, Equatable {
    case expectedFailure
}

private final class MockAuthStore: AuthStoreProtocol {
    private let storedSession: UserSession?
    private let storedUserProfile: AppUser?

    init(session: UserSession?, userProfile: AppUser?) {
        self.storedSession = session
        self.storedUserProfile = userProfile
    }

    @MainActor var isAuthenticated: Bool { storedSession != nil }
    @MainActor var userProfile: AppUser? { storedUserProfile }
    @MainActor var session: UserSession? { storedSession }
    @MainActor var isLoading: Bool { false }
    @MainActor var error: String? { nil }
    @MainActor var lastDomainError: DomainError? { nil }
    @MainActor var isInitialized: Bool { true }

    func getCurrentSession() -> UserSession? {
        storedSession
    }
}

private final class MockFriendRepository: FriendRepositoryProtocol {
    let friends: [Friend]

    init(friends: [Friend]) {
        self.friends = friends
    }

    func fetchFriends(userId: UUID) async throws -> [Friend] { friends }
    func fetchPendingRequests(userId: UUID) async throws -> [Friend] { [] }
    func fetchFriendship(userId: UUID, otherUserId: UUID) async throws -> Friend? {
        friends.first { friend in
            (friend.requesterId == userId && friend.addresseeId == otherUserId)
            || (friend.requesterId == otherUserId && friend.addresseeId == userId)
        }
    }
    func createFriendship(from requesterId: UUID, to addresseeId: UUID, status: FriendStatus) async throws -> Friend {
        Friend(id: UUID(), requesterId: requesterId, addresseeId: addresseeId, status: status, createdAt: Date())
    }
    func sendFriendRequest(from requesterId: UUID, to addresseeId: UUID, referralCodeUsed: String?) async throws -> Friend {
        Friend(id: UUID(), requesterId: requesterId, addresseeId: addresseeId, status: .pending, createdAt: Date())
    }
    func acceptFriendRequest(friendId: UUID) async throws -> Friend { throw TestError.expectedFailure }
    func declineFriendRequest(friendId: UUID) async throws {}
    func removeFriend(friendId: UUID) async throws {}
    func blockUser(friendId: UUID) async throws {}
}

private final class MockProfileRepository: ProfileRepositoryProtocol {
    let usersById: [UUID: AppUser]

    init(usersById: [UUID: AppUser]) {
        self.usersById = usersById
    }

    func fetchProfile(id: UUID) async throws -> AppUser {
        guard let user = usersById[id] else { throw TestError.expectedFailure }
        return user
    }

    func fetchProfiles(ids: [UUID]) async throws -> [AppUser] {
        ids.compactMap { usersById[$0] }
    }

    func fetchProfiles(query: String, limit: Int) async throws -> [AppUser] { [] }
    func fetchCurrentProfile() async throws -> AppUser? { nil }
    func createProfile(_ user: AppUser) async throws -> AppUser { user }
    func updateProfile(_ user: AppUser) async throws -> AppUser { user }
    func updateProfileFields(
        id: UUID,
        username: String?,
        displayName: String?,
        profileImageUrl: String?,
        showHabitsOnPublicProfile: Bool?
    ) async throws -> AppUser {
        guard let existing = usersById[id] else { throw TestError.expectedFailure }
        return existing.updated(
            username: username,
            displayName: displayName,
            profileImageUrl: profileImageUrl,
            showHabitsOnPublicProfile: showHabitsOnPublicProfile
        )
    }
    func deleteProfile(id: UUID) async throws {}
    func createUserReport(_ report: UserReport) async throws -> UserReport { report }
    func fetchUsernameAvailability(username: String) async throws -> Bool { true }
    func createProfileImage(path: String, data: Data, contentType: String, cacheControl: String) async throws {}
    func fetchProfileImageURL(path: String) async throws -> URL {
        URL(string: "https://example.com/\(path)")!
    }
}

private final class MockHabitRepository: HabitRepositoryProtocol {
    let completionsByUser: [UUID: [HabitCompletion]]

    init(completionsByUser: [UUID: [HabitCompletion]]) {
        self.completionsByUser = completionsByUser
    }

    func fetchHabit(id: UUID) async throws -> Habit { fatalError("Unused in test") }
    func fetchHabit(id: UUID, forceRefresh: Bool) async throws -> Habit { fatalError("Unused in test") }
    func fetchHabits(ids: [UUID]) async throws -> [Habit] { [] }
    func fetchHabits(userId: UUID) async throws -> [Habit] { [] }
    func fetchHabits(userId: UUID, forceRefresh: Bool) async throws -> [Habit] { [] }
    func createHabit(_ item: Habit) async throws -> Habit { item }
    func deleteHabit(id: UUID) async throws {}
    func fetchHabitsWithBlocks(userId: UUID) async throws -> [(habit: Habit, blocks: [HabitBlock])] { [] }
    func fetchHabitOccurrence(id: UUID) async throws -> HabitOccurrence { fatalError("Unused in test") }
    func fetchHabitOccurrences(habitId: UUID, dayKey: String) async throws -> [HabitOccurrence] { [] }
    func fetchHabitOccurrences(habitId: UUID, fromDayKey: String, toDayKey: String) async throws -> [HabitOccurrence] { [] }
    func fetchHabitOccurrences(userId: UUID, fromDayKey: String, toDayKey: String) async throws -> [HabitOccurrence] { [] }
    func createHabitOccurrence(_ item: HabitOccurrence) async throws -> HabitOccurrence { item }
    func updateHabitOccurrence(_ item: HabitOccurrence) async throws -> HabitOccurrence { item }
    func deleteHabitOccurrence(id: UUID) async throws {}
    func fetchHabitProgress(id: UUID) async throws -> HabitOccurrence.ProgressData { fatalError("Unused in test") }
    func fetchHabitProgress(occurrenceId: UUID) async throws -> [HabitOccurrence.ProgressData] { [] }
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
    func fetchHabitCompletions(userId: UUID, upToDayKey: String?) async throws -> [HabitCompletion] {
        completionsByUser[userId] ?? []
    }
    func fetchHabitCompletions(habitId: UUID) async throws -> [HabitCompletion] { [] }
    func fetchHabitSkips(habitId: UUID) async throws -> [HabitSkip] { [] }
    func fetchHabitStats(userId: UUID) async throws -> HabitStats { HabitStats(habitsDoneToday: 0) }
    func fetchHabitCount(userId: UUID, visionGroupId: UUID) async throws -> Int { 0 }
    func fetchHabitBuddies(habitIds: [UUID]) async throws -> [UUID: HabitFriend] { [:] }
    func upsertHabitBuddy(habitId: UUID, buddyId: UUID) async throws -> HabitFriend { fatalError("Unused in test") }
    func deleteHabitBuddy(habitId: UUID) async throws {}
    func createHabitBuddyInvite(habitId: UUID, inviteeUserId: UUID) async throws {}
    func fetchIncomingHabitBuddyInvites(userId: UUID) async throws -> [HabitBuddyInvite] { [] }
    func acceptHabitBuddyInvite(inviteId: UUID) async throws {}
    func declineHabitBuddyInvite(inviteId: UUID) async throws {}
    func fetchHabitBuddyDayProgress(habitId: UUID, fromDayKey: String, toDayKey: String) async throws -> [HabitBuddyDayProgress] { [] }
    func createHabit(from draft: HabitDraft, userId: UUID, habitId: UUID) async throws -> UUID { habitId }
    func updateHabit(id: UUID, from draft: HabitDraft) async throws {}
    func updateHabits(userId: UUID, fromOldVisionId: UUID, toNewVisionId: UUID) async throws -> Int { 0 }
    func updateHabitProgress(habitId: UUID, dayKey: String, value: Double, unit: String, completed: Bool, isSkipped: Bool) async throws {}
    func createHabitProgress(occurrenceId: UUID, value: Double, unit: String, completed: Bool, completedAt: String?) async throws -> HabitOccurrence.ProgressData {
        HabitOccurrence.ProgressData(
            id: UUID(),
            value: value,
            unit: .reps,
            completed: completed,
            completedAt: nil,
            isSkipped: false,
            updatedAt: Date()
        )
    }
    func fetchHabitOccurrenceId(habitId: UUID, dayKey: String) async throws -> UUID? { nil }
    func getOrCreateOccurrence(habitId: UUID, dayKey: String) async throws -> HabitOccurrence { fatalError("Unused in test") }
    func createHabitOccurrence(habitId: UUID, dayKey: String) async throws -> HabitOccurrence { fatalError("Unused in test") }
    func createHabitOccurrence(habitId: UUID, dayKey: String, startAt: Date?) async throws -> HabitOccurrence { fatalError("Unused in test") }
    func updateHabitOccurrence(id: UUID, startAt: Date?, endAt: Date?) async throws -> HabitOccurrence { fatalError("Unused in test") }
    func fetchHabitBuddyProgress(habitId: UUID, fromDayKey: String, toDayKey: String) async throws -> [HabitBuddyProgress] { [] }
    func ensureOccurrences(startDate: Date, endDate: Date) async throws -> Int { 0 }
    func fetchWeeklyHabitProgress(userIds: [UUID], startKey: String, endKey: String) async throws -> [HabitWeeklyProgress] { [] }
}

@MainActor
private final class SequencedLeaderboardRemote: LeaderboardServiceProtocol {
    private(set) var callCount = 0
    private var results: [Result<[LeaderboardEntry], Error>]

    init(results: [Result<[LeaderboardEntry], Error>]) {
        self.results = results
    }

    func fetchLeaderboard(for userId: UUID, metric: LeaderboardMetric) async throws -> [LeaderboardEntry] {
        callCount += 1
        guard !results.isEmpty else {
            throw TestError.expectedFailure
        }
        let next = results.removeFirst()
        return try next.get()
    }
}

private func makeUser(id: UUID, username: String, dayStreak: Int? = nil, loginStreak: Int? = nil) -> AppUser {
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
        stats: UserStats(dayStreak: dayStreak, loginStreak: loginStreak)
    )
}

private func makeCompletionDays(count: Int, endingOn date: Date = Date()) -> [HabitCompletion] {
    guard count > 0 else { return [] }

    return (0..<count).compactMap { offset in
        guard let completionDate = DomainDateUtils.calendar.date(byAdding: .day, value: -offset, to: date) else {
            return nil
        }
        return HabitCompletion(dayKey: DomainDateUtils.dayKey(for: completionDate))
    }
}
