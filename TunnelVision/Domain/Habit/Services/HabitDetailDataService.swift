import Foundation

// MARK: - Data Contracts

/// Habit metadata (title and emoji)
public struct HabitDetailMeta: Sendable {
    public let title: String
    public let emoji: String
    public let ownerUserId: UUID
}

/// Schedule time window
public struct HabitScheduleWindow: Sendable {
    public let from: String
    public let to: String
}

/// Track habit goal
public struct HabitTrackGoal: Sendable {
    public let value: Int
    public let unit: String
}

// MARK: - Protocols

/// Protocol for loading habit detail data
public protocol HabitDetailDataServiceProtocol: Sendable {
    func loadHabitType(habitId: UUID) async throws -> HabitType
    func loadMeta(habitId: UUID) async throws -> HabitDetailMeta
    func loadSchedule(habitId: UUID) async throws -> HabitScheduleWindow?
    func loadTrackGoal(habitId: UUID) async throws -> HabitTrackGoal?
    func loadRecurrenceDays(habitId: UUID) async throws -> Set<Int>
    func loadCompletionsCount(habitId: UUID) async throws -> Int
    func loadMomentum(habitId: UUID) async throws -> Int
}

/// Protocol for loading progress snapshots
public protocol HabitDetailProgressServiceProtocol: Sendable {
    func loadProgressSnapshot(habitId: UUID, date: Date) async throws -> HabitInstance?
}

// MARK: - RemoteHabitDetailDataService

/// Remote implementation of habit detail data service.
/// Coordinates between data access and the business requirements.
public final class RemoteHabitDetailDataService: HabitDetailDataServiceProtocol {
    private let habitRepository: HabitRepositoryProtocol
    private let momentumService: HabitMomentumService
    
    public init(
        habitRepository: HabitRepositoryProtocol
    ) {
        self.habitRepository = habitRepository
        self.momentumService = HabitMomentumService(habitRepository: habitRepository)
    }

    // MARK: - Load Habit Type

    public func loadHabitType(habitId: UUID) async throws -> HabitType {
        let habit = try await self.habitRepository.fetchHabit(id: habitId)
        return habit.habitType
    }
    
    // MARK: - Load Meta
    
    public func loadMeta(habitId: UUID) async throws -> HabitDetailMeta {
        let habit = try await self.habitRepository.fetchHabit(id: habitId)
        return HabitDetailMeta(title: habit.title, emoji: habit.emoji, ownerUserId: habit.userId)
    }
    
    // MARK: - Load Schedule
    
    public func loadSchedule(habitId: UUID) async throws -> HabitScheduleWindow? {
        do {
            let habit = try await self.habitRepository.fetchHabit(id: habitId)
            if let s = habit.schedule {
                return HabitScheduleWindow(from: s.fromTime.asString, to: s.toTime.asString)
            }
            return nil
        } catch {
            return nil
        }
    }
    
    // MARK: - Load Track Goal
    
    public func loadTrackGoal(habitId: UUID) async throws -> HabitTrackGoal? {
        do {
            let habit = try await self.habitRepository.fetchHabit(id: habitId)
            if let g = habit.trackGoal {
                var unit = HabitUnit.times.rawValue
                if !g.goalUnit.trimmed.isEmpty {
                    unit = g.goalUnit
                }
                return HabitTrackGoal(value: g.goalValue, unit: unit)
            }
            return nil
        } catch {
            return nil
        }
    }
    
    // MARK: - Load Recurrence Days
    
    public func loadRecurrenceDays(habitId: UUID) async throws -> Set<Int> {
        do {
            let habit = try await self.habitRepository.fetchHabit(id: habitId)
            let days = habit.recurrence.days
            
            #if DEBUG
            print("📅 [HabitDetailDataService] loadRecurrenceDays for \(habitId): days=\(days), freq=\(habit.recurrence.frequency.rawValue)")
            #endif
            
            if !days.isEmpty { return days }
            
            switch habit.recurrence.frequency {
            case .daily: return Set(1...7)
            case .weekdays: return [1, 2, 3, 4, 5]
            case .weekends: return [6, 7]
            default: return []
            }
        } catch {
            return []
        }
    }
    
    // MARK: - Load Completions Count
    
    public func loadCompletionsCount(habitId: UUID) async throws -> Int {
        let completions = try await self.habitRepository.fetchHabitCompletions(habitId: habitId)
        return completions.count
    }
    
    // MARK: - Load Momentum
    
    public func loadMomentum(habitId: UUID) async throws -> Int {
        let momentum = try await momentumService.loadMomentum(habitId: habitId)
        return momentum
    }
}

// MARK: - RemoteHabitDetailProgressService

/// Remote implementation of progress snapshot service
public final class RemoteHabitDetailProgressService: HabitDetailProgressServiceProtocol {
    private let feed: HabitFeedRepositoryProtocol
    
    public init(feed: HabitFeedRepositoryProtocol) {
        self.feed = feed
    }
    
    public func loadProgressSnapshot(habitId: UUID, date: Date) async throws -> HabitInstance? {
        let bundle = try await feed.loadDay(date: date)
        let combined = bundle.now + bundle.upcoming + bundle.completed + bundle.skipped
        return combined.first { $0.id == habitId }
    }
}
