import Foundation

@MainActor
final class CachedHabitQueryService: HabitQueryServiceType {
    private let base: HabitQueryServiceType
    private let sessionProvider: AuthSessionProviding
    private let dayKeyProvider: DayKeyProviderType
    private let cacheStore = HabitDayCacheStore()
    private let policy = CachePolicy(ttl: 120, staleWhileRevalidate: 86400)

    init(
        base: HabitQueryServiceType,
        sessionProvider: AuthSessionProviding,
        dayKeyProvider: DayKeyProviderType = DayKeyProvider()
    ) {
        self.base = base
        self.sessionProvider = sessionProvider
        self.dayKeyProvider = dayKeyProvider
    }

    func loadDayWithProgress(date: Date) async throws -> (HabitDayBundle, [DayProgress]) {
        guard let userId = sessionProvider.getCurrentSession()?.userId?.uuidString.lowercased() else {
            return try await base.loadDayWithProgress(date: date)
        }
        let key = dayKeyProvider.dayKey(for: date, timeZone: nil)
        let cached = cacheStore.get(userId: userId, dayKey: key)
        switch cached {
        case .hit(let payload), .stale(let payload):
            return (payload.bundle, payload.progress)
        case .miss:
            break
        }
        let (bundle, progress) = try await base.loadDayWithProgress(date: date)
        cacheStore.set(userId: userId, dayKey: key, bundle: bundle, progress: progress)
        return (bundle, progress)
    }

    func refreshDayStreak(asOf date: Date) async throws -> Int {
        try await base.refreshDayStreak(asOf: date)
    }

    func refreshTotalCompletedDays() async throws -> Int {
        try await base.refreshTotalCompletedDays()
    }

    func dayStreak(asOf date: Date) async -> Int {
        await base.dayStreak(asOf: date)
    }

    func totalCompletedDays() async -> Int {
        await base.totalCompletedDays()
    }

    func clearCaches() async {
        if let userId = sessionProvider.getCurrentSession()?.userId?.uuidString.lowercased() {
            cacheStore.invalidateAll(userId: userId)
        }
        await base.clearCaches()
    }
}
