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
@MainActor
final class SupabaseHabitCommandService: HabitCommandServiceType {
    static let shared = SupabaseHabitCommandService()
    
    private let habitService: HabitService

    init(
        habitRepository: HabitRepositoryProtocol? = nil,
        visionRepository: VisionRepositoryProtocol? = nil,
        sessionProvider: AuthSessionProviding? = nil,
        visionGroupsService: VisionGroupsService? = nil
    ) {
        let supabase = SupabaseManager.shared
        self.habitService = HabitService(
            habitRepository: habitRepository ?? supabase.repositoryRegistry.habitRepository,
            visionRepository: visionRepository ?? supabase.repositoryRegistry.visionRepository,
            sessionProvider: sessionProvider ?? supabase.authStore,
            visionGroupsService: visionGroupsService ?? supabase.visionGroupsService
        )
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
@MainActor
final class SupabaseHabitQueryService: HabitQueryServiceType {
    static let shared = SupabaseHabitQueryService()
    
    private let feed: SupabaseHabitsFeedService
    private let habitRepository: HabitRepositoryProtocol
    private let sessionProvider: AuthSessionProviding
    private let analytics: AnalyticsServiceProtocol

    init(
        feed: SupabaseHabitsFeedService? = nil,
        habitRepository: HabitRepositoryProtocol? = nil,
        sessionProvider: AuthSessionProviding? = nil,
        analytics: AnalyticsServiceProtocol? = nil
    ) {
        let supabase = SupabaseManager.shared
        self.feed = feed ?? .shared
        self.habitRepository = habitRepository ?? supabase.repositoryRegistry.habitRepository
        self.sessionProvider = sessionProvider ?? supabase.authStore
        
        if let analytics {
            self.analytics = analytics
        } else {
            self.analytics = AnalyticsService.shared
        }
    }

    func loadDayWithProgress(date: Date) async throws -> (HabitDayBundle, [DayProgress]) {
        try await feed.loadDayWithProgress(date: date)
    }

    func refreshDayStreak(asOf date: Date) async throws -> Int {
        guard let userId = sessionProvider.getCurrentSession()?.userId else { return 0 }
        return max(0, try await analytics.dayStreak(for: userId, asOf: date))
    }

    func refreshTotalCompletedDays() async throws -> Int {
        guard let userId = sessionProvider.getCurrentSession()?.userId else { return 0 }
        let rows = try await habitRepository.fetchAllCompletedHabits(userId: userId)
        return Set(rows.map { $0.day_key }).count
    }

    func clearCaches() async {
        await feed.clearCaches()
    }
}

/// Adapter around SupabaseHabitsFeedService for occurrence mutations.
@MainActor
final class SupabaseOccurrenceService: OccurrenceServiceType {
    static let shared = SupabaseOccurrenceService()
    
    private let feed: SupabaseHabitsFeedService

    init(feed: SupabaseHabitsFeedService? = nil) {
        self.feed = feed ?? .shared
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
