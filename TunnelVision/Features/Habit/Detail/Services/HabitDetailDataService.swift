import Foundation
import Supabase

// MARK: - Data Contracts

/// Habit metadata (title and emoji)
struct HabitDetailMeta {
    let title: String
    let emoji: String
}

/// Schedule time window
struct HabitScheduleWindow {
    let from: String
    let to: String
}

/// Track habit goal
struct HabitTrackGoal {
    let value: Int
    let unit: String
}

// MARK: - Protocols

/// Protocol for loading habit detail data
protocol HabitDetailDataServiceType {
    func loadMeta(habitId: UUID) async throws -> HabitDetailMeta
    func loadSchedule(habitId: UUID) async throws -> HabitScheduleWindow?
    func loadTrackGoal(habitId: UUID) async throws -> HabitTrackGoal?
    func loadRecurrenceDays(habitId: UUID) async throws -> Set<Int>
    func loadCompletionsCount(habitId: UUID) async throws -> Int
    func loadMomentum(habitId: UUID) async throws -> Int
}

/// Protocol for loading progress snapshots
protocol HabitDetailProgressServiceType {
    func loadProgressSnapshot(habitId: UUID, date: Date) async throws -> HabitInstance?
}

// MARK: - SupabaseHabitDetailDataService

/// Supabase implementation of habit detail data service
final class SupabaseHabitDetailDataService: HabitDetailDataServiceType {
    private let client: SupabaseClient
    private let repository: RepositoryProtocol
    private let momentumService: HabitMomentumService
    
    init(
        client: SupabaseClient = SupabaseManager.shared.client,
        repository: RepositoryProtocol = SupabaseManager.shared.repository
    ) {
        self.client = client
        self.repository = repository
        self.momentumService = HabitMomentumService(client: client, repository: repository)
    }
    
    // MARK: - Load Meta
    
    func loadMeta(habitId: UUID) async throws -> HabitDetailMeta {
        if let row = try await repository.fetchHabit(id: habitId) {
            return HabitDetailMeta(title: row.title ?? "Habit", emoji: row.emoji ?? "")
        }
        throw URLError(.fileDoesNotExist)
    }
    
    // MARK: - Load Schedule
    
    func loadSchedule(habitId: UUID) async throws -> HabitScheduleWindow? {
        do {
            if let row = try await repository.fetchHabitSchedule(habitId: habitId) {
                return HabitScheduleWindow(from: row.from_time, to: row.to_time)
            }
            return nil
        } catch {
            return nil
        }
    }
    
    // MARK: - Load Track Goal
    
    func loadTrackGoal(habitId: UUID) async throws -> HabitTrackGoal? {
        do {
            if let row = try await repository.fetchHabitTrackGoal(habitId: habitId) {
                var unit = HabitUnit.times.rawValue
                if !row.goal_unit.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    unit = row.goal_unit
                }
                return HabitTrackGoal(value: row.goal_value, unit: unit)
            }
            return nil
        } catch {
            return nil
        }
    }
    
    // MARK: - Load Recurrence Days
    
    func loadRecurrenceDays(habitId: UUID) async throws -> Set<Int> {
        async let frequencyTask = repository.fetchHabitRecurrence(habitId: habitId)
        async let daysTask = repository.fetchHabitRecurrenceDays(habitId: habitId)
        
        let (freqRow, dayRows) = try await (frequencyTask, daysTask)
        let freq = freqRow?.frequency
        let days = dayRows.map { Int($0.dow) }
        
        #if DEBUG
        print("📅 [HabitDetailDataService] loadRecurrenceDays for \(habitId): days=\(days), freq=\(freq ?? "nil")")
        #endif
        
        if !days.isEmpty { return Set(days) }
        
        switch freq {
        case "daily": return Set(1...7)
        case "weekdays": return [1, 2, 3, 4, 5]
        case "weekends": return [6, 7]
        default: return []
        }
    }
    
    // MARK: - Load Completions Count
    
    func loadCompletionsCount(habitId: UUID) async throws -> Int {
        try await repository.countHabitCompletions(habitId: habitId)
    }
    
    // MARK: - Load Momentum
    
    func loadMomentum(habitId: UUID) async throws -> Int {
        try await momentumService.loadMomentum(habitId: habitId)
    }
}

// MARK: - SupabaseHabitDetailProgressService

/// Supabase implementation of progress snapshot service
final class SupabaseHabitDetailProgressService: HabitDetailProgressServiceType {
    private let feed: SupabaseHabitsFeedService
    
    init(feed: SupabaseHabitsFeedService = .shared) {
        self.feed = feed
    }
    
    func loadProgressSnapshot(habitId: UUID, date: Date) async throws -> HabitInstance? {
        let bundle = try await feed.loadDay(date: date)
        let combined = bundle.now + bundle.upcoming + bundle.completed + bundle.skipped
        return combined.first { $0.id == habitId }
    }
}
