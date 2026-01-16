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
    private let habitRepository: HabitRepositoryProtocol
    private let momentumService: HabitMomentumService
    private let statsCache = HabitStatsCacheStore.shared
    
    init(
        habitRepository: HabitRepositoryProtocol
    ) {
        self.habitRepository = habitRepository
        self.momentumService = HabitMomentumService(habitRepository: habitRepository)
    }
    
    // MARK: - Load Meta
    
    func loadMeta(habitId: UUID) async throws -> HabitDetailMeta {
        let habit = try await self.habitRepository.fetchHabit(id: habitId)
        return HabitDetailMeta(title: habit.title, emoji: habit.emoji)
    }
    
    // MARK: - Load Schedule
    
    func loadSchedule(habitId: UUID) async throws -> HabitScheduleWindow? {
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
    
    func loadTrackGoal(habitId: UUID) async throws -> HabitTrackGoal? {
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
    
    func loadRecurrenceDays(habitId: UUID) async throws -> Set<Int> {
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
    
    func loadCompletionsCount(habitId: UUID) async throws -> Int {
        let cached = statsCache.get(habitId: habitId)
        switch cached {
        case .hit(let snapshot), .stale(let snapshot):
            return snapshot.completions
        case .miss:
            break
        }
        let completions = try await self.habitRepository.fetchHabitCompletions(habitId: habitId)
        if case .hit(let prior) = cached {
            statsCache.set(habitId: habitId, momentum: prior.momentum, completions: completions.count)
        } else if case .stale(let prior) = cached {
            statsCache.set(habitId: habitId, momentum: prior.momentum, completions: completions.count)
        } else {
            statsCache.set(habitId: habitId, momentum: 0, completions: completions.count)
        }
        return completions.count
    }
    
    // MARK: - Load Momentum
    
    func loadMomentum(habitId: UUID) async throws -> Int {
        let cached = statsCache.get(habitId: habitId)
        switch cached {
        case .hit(let snapshot), .stale(let snapshot):
            return snapshot.momentum
        case .miss:
            break
        }
        let momentum = try await momentumService.loadMomentum(habitId: habitId)
        if case .hit(let prior) = cached {
            statsCache.set(habitId: habitId, momentum: momentum, completions: prior.completions)
        } else if case .stale(let prior) = cached {
            statsCache.set(habitId: habitId, momentum: momentum, completions: prior.completions)
        } else {
            statsCache.set(habitId: habitId, momentum: momentum, completions: 0)
        }
        return momentum
    }
}

// MARK: - SupabaseHabitDetailProgressService

/// Supabase implementation of progress snapshot service
final class SupabaseHabitDetailProgressService: HabitDetailProgressServiceType {
    private let feed: HabitsFeedService
    
    init(feed: HabitsFeedService) {
        self.feed = feed
    }
    
    func loadProgressSnapshot(habitId: UUID, date: Date) async throws -> HabitInstance? {
        let bundle = try await feed.loadDay(date: date)
        let combined = bundle.now + bundle.upcoming + bundle.completed + bundle.skipped
        return combined.first { $0.id == habitId }
    }
}
