import Foundation

/// Implementation of `HabitFeedQueryServiceProtocol` that performs network queries
/// and uses `HabitFeedMapper` to transform raw data into domain models.
@MainActor
public final class HabitFeedQueryService: HabitFeedQueryServiceProtocol {
    private let habitRepository: HabitRepositoryProtocol
    private let sessionProvider: AuthSessionProviding
    private let mapper: HabitFeedMapper
    private let shieldRepository: ShieldRepositoryProtocol
    
    public init(
        habitRepository: HabitRepositoryProtocol,
        sessionProvider: AuthSessionProviding,
        mapper: HabitFeedMapper,
        shieldRepository: ShieldRepositoryProtocol
    ) {
        self.habitRepository = habitRepository
        self.sessionProvider = sessionProvider
        self.mapper = mapper
        self.shieldRepository = shieldRepository
    }
    
    public func loadDayWithProgress(date: Date) async throws -> (HabitDayBundle, [DayProgress]) {
        guard let userId = sessionProvider.getCurrentSession()?.userId else {
            throw DomainError.notAuthenticated
        }
        
        let dayKey = date.tv_dayKey()
        
        // 1. Fetch habits and occurrences for the window
        // In a real implementation, this might be a specialized RPC or join query.
        // Here we use the repository's existing methods.
        let habits = try await habitRepository.fetchHabits(userId: userId)
        let occurrences = try await habitRepository.fetchHabitOccurrences(userId: userId, fromDayKey: dayKey, toDayKey: dayKey)
        
        // 2. Build lookup maps for the mapper
        var allowedDays: [UUID: Set<Int16>] = [:]
        for habit in habits {
            allowedDays[habit.id] = Set(habit.recurrence.days.map { Int16($0) })
        }
        
        // 3. Map to raw rows for the mapper (or adapt mapper to take occurrences)
        // Since HabitFeedMapper takes HabitOccurrenceRow, we adapt.
        let rows = occurrences.map { occ -> HabitOccurrenceRow in
            let habit = habits.first(where: { $0.id == occ.habitId })
            return HabitOccurrenceRow(
                habitId: occ.habitId,
                userId: userId,
                title: habit?.title,
                emoji: habit?.emoji,
                habitType: habit?.habitType.rawValue,
                timezone: habit?.timezone,
                dayKey: occ.dayKey,
                occurrenceId: occ.id,
                startAt: occ.startAt,
                endAt: occ.endAt,
                updatedAt: occ.updatedAt,
                progressId: occ.progress?.id,
                value: occ.progress?.value,
                unit: occ.progress?.unit.rawValue,
                completed: occ.progress?.completed,
                isSkipped: occ.progress?.isSkipped,
                completedAt: occ.progress?.completedAt,
                progressUpdatedAt: occ.progress?.updatedAt
            )
        }
        
        // 4. Map rows to instances
        let instances = await mapper.mapRowsToInstances(
            rows,
            habits: habits,
            selectedDate: date,
            allowedDays: allowedDays,
            shieldRepository: shieldRepository,
            autoStartHandler: { _ in } // Default empty handler
        )
        
        // 5. Categorize instances into the bundle
        var now: [HabitInstance] = []
        var upcoming: [HabitInstance] = []
        var completed: [HabitInstance] = []
        var skipped: [HabitInstance] = []
        
        for instance in instances {
            if instance.skipped {
                skipped.append(instance)
            } else if instance.completed {
                completed.append(instance)
            } else if isNow(instance, on: date) {
                now.append(instance)
            } else {
                upcoming.append(instance)
            }
        }
        
        let bundle = HabitDayBundle(
            dateKey: dayKey,
            now: now,
            upcoming: upcoming,
            completed: completed,
            skipped: skipped,
            windowStats: [:] // Populated by higher-level services if needed
        )
        
        return (bundle, [])
    }
    
    public func clearCaches() async {
        // Implementation for clearing any local query caches
    }
    
    private func isNow(_ instance: HabitInstance, on date: Date) -> Bool {
        // Simple logic: if it's scheduled for today and not completed/skipped, 
        // it's either "now" or "upcoming" based on time.
        // For simplicity, we treat all active today as "now" if no start time, 
        // or compare with current time.
        guard let startAt = instance.startAt else { return true }
        return startAt <= Date()
    }
}
