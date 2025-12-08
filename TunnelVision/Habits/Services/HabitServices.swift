import Foundation
import Supabase

// MARK: - Protocols

/// Commands for creating, updating, deleting habits and loading drafts for edit.
protocol HabitCommandServiceType {
    func createHabit(from draft: HabitDraft) async throws -> DBHabit
    func updateHabit(id: UUID, from draft: HabitDraft) async throws -> DBHabit
    func deleteHabit(id: UUID) async throws
    func loadHabitForEdit(id: UUID) async throws -> HabitDraft
}

/// Queries for day/week data and stats.
protocol HabitQueryServiceType {
    func loadDayWithProgress(date: Date) async throws -> (HabitDayBundle, [DayProgress])
    func refreshDayStreak(asOf date: Date) async throws -> Int
    func refreshTotalCompletedDays() async throws -> Int
    func clearCaches() async
}

/// Occurrence lifecycle operations.
protocol OccurrenceServiceType {
    func start(habitId: UUID, date: Date, ifUnchangedSince: Date?) async throws
    func complete(habitId: UUID, date: Date, ifUnchangedSince: Date?) async throws
    func uncomplete(habitId: UUID, date: Date, ifUnchangedSince: Date?) async throws
    func setTrackProgress(habitId: UUID, date: Date, ratio: Double, ifUnchangedSince: Date?) async throws
}

extension OccurrenceServiceType {
    func start(habitId: UUID, date: Date) async throws {
        try await start(habitId: habitId, date: date, ifUnchangedSince: nil)
    }
    func complete(habitId: UUID, date: Date) async throws {
        try await complete(habitId: habitId, date: date, ifUnchangedSince: nil)
    }
    func uncomplete(habitId: UUID, date: Date) async throws {
        try await uncomplete(habitId: habitId, date: date, ifUnchangedSince: nil)
    }
    func setTrackProgress(habitId: UUID, date: Date, ratio: Double) async throws {
        try await setTrackProgress(habitId: habitId, date: date, ratio: ratio, ifUnchangedSince: nil)
    }
}

// MARK: - Supabase-backed implementations

/// Thin adapter around HabitService for commands and draft loading.
final class SupabaseHabitCommandService: HabitCommandServiceType {
    private let habitService: HabitService

    init(
        client: SupabaseClient = SupabaseManager.shared.client,
        getCurrentUserId: @escaping () -> UUID? = { SupabaseManager.shared.currentUser?.id }
    ) {
        self.habitService = HabitService(client: client, getCurrentUserId: getCurrentUserId)
    }

    func createHabit(from draft: HabitDraft) async throws -> DBHabit {
        try await habitService.createHabit(from: draft)
    }

    func updateHabit(id: UUID, from draft: HabitDraft) async throws -> DBHabit {
        try await habitService.updateHabit(id: id, from: draft)
    }

    func deleteHabit(id: UUID) async throws {
        try await habitService.deleteHabit(id: id)
    }

    func loadHabitForEdit(id: UUID) async throws -> HabitDraft {
        try await habitService.loadHabitForEdit(id: id)
    }
}

/// Adapter around SupabaseHabitsFeedService and Analytics for reads.
final class SupabaseHabitQueryService: HabitQueryServiceType {
    private let feed: SupabaseHabitsFeedService

    init(feed: SupabaseHabitsFeedService = .shared) {
        self.feed = feed
    }

    func loadDayWithProgress(date: Date) async throws -> (HabitDayBundle, [DayProgress]) {
        try await feed.loadDayWithProgress(date: date)
    }

    func refreshDayStreak(asOf date: Date) async throws -> Int {
        guard let userId = SupabaseManager.shared.currentUser?.id else { return 0 }
        return max(0, try await AnalyticsService.shared.dayStreak(for: userId, asOf: date))
    }

    func refreshTotalCompletedDays() async throws -> Int {
        guard let userId = SupabaseManager.shared.currentUser?.id else { return 0 }
        let response = try await SupabaseManager.shared.client
            .from("v_habits_in_progress")
            .select("day_key")
            .eq("user_id", value: userId.uuidString.lowercased())
            .eq("completed", value: true)
            .execute()
        struct CompletionRow: Decodable { let day_key: String }
        let rows = try JSONDecoder.tv().decode([CompletionRow].self, from: response.data)
        return Set(rows.map { $0.day_key }).count
    }

    func clearCaches() async {
        await feed.clearCaches()
    }
}

/// Adapter around SupabaseHabitsFeedService for occurrence mutations.
final class SupabaseOccurrenceService: OccurrenceServiceType {
    private let feed: SupabaseHabitsFeedService

    init(feed: SupabaseHabitsFeedService = .shared) {
        self.feed = feed
    }

    func start(habitId: UUID, date: Date, ifUnchangedSince: Date? = nil) async throws {
        try await feed.start(habitId: habitId, date: date, ifUnchangedSince: ifUnchangedSince)
    }

    func complete(habitId: UUID, date: Date, ifUnchangedSince: Date? = nil) async throws {
        _ = try await feed.complete(habitId: habitId, date: date, ifUnchangedSince: ifUnchangedSince)
    }

    func uncomplete(habitId: UUID, date: Date, ifUnchangedSince: Date? = nil) async throws {
        try await feed.uncomplete(habitId: habitId, date: date, ifUnchangedSince: ifUnchangedSince)
    }

    func setTrackProgress(habitId: UUID, date: Date, ratio: Double, ifUnchangedSince: Date? = nil) async throws {
        try await feed.setTrackProgress(habitId: habitId, date: date, ratio: ratio, ifUnchangedSince: ifUnchangedSince)
    }
}
