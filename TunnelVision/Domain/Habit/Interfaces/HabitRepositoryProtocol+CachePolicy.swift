import Foundation

public extension HabitRepositoryProtocol {
    func fetchHabit(id: UUID, forceRefresh: Bool) async throws -> Habit {
        try await fetchHabit(id: id)
    }

    func fetchHabits(userId: UUID, forceRefresh: Bool) async throws -> [Habit] {
        try await fetchHabits(userId: userId)
    }

    func fetchCachedHabitCount(userId: UUID) async -> Int? {
        _ = userId
        return nil
    }

    func fetchHabitBuddies(habitIds: [UUID]) async throws -> [UUID: HabitFriend] {
        _ = habitIds
        return [:]
    }

    func upsertHabitBuddy(habitId: UUID, buddyId: UUID) async throws -> HabitFriend {
        _ = habitId
        return HabitFriend(id: buddyId, name: "Buddy", avatarURL: nil)
    }

    func deleteHabitBuddy(habitId: UUID) async throws {
        _ = habitId
    }

    func createHabitBuddyInvite(habitId: UUID, inviteeUserId: UUID) async throws {
        _ = habitId
        _ = inviteeUserId
    }

    func fetchIncomingHabitBuddyInvites(userId: UUID) async throws -> [HabitBuddyInvite] {
        _ = userId
        return []
    }

    func acceptHabitBuddyInvite(inviteId: UUID) async throws {
        _ = inviteId
    }

    func declineHabitBuddyInvite(inviteId: UUID) async throws {
        _ = inviteId
    }

    func fetchHabitBuddyDayProgress(habitId: UUID, fromDayKey: String, toDayKey: String) async throws -> [HabitBuddyDayProgress] {
        _ = habitId
        _ = fromDayKey
        _ = toDayKey
        return []
    }

    func fetchHabitBuddyProgress(habitId: UUID, fromDayKey: String, toDayKey: String) async throws -> [HabitBuddyProgress] {
        _ = habitId
        _ = fromDayKey
        _ = toDayKey
        return []
    }
}
