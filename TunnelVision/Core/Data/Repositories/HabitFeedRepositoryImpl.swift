import Foundation

// MARK: - Thin Façade

/// Unified entry point that conforms to `HabitFeedRepository`.
/// Delegates to focused services: query, mutation, recurrence, auto-start, etag.
@MainActor
public final class HabitFeedRepositoryImpl: HabitFeedRepository {

    private let queryService: HabitFeedQueryServiceType
    private let mutationService: HabitOccurrenceMutationServiceType

    public init(
        queryService: HabitFeedQueryServiceType,
        mutationService: HabitOccurrenceMutationServiceType
    ) {
        self.queryService = queryService
        self.mutationService = mutationService
    }

    // MARK: - Query

    public func loadDay(date: Date) async throws -> HabitDayBundle {
        let (bundle, _) = try await loadDayWithProgress(date: date)
        return bundle
    }

    public func loadDayWithProgress(date: Date) async throws -> (HabitDayBundle, [DayProgress]) {
        try await queryService.loadDayWithProgress(date: date)
        }

    public func clearCaches() async {
        await queryService.clearCaches()
        }

    // MARK: - Mutations

    public func start(habitId: UUID, date: Date, ifUnchangedSince: Date? = nil) async throws {
        try await mutationService.start(habitId: habitId, date: date, ifUnchangedSince: ifUnchangedSince)
    }

    public func complete(habitId: UUID, date: Date, ifUnchangedSince: Date? = nil) async throws -> HabitCompletionRecord {
        let completion = try await mutationService.complete(habitId: habitId, date: date, ifUnchangedSince: ifUnchangedSince)
        return HabitCompletionRecord(id: UUID(), habitId: habitId, dateKey: completion.dayKey, completedAt: Date())
    }

    public func uncomplete(habitId: UUID, date: Date, ifUnchangedSince: Date? = nil) async throws {
        try await mutationService.uncomplete(habitId: habitId, date: date, ifUnchangedSince: ifUnchangedSince)
    }

    public func skip(habitId: UUID, on date: Date) async throws {
        try await mutationService.skip(habitId: habitId, date: date)
    }

    public func setTrackProgress(habitId: UUID, date: Date, ratio: Double, ifUnchangedSince: Date? = nil) async throws {
        try await mutationService.setTrackProgress(habitId: habitId, date: date, ratio: ratio, ifUnchangedSince: ifUnchangedSince)
    }
}
