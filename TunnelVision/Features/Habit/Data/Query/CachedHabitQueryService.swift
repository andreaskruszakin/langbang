import Foundation

struct HabitDayCachePayload: Codable {
    let bundle: HabitDayBundle
    let progress: [DayProgress]
}

@MainActor
final class CachedHabitQueryService: HabitQueryServiceType, HabitQueryCacheProviding {

    private let base: HabitQueryServiceType
    private let sessionProvider: AuthSessionProviding
    private let dayKeyProvider: DayKeyProviderType
    private let store: CacheStore<HabitDayCachePayload>
    private let policy: CachePolicy
    private let logger: CacheEventLogging?
    private(set) var lastLoadWasStale: Bool = false

    init(
        base: HabitQueryServiceType,
        sessionProvider: AuthSessionProviding,
        dayKeyProvider: DayKeyProviderType = DayKeyProvider(),
        store: CacheStore<HabitDayCachePayload> = CacheStore(namespace: "habit-day-cache"),
        policy: CachePolicy = CacheConfiguration.habitDay,
        logger: CacheEventLogging? = CachePrintLogger()
    ) {
        self.base = base
        self.sessionProvider = sessionProvider
        self.dayKeyProvider = dayKeyProvider
        self.store = store
        self.policy = policy
        self.logger = logger
    }

    func cachedDayWithProgress(date: Date) -> (HabitDayBundle, [DayProgress])? {
        guard let userId = sessionProvider.getCurrentSession()?.userId else { return nil }
        let key = cacheKey(userId: userId, dayKey: dayKeyProvider.dayKey(for: date, timeZone: nil))
        switch store.get(key, policy: policy) {
        case .hit(let payload):
            lastLoadWasStale = false
            log(.hit, operation: "prefill", key: key)
            return (payload.bundle, payload.progress)
        case .stale(let payload):
            lastLoadWasStale = true
            log(.stale, operation: "prefill", key: key)
            return (payload.bundle, payload.progress)
        case .miss:
            lastLoadWasStale = false
            return nil
        }
    }

    func loadDayWithProgress(date: Date) async throws -> (HabitDayBundle, [DayProgress]) {
        try await loadDayWithProgress(date: date, forceRefresh: false)
    }

    func loadDayWithProgress(date: Date, forceRefresh: Bool) async throws -> (HabitDayBundle, [DayProgress]) {
        guard let userId = sessionProvider.getCurrentSession()?.userId else {
            lastLoadWasStale = false
            return try await base.loadDayWithProgress(date: date, forceRefresh: forceRefresh)
        }

        let dayKey = dayKeyProvider.dayKey(for: date, timeZone: nil)
        let key = cacheKey(userId: userId, dayKey: dayKey)

        if !forceRefresh {
            switch store.get(key, policy: policy) {
            case .hit(let payload):
                lastLoadWasStale = false
                log(.hit, operation: "loadDay", key: key)
                return (payload.bundle, payload.progress)
            case .stale(let payload):
                lastLoadWasStale = true
                log(.stale, operation: "loadDay", key: key)
                Task { [weak self] in
                    guard let self else { return }
                    _ = try? await self.refreshAndCache(userId: userId, date: date, dayKey: dayKey, key: key)
                }
                return (payload.bundle, payload.progress)
            case .miss:
                break
            }
        }

        do {
            let result = try await refreshAndCache(userId: userId, date: date, dayKey: dayKey, key: key)
            lastLoadWasStale = false
            return result
        } catch {
            if let fallback = store.peek(key) {
                lastLoadWasStale = true
                log(.stale, operation: "loadDay-fallback", key: key)
                return (fallback.bundle, fallback.progress)
            }
            lastLoadWasStale = false
            throw error
        }
    }

    func loadActivityDays(from: Date, to: Date) async throws -> Set<String> {
        try await base.loadActivityDays(from: from, to: to)
    }

    func loadAllHabits() async throws -> [Habit] {
        try await base.loadAllHabits()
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
        if let userId = sessionProvider.getCurrentSession()?.userId {
            store.invalidate(tag: userTag(userId))
        } else {
            store.clearAllCache()
        }
        await base.clearCaches()
    }

    // MARK: - Private

    private func refreshAndCache(
        userId: UUID,
        date: Date,
        dayKey: String,
        key: String
    ) async throws -> (HabitDayBundle, [DayProgress]) {
        let start = CFAbsoluteTimeGetCurrent()
        let (bundle, progress) = try await base.loadDayWithProgress(date: date, forceRefresh: true)
        let payload = HabitDayCachePayload(bundle: bundle, progress: progress)
        store.set(payload, for: key, tags: cacheTags(bundle: bundle, userId: userId, dayKey: dayKey))
        log(.refresh, operation: "loadDay", key: key, duration: CFAbsoluteTimeGetCurrent() - start)
        return (bundle, progress)
    }

    private func cacheTags(bundle: HabitDayBundle, userId: UUID, dayKey: String) -> [String] {
        var tags: Set<String> = [userTag(userId), dayTag(dayKey)]
        let all = bundle.now + bundle.upcoming + bundle.completed + bundle.skipped
        for habit in all {
            tags.insert(habitTag(habit.id))
        }
        return Array(tags)
    }

    private func cacheKey(userId: UUID, dayKey: String) -> String {
        "\(userId.uuidString.lowercased())|\(dayKey)"
    }

    private func userTag(_ userId: UUID) -> String {
        "user_\(userId.uuidString.lowercased())"
    }

    private func dayTag(_ dayKey: String) -> String {
        "day_\(dayKey)"
    }

    private func habitTag(_ habitId: UUID) -> String {
        "habit_\(habitId.uuidString.lowercased())"
    }

    private func log(
        _ result: CacheEventResult,
        operation: String,
        key: String,
        duration: TimeInterval? = nil
    ) {
        logger?.log(CacheEvent(namespace: store.cacheIdentifier, operation: operation, key: key, result: result, duration: duration))
    }
}
