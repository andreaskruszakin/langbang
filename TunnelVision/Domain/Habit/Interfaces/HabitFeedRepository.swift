import Foundation

// MARK: - Repository Protocol

@MainActor
public protocol HabitFeedRepository: Sendable {
    func loadDay(date: Date) async throws -> HabitDayBundle
    func loadDayWithProgress(date: Date) async throws -> (HabitDayBundle, [DayProgress])
    func start(habitId: UUID, date: Date, ifUnchangedSince: Date?) async throws
    func complete(habitId: UUID, date: Date, ifUnchangedSince: Date?) async throws -> HabitCompletionRecord
    func uncomplete(habitId: UUID, date: Date, ifUnchangedSince: Date?) async throws
    func skip(habitId: UUID, on date: Date) async throws
    func setTrackProgress(habitId: UUID, date: Date, ratio: Double, ifUnchangedSince: Date?) async throws
    func clearCaches() async
}

public extension HabitFeedRepository {
    func loadDayWithProgress(date: Date) async throws -> (HabitDayBundle, [DayProgress]) {
        let bundle = try await loadDay(date: date)
        return (bundle, [])
    }
    
    // Backwards-compatible helpers without etag
    func start(habitId: UUID, date: Date) async throws {
        try await start(habitId: habitId, date: date, ifUnchangedSince: nil)
    }
    
    func complete(habitId: UUID, date: Date) async throws -> HabitCompletionRecord {
        try await complete(habitId: habitId, date: date, ifUnchangedSince: nil)
    }
    
    func uncomplete(habitId: UUID, date: Date) async throws {
        try await uncomplete(habitId: habitId, date: date, ifUnchangedSince: nil)
    }

    func setTrackProgress(habitId: UUID, date: Date, ratio: Double) async throws {
        try await setTrackProgress(habitId: habitId, date: date, ratio: ratio, ifUnchangedSince: nil)
    }
    
    // Default implementation for skip - repositories can override
    func skip(habitId: UUID, on date: Date) async throws {
        // Default: do nothing, override in implementations
    }
}

// Lightweight completion record for local/mock use
public struct HabitCompletionRecord: Codable, Sendable { public let id: UUID; public let habitId: UUID; public let dateKey: String; public let completedAt: Date }


