import XCTest
@testable import TunnelVision

@MainActor
final class LeaderboardServiceRegressionTests: XCTestCase {
    func testLeaderboardUsesProfileDayStreakInsteadOfRecomputingFromHabitProgress() async throws {
        let currentUserId = UUID()
        let friendUserId = UUID()
        let today = Date()

        let friendRepository = MockFriendRepository(
            friends: [
                Friend(
                    id: UUID(),
                    requesterId: currentUserId,
                    addresseeId: friendUserId,
                    status: .accepted,
                    createdAt: today
                )
            ]
        )
        let profileRepository = MockProfileRepository(
            profiles: [
                makeUser(id: currentUserId, username: "me", dayStreak: 99, loginStreak: 9),
                makeUser(id: friendUserId, username: "friend", dayStreak: 2, loginStreak: 1)
            ]
        )
        let habitRepository = MockHabitRepository(
            completionsByUser: [
                currentUserId: [HabitCompletion(dayKey: dayKey(daysAgo: 0, relativeTo: today))]
            ],
            weeklyProgressRows: [
                HabitWeeklyProgress(userId: friendUserId, habitId: UUID(), dayKey: dayKey(daysAgo: 0, relativeTo: today)),
                HabitWeeklyProgress(userId: friendUserId, habitId: UUID(), dayKey: dayKey(daysAgo: 1, relativeTo: today)),
                HabitWeeklyProgress(userId: friendUserId, habitId: UUID(), dayKey: dayKey(daysAgo: 2, relativeTo: today)),
                HabitWeeklyProgress(userId: friendUserId, habitId: UUID(), dayKey: dayKey(daysAgo: 3, relativeTo: today)),
                HabitWeeklyProgress(userId: friendUserId, habitId: UUID(), dayKey: dayKey(daysAgo: 4, relativeTo: today)),
                HabitWeeklyProgress(
                    userId: friendUserId,
                    habitId: UUID(),
                    dayKey: dayKey(daysAgo: 4, relativeTo: today)
                )
            ]
        )

        let service = LeaderboardService(
            friendRepository: friendRepository,
            profileRepository: profileRepository,
            habitRepository: habitRepository,
            nowProvider: { today }
        )

        let entries = try await service.fetchLeaderboard(for: currentUserId, metric: .streaks)

        XCTAssertEqual(entries.first?.id, currentUserId)
        XCTAssertEqual(entries.first?.streaks, 99)
        XCTAssertEqual(entries.last?.id, friendUserId)
        XCTAssertEqual(entries.last?.streaks, 2)
    }

    func testLeaderboardFallsBackToLoginStreakWhenDayStreakMissing() async throws {
        let currentUserId = UUID()
        let friendUserId = UUID()
        let today = Date()

        let friendRepository = MockFriendRepository(
            friends: [
                Friend(
                    id: UUID(),
                    requesterId: currentUserId,
                    addresseeId: friendUserId,
                    status: .accepted,
                    createdAt: today
                )
            ]
        )
        let profileRepository = MockProfileRepository(
            profiles: [
                makeUser(id: currentUserId, username: "me", loginStreak: 8),
                makeUser(id: friendUserId, username: "marco", loginStreak: 5)
            ]
        )
        let habitRepository = MockHabitRepository(
            completionsByUser: [
                currentUserId: [HabitCompletion(dayKey: dayKey(daysAgo: 0, relativeTo: today))]
            ],
            weeklyProgressRows: [
                HabitWeeklyProgress(userId: friendUserId, habitId: UUID(), dayKey: dayKey(daysAgo: 0, relativeTo: today)),
                HabitWeeklyProgress(userId: friendUserId, habitId: UUID(), dayKey: dayKey(daysAgo: 1, relativeTo: today)),
                HabitWeeklyProgress(userId: friendUserId, habitId: UUID(), dayKey: dayKey(daysAgo: 2, relativeTo: today)),
                HabitWeeklyProgress(userId: friendUserId, habitId: UUID(), dayKey: dayKey(daysAgo: 3, relativeTo: today)),
                HabitWeeklyProgress(userId: friendUserId, habitId: UUID(), dayKey: dayKey(daysAgo: 4, relativeTo: today))
            ]
        )

        let service = LeaderboardService(
            friendRepository: friendRepository,
            profileRepository: profileRepository,
            habitRepository: habitRepository,
            nowProvider: { today }
        )

        let entries = try await service.fetchLeaderboard(for: currentUserId, metric: .streaks)

        let me = try XCTUnwrap(entries.first(where: { $0.id == currentUserId }))
        XCTAssertEqual(me.streaks, 8)

        let marco = try XCTUnwrap(entries.first(where: { $0.id == friendUserId }))
        XCTAssertEqual(marco.streaks, 5)
    }

    func testLeaderboardStreakRankingIgnoresHabitCompletionRowsWhenProfileStatsExist() async throws {
        let currentUserId = UUID()
        let friendUserId = UUID()
        let today = Date()

        let friendRepository = MockFriendRepository(
            friends: [
                Friend(
                    id: UUID(),
                    requesterId: currentUserId,
                    addresseeId: friendUserId,
                    status: .accepted,
                    createdAt: today
                )
            ]
        )
        let profileRepository = MockProfileRepository(
            profiles: [
                makeUser(id: currentUserId, username: "me", dayStreak: 4, loginStreak: 4),
                makeUser(id: friendUserId, username: "marco", dayStreak: 1, loginStreak: 1)
            ]
        )
        let habitRepository = MockHabitRepository(
            completionsByUser: [currentUserId: []],
            weeklyProgressRows: [
                HabitWeeklyProgress(userId: friendUserId, habitId: UUID(), dayKey: dayKey(daysAgo: 0, relativeTo: today)),
                HabitWeeklyProgress(userId: friendUserId, habitId: UUID(), dayKey: dayKey(daysAgo: 1, relativeTo: today)),
                HabitWeeklyProgress(userId: friendUserId, habitId: UUID(), dayKey: dayKey(daysAgo: 2, relativeTo: today)),
                HabitWeeklyProgress(userId: friendUserId, habitId: UUID(), dayKey: dayKey(daysAgo: 3, relativeTo: today)),
                HabitWeeklyProgress(userId: friendUserId, habitId: UUID(), dayKey: dayKey(daysAgo: 4, relativeTo: today))
            ]
        )

        let service = LeaderboardService(
            friendRepository: friendRepository,
            profileRepository: profileRepository,
            habitRepository: habitRepository,
            nowProvider: { today }
        )

        let entries = try await service.fetchLeaderboard(for: currentUserId, metric: .streaks)

        let me = try XCTUnwrap(entries.first(where: { $0.id == currentUserId }))
        let friend = try XCTUnwrap(entries.first(where: { $0.id == friendUserId }))

        XCTAssertEqual(me.streaks, 4)
        XCTAssertEqual(friend.streaks, 1)
        XCTAssertEqual(entries.first?.id, currentUserId)
    }

    func testSyncingLeaderboardRepositoryPrefersFreshRemoteEvenWithWarmCache() async throws {
        let userId = UUID()
        let oldEntry = LeaderboardEntry(id: userId, username: "me", avatarURL: nil, streaks: 3, habitsDone: 4)
        let newEntry = LeaderboardEntry(id: userId, username: "me", avatarURL: nil, streaks: 9, habitsDone: 10)
        let remote = QueueLeaderboardService(results: [.success([oldEntry]), .success([newEntry])])
        let repository = SyncingLeaderboardRepository(
            remote: remote,
            cacheRegistry: CacheRegistry(),
            cacheNamespace: "leaderboard-cache-\(UUID().uuidString.lowercased())"
        )

        let first = try await repository.fetchLeaderboard(for: userId, metric: .streaks)
        let second = try await repository.fetchLeaderboard(for: userId, metric: .streaks)

        XCTAssertEqual(first.first?.streaks, 3)
        XCTAssertEqual(second.first?.streaks, 9)
        XCTAssertEqual(remote.callCount, 2)
    }

    func testSyncingLeaderboardRepositoryDoesNotLeakAnotherUsersCachedEntries() async {
        let userA = UUID()
        let userB = UUID()
        let cachedEntry = LeaderboardEntry(id: userA, username: "userA", avatarURL: nil, streaks: 7, habitsDone: 11)
        let remote = QueueLeaderboardService(results: [.success([cachedEntry]), .failure(DummyError.network)])
        let repository = SyncingLeaderboardRepository(
            remote: remote,
            cacheRegistry: CacheRegistry(),
            cacheNamespace: "leaderboard-cache-\(UUID().uuidString.lowercased())"
        )

        _ = try? await repository.fetchLeaderboard(for: userA, metric: .streaks)

        do {
            _ = try await repository.fetchLeaderboard(for: userB, metric: .streaks)
            XCTFail("Expected user-specific cache miss to rethrow the remote error")
        } catch {
            XCTAssertTrue(error is DummyError)
        }
    }
    private func makeUser(id: UUID, username: String, dayStreak: Int? = nil, loginStreak: Int) -> AppUser {
        AppUser(
            id: id,
            username: username,
            displayName: username,
            email: "\(username)@example.com",
            phoneNumber: nil,
            profileImageUrl: nil,
            createdAt: .distantPast,
            updatedAt: .distantPast,
            isPremium: false,
            showHabitsOnPublicProfile: true,
            stats: UserStats(dayStreak: dayStreak, loginStreak: loginStreak)
        )
    }

    private func dayKey(daysAgo: Int, relativeTo date: Date) -> String {
        let calendar = DomainDateUtils.calendar
        let target = calendar.date(byAdding: .day, value: -daysAgo, to: date) ?? date
        return DomainDateUtils.dayKey(for: target)
    }
}

private enum DummyError: Error {
    case network
}

@MainActor
private final class QueueLeaderboardService: LeaderboardServiceProtocol {
    private var results: [Result<[LeaderboardEntry], Error>]
    private(set) var callCount = 0

    init(results: [Result<[LeaderboardEntry], Error>]) {
        self.results = results
    }

    func fetchLeaderboard(for userId: UUID, metric: LeaderboardMetric) async throws -> [LeaderboardEntry] {
        callCount += 1
        guard !results.isEmpty else {
            throw DummyError.network
        }

        let result = results.removeFirst()
        return try result.get()
    }
}

private struct MockFriendRepository: FriendRepositoryProtocol {
    let friends: [Friend]

    func fetchFriends(userId: UUID) async throws -> [Friend] { friends }
    func fetchPendingRequests(userId: UUID) async throws -> [Friend] { [] }
    func fetchFriendship(userId: UUID, otherUserId: UUID) async throws -> Friend? { nil }
    func createFriendship(from requesterId: UUID, to addresseeId: UUID, status: FriendStatus) async throws -> Friend { throw DummyError.network }
    func sendFriendRequest(from requesterId: UUID, to addresseeId: UUID, referralCodeUsed: String?) async throws -> Friend { throw DummyError.network }
    func acceptFriendRequest(friendId: UUID) async throws -> Friend { throw DummyError.network }
    func declineFriendRequest(friendId: UUID) async throws {}
    func removeFriend(friendId: UUID) async throws {}
    func blockUser(friendId: UUID) async throws {}
}

private struct MockProfileRepository: ProfileRepositoryProtocol {
    let profiles: [AppUser]

    func fetchProfile(id: UUID) async throws -> AppUser {
        guard let profile = profiles.first(where: { $0.id == id }) else {
            throw DummyError.network
        }
        return profile
    }

    func fetchProfiles(ids: [UUID]) async throws -> [AppUser] {
        profiles.filter { ids.contains($0.id) }
    }

    func fetchProfiles(query: String, limit: Int) async throws -> [AppUser] { [] }
    func fetchCurrentProfile() async throws -> AppUser? { nil }
    func createProfile(_ user: AppUser) async throws -> AppUser { user }
    func updateProfile(_ user: AppUser) async throws -> AppUser { user }
    func updateProfileFields(id: UUID, username: String?, displayName: String?, profileImageUrl: String?, showHabitsOnPublicProfile: Bool?) async throws -> AppUser {
        try await fetchProfile(id: id)
    }
    func deleteProfile(id: UUID) async throws {}
    func createUserReport(_ report: UserReport) async throws -> UserReport { report }
    func fetchUsernameAvailability(username: String) async throws -> Bool { true }
    func createProfileImage(path: String, data: Data, contentType: String, cacheControl: String) async throws {}
    func fetchProfileImageURL(path: String) async throws -> URL { URL(string: "https://example.com/avatar.jpg")! }
}

private final class MockHabitRepository: HabitRepositoryProtocol {
    let completionsByUser: [UUID: [HabitCompletion]]
    let weeklyProgressRows: [HabitWeeklyProgress]

    init(
        completionsByUser: [UUID: [HabitCompletion]],
        weeklyProgressRows: [HabitWeeklyProgress] = []
    ) {
        self.completionsByUser = completionsByUser
        self.weeklyProgressRows = weeklyProgressRows
    }

    func fetchHabit(id: UUID) async throws -> Habit { unimplemented() }
    func fetchHabit(id: UUID, forceRefresh: Bool) async throws -> Habit { unimplemented() }
    func fetchHabits(ids: [UUID]) async throws -> [Habit] { [] }
    func fetchHabits(userId: UUID) async throws -> [Habit] { [] }
    func fetchHabits(userId: UUID, forceRefresh: Bool) async throws -> [Habit] { [] }
    func createHabit(_ item: Habit) async throws -> Habit { item }
    func deleteHabit(id: UUID) async throws {}
    func fetchHabitsWithBlocks(userId: UUID) async throws -> [(habit: Habit, blocks: [HabitBlock])] { [] }
    func fetchHabitOccurrence(id: UUID) async throws -> HabitOccurrence { unimplemented() }
    func fetchHabitOccurrences(habitId: UUID, dayKey: String) async throws -> [HabitOccurrence] { [] }
    func fetchHabitOccurrences(habitId: UUID, fromDayKey: String, toDayKey: String) async throws -> [HabitOccurrence] { [] }
    func fetchHabitOccurrences(userId: UUID, fromDayKey: String, toDayKey: String) async throws -> [HabitOccurrence] { [] }
    func createHabitOccurrence(_ item: HabitOccurrence) async throws -> HabitOccurrence { item }
    func updateHabitOccurrence(_ item: HabitOccurrence) async throws -> HabitOccurrence { item }
    func deleteHabitOccurrence(id: UUID) async throws {}
    func fetchHabitProgress(id: UUID) async throws -> HabitOccurrence.ProgressData { unimplemented() }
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
    func fetchHabitCompletions(userId: UUID, upToDayKey: String?) async throws -> [HabitCompletion] { completionsByUser[userId] ?? [] }
    func fetchHabitCompletions(habitId: UUID) async throws -> [HabitCompletion] { [] }
    func fetchHabitSkips(habitId: UUID) async throws -> [HabitSkip] { [] }
    func fetchHabitStats(userId: UUID) async throws -> HabitStats { HabitStats(habitsDoneToday: 0) }
    func fetchHabitCount(userId: UUID, visionGroupId: UUID) async throws -> Int { 0 }
    func fetchHabitBuddies(habitIds: [UUID]) async throws -> [UUID: HabitFriend] { [:] }
    func upsertHabitBuddy(habitId: UUID, buddyId: UUID) async throws -> HabitFriend { unimplemented() }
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
    func createHabitProgress(occurrenceId: UUID, value: Double, unit: String, completed: Bool, completedAt: String?) async throws -> HabitOccurrence.ProgressData { unimplemented() }
    func fetchHabitOccurrenceId(habitId: UUID, dayKey: String) async throws -> UUID? { nil }
    func getOrCreateOccurrence(habitId: UUID, dayKey: String) async throws -> HabitOccurrence { unimplemented() }
    func createHabitOccurrence(habitId: UUID, dayKey: String) async throws -> HabitOccurrence { unimplemented() }
    func createHabitOccurrence(habitId: UUID, dayKey: String, startAt: Date?) async throws -> HabitOccurrence { unimplemented() }
    func updateHabitOccurrence(id: UUID, startAt: Date?, endAt: Date?) async throws -> HabitOccurrence { unimplemented() }
    func fetchHabitBuddyProgress(habitId: UUID, fromDayKey: String, toDayKey: String) async throws -> [HabitBuddyProgress] { [] }
    func ensureOccurrences(startDate: Date, endDate: Date) async throws -> Int { 0 }
    func fetchWeeklyHabitProgress(userIds: [UUID], startKey: String, endKey: String) async throws -> [HabitWeeklyProgress] {
        weeklyProgressRows.filter {
            userIds.contains($0.userId) &&
            $0.dayKey >= startKey &&
            $0.dayKey <= endKey
        }
    }

    private func unimplemented<T>() -> T {
        fatalError("Not implemented in leaderboard regression tests")
    }
}
