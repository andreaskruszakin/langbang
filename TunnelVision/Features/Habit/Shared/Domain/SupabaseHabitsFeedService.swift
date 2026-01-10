import Foundation
import Supabase

// MARK: - Thin Façade

/// Unified entry point that conforms to `HabitsFeedService`.
/// Delegates to focused services: query, mutation, recurrence, auto-start, etag.
final class SupabaseHabitsFeedService: HabitsFeedService {
    static let shared = SupabaseHabitsFeedService()

    private let queryService: HabitFeedQueryServiceType
    private let mutationService: HabitOccurrenceMutationServiceType
    
    

    init(
        queryService: HabitFeedQueryServiceType = HabitFeedQueryService(
            habitRepository: SupabaseManager.shared.repositoryRegistry.habitRepository,
            getCurrentUserId: { SupabaseManager.shared.currentUser?.id }
        ),
        mutationService: HabitOccurrenceMutationServiceType = HabitOccurrenceMutationService(
            habitRepository: SupabaseManager.shared.repositoryRegistry.habitRepository,
            edgeRepository: SupabaseManager.shared.repositoryRegistry.edgeRepository
        )
    ) {
        self.queryService = queryService
        self.mutationService = mutationService
    }

    // MARK: - Query

    func loadDay(date: Date) async throws -> HabitDayBundle {
        let (bundle, _) = try await loadDayWithProgress(date: date)
        return bundle
    }

    func loadDayWithProgress(date: Date) async throws -> (HabitDayBundle, [DayProgress]) {
        try await queryService.loadDayWithProgress(date: date)
        }

    func clearCaches() async {
        await queryService.clearCaches()
        }

    // MARK: - Mutations

    func start(habitId: UUID, date: Date, ifUnchangedSince: Date? = nil) async throws {
        try await mutationService.start(habitId: habitId, date: date, ifUnchangedSince: ifUnchangedSince)
    }

    func complete(habitId: UUID, date: Date, ifUnchangedSince: Date? = nil) async throws -> HabitCompletion {
        try await mutationService.complete(habitId: habitId, date: date, ifUnchangedSince: ifUnchangedSince)
        }

    func uncomplete(habitId: UUID, date: Date, ifUnchangedSince: Date? = nil) async throws {
        try await mutationService.uncomplete(habitId: habitId, date: date, ifUnchangedSince: ifUnchangedSince)
    }

    func skip(habitId: UUID, on date: Date) async throws {
        try await mutationService.skip(habitId: habitId, date: date)
    }

    func setTrackProgress(habitId: UUID, date: Date, ratio: Double, ifUnchangedSince: Date? = nil) async throws {
        try await mutationService.setTrackProgress(habitId: habitId, date: date, ratio: ratio, ifUnchangedSince: ifUnchangedSince)
    }
}
