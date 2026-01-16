import Foundation
import Supabase

// MARK: - Thin Façade

/// Unified entry point that conforms to `HabitsFeedService`.
/// Delegates to focused services: query, mutation, recurrence, auto-start, etag.
@MainActor
final class SupabaseHabitsFeedService: HabitsFeedService {
    private static var _shared: SupabaseHabitsFeedService?
    public static var shared: SupabaseHabitsFeedService {
        if let existing = _shared { return existing }
        let supabase = SupabaseManager.shared
        let new = SupabaseHabitsFeedService(
            queryService: HabitFeedQueryService(
                habitRepository: supabase.repositoryRegistry.habitRepository,
                habitSummaryRepository: supabase.repositoryRegistry.habitSummaryRepository,
                sessionProvider: supabase.authStore,
                autoStartService: HabitScheduleAutoStartService(habitRepository: supabase.repositoryRegistry.habitRepository),
                mappingService: HabitFeedMappingService(habitRepository: supabase.repositoryRegistry.habitRepository)
            ),
            mutationService: HabitOccurrenceMutationService(
                habitRepository: supabase.repositoryRegistry.habitRepository,
                edgeRepository: supabase.repositoryRegistry.edgeRepository,
                habitSummaryRepository: supabase.repositoryRegistry.habitSummaryRepository
            )
        )
        _shared = new
        return new
    }

    private let queryService: HabitFeedQueryServiceType
    private let mutationService: HabitOccurrenceMutationServiceType

    init(
        queryService: HabitFeedQueryServiceType? = nil,
        mutationService: HabitOccurrenceMutationServiceType? = nil
    ) {
        let supabase = SupabaseManager.shared
        self.queryService = queryService ?? HabitFeedQueryService(
            habitRepository: supabase.repositoryRegistry.habitRepository,
            habitSummaryRepository: supabase.repositoryRegistry.habitSummaryRepository,
            sessionProvider: supabase.authStore,
            autoStartService: HabitScheduleAutoStartService.shared,
            mappingService: HabitFeedMappingService(habitRepository: supabase.repositoryRegistry.habitRepository)
        )
        self.mutationService = mutationService ?? HabitOccurrenceMutationService(
            habitRepository: supabase.repositoryRegistry.habitRepository,
            edgeRepository: supabase.repositoryRegistry.edgeRepository,
            habitSummaryRepository: supabase.repositoryRegistry.habitSummaryRepository
        )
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

    func complete(habitId: UUID, date: Date, ifUnchangedSince: Date? = nil) async throws -> HabitCompletionRecord {
        let completion = try await mutationService.complete(habitId: habitId, date: date, ifUnchangedSince: ifUnchangedSince)
        return HabitCompletionRecord(id: UUID(), habitId: habitId, dateKey: completion.dayKey, completedAt: Date())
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
