import Foundation
import Combine
import Realtime

// MARK: - Day key

/// Computes day keys with optional timezone context.
protocol DayKeyProviderType {
    func dayKey(for date: Date, timeZone: TimeZone?) -> String
}

struct DayKeyProvider: DayKeyProviderType {
    func dayKey(for date: Date, timeZone: TimeZone? = nil) -> String {
        date.tv_dayKey(timeZone: timeZone)
    }
}

// MARK: - Caching

struct HabitDayCacheEntry {
    let bundle: HabitDayBundle
    let progress: [DayProgress]
    let timestamp: Date
}

/// Handles in-memory + disk caching for habit day bundles.
@MainActor
protocol HabitCacheServiceType {
    func load(dayKey: String) -> HabitDayCacheEntry?
    func save(dayKey: String, bundle: HabitDayBundle, progress: [DayProgress])
    func invalidate(dayKey: String)
    func removeHabit(_ habitId: UUID)
    func invalidateAll()
}

@MainActor
final class HabitCacheService: HabitCacheServiceType {
    private let store = HabitDayCacheStore()
    private let sessionProvider: AuthSessionProviding
    private let getFallbackUserId: () -> UUID?

    init(
        sessionProvider: AuthSessionProviding,
        getFallbackUserId: @escaping () -> UUID?
    ) {
        self.sessionProvider = sessionProvider
        self.getFallbackUserId = getFallbackUserId
    }

    func load(dayKey: String) -> HabitDayCacheEntry? {
        guard let userId = (sessionProvider.getCurrentSession()?.userId ?? getFallbackUserId())?.uuidString.lowercased() else {
            #if DEBUG
            let currentId = sessionProvider.getCurrentSession()?.userId
            let fallbackId = getFallbackUserId()
            let reason = currentId == nil && fallbackId == nil ? "missing user id" : "no cache entry"
            HabitLogger.debug("HabitCacheService: cache miss for \(dayKey) (\(reason))")
            #endif
            return nil
        }
        let cachedResult = store.get(userId: userId, dayKey: dayKey)
        let cached: HabitDayCachePayload
        switch cachedResult {
        case .hit(let payload), .stale(let payload):
            cached = payload
        case .miss:
            #if DEBUG
            let currentId = sessionProvider.getCurrentSession()?.userId
            let fallbackId = getFallbackUserId()
            let reason = currentId == nil && fallbackId == nil ? "missing user id" : "no cache entry"
            HabitLogger.debug("HabitCacheService: cache miss for \(dayKey) (\(reason))")
            #endif
            return nil
        }
        // If recurrence data is missing, treat as stale to avoid showing "Custom" then flipping.
        let allHabits = cached.bundle.now + cached.bundle.upcoming + cached.bundle.completed + cached.bundle.skipped
        let hasRecurrence = allHabits.allSatisfy { !$0.recurrenceDays.isEmpty }
        guard hasRecurrence else {
            // Invalidate the stale cache so we fetch fresh data.
            store.invalidate(userId: userId, dayKey: dayKey)
            return nil
        }
        return HabitDayCacheEntry(bundle: cached.bundle, progress: cached.progress, timestamp: Date())
    }

    func save(dayKey: String, bundle: HabitDayBundle, progress: [DayProgress]) {
        if let userId = sessionProvider.getCurrentSession()?.userId.uuidString.lowercased() {
            store.set(userId: userId, dayKey: dayKey, bundle: bundle, progress: progress)
        }
    }

    func invalidate(dayKey: String) {
        if let userId = sessionProvider.getCurrentSession()?.userId.uuidString.lowercased() {
            store.invalidate(userId: userId, dayKey: dayKey)
        }
    }
    
    func removeHabit(_ habitId: UUID) {
        if let userId = sessionProvider.getCurrentSession()?.userId.uuidString.lowercased() {
            store.pruneHabit(userId: userId, habitId: habitId)
        }
    }

    func invalidateAll() {
        store.clearAll()
        HabitLogger.debug("HabitCacheService: invalidated all caches")
    }
}

// MARK: - Events

enum HabitEvent {
    case created
    case updated(UUID?)  // habitId if available
    case started(UUID?)  // habitId if available - for starting a habit (not toggle)
    case skipped(UUID?)  // habitId if available
    case undone(UUID?)   // habitId if available - for undo completed/skipped
    case progressUpdated(habitId: UUID, progress: HabitProgress, completed: Bool)
    case deleted(UUID?)
}

protocol HabitEventsBusType {
    var events: AnyPublisher<HabitEvent, Never> { get }
}

final class HabitEventsBus: HabitEventsBusType {
    let events: AnyPublisher<HabitEvent, Never>

    init(center: NotificationCenter = .default) {
        let created = center.publisher(for: .habitCreated).map { _ in HabitEvent.created }
        let updated = center.publisher(for: .habitUpdated)
            .map { note in HabitEvent.updated(note.object as? UUID) }
        let started = center.publisher(for: .habitStarted)
            .map { note in HabitEvent.started(note.object as? UUID) }
        let skipped = center.publisher(for: .habitSkipped)
            .map { note in HabitEvent.skipped(note.object as? UUID) }
        let undone = center.publisher(for: .habitUndone)
            .map { note in HabitEvent.undone(note.object as? UUID) }
        let progressUpdated = center.publisher(for: .habitProgressUpdated)
            .compactMap { note -> HabitEvent? in
                guard let payload = note.object as? HabitProgressUpdatePayloadNotification else { return nil } // Was HabitProgressUpdatePayload
                return HabitEvent.progressUpdated(habitId: payload.habitId, progress: payload.progress, completed: payload.completed)
            }
        let deleted = center.publisher(for: .habitDeleted)
            .map { note in HabitEvent.deleted(note.object as? UUID) }
        let merge1 = Publishers.Merge4(created, updated, started, skipped)
        let merge2 = Publishers.Merge3(undone, progressUpdated, deleted)
        events = Publishers.Merge(merge1, merge2).eraseToAnyPublisher()
    }
}

// MARK: - Realtime

protocol HabitRealtimeServiceType {
    func subscribe(to dayKey: String, onChange: @escaping @MainActor () -> Void) async
    func stop(reason: String) async
}

@MainActor
final class HabitRealtimeService: HabitRealtimeServiceType {
    private var subscription: RealtimeSubscription?
    private var activeDayKey: String?
    private let manager: SupabaseManager

    init(manager: SupabaseManager? = nil) {
        if let manager {
            self.manager = manager
        } else {
            self.manager = .shared
        }
    }

    func subscribe(to dayKey: String, onChange: @escaping @MainActor () -> Void) async {
        guard !dayKey.isEmpty else { return }
        if activeDayKey == dayKey, subscription != nil {
            return
        }
        await stop(reason: "switch-day")
        let key = RealtimeChannelKey(schema: "public", table: "habit_occurrences", filter: "day_key=eq.\(dayKey)")
        do {
            let sub = try await manager.realtimeRegistry.makeSubscription(key: key, source: "HabitsViewModel") { channel in
                channel.onPostgresChange(InsertAction.self, schema: "public", table: "habit_occurrences", filter: "day_key=eq.\(dayKey)") { _ in
                    Task { @MainActor in onChange() }
                }
                channel.onPostgresChange(UpdateAction.self, schema: "public", table: "habit_occurrences", filter: "day_key=eq.\(dayKey)") { _ in
                    Task { @MainActor in onChange() }
                }
                channel.onPostgresChange(DeleteAction.self, schema: "public", table: "habit_occurrences", filter: "day_key=eq.\(dayKey)") { _ in
                    Task { @MainActor in onChange() }
                }
            }
            subscription = sub
            activeDayKey = dayKey
        } catch {
HabitLogger.error("HabitRealtimeService: failed to subscribe: \(error.localizedDescription)")
        }
    }

    func stop(reason: String) async {
        guard let subscription else { return }
        self.subscription = nil
        activeDayKey = nil
        await subscription.cancel(reason: reason)
    }
}

// MARK: - Reload scheduling

protocol HabitReloadSchedulerType {
    func scheduleRealtimeReload(_ load: @escaping @MainActor () async -> Void)
    func enqueueMutationReload(_ load: @escaping @MainActor () async -> Void)
}

final class HabitReloadScheduler: HabitReloadSchedulerType {
    private var reloadDebounce: Task<Void, Never>?
    private var mutationReload: Task<Void, Never>?

    func scheduleRealtimeReload(_ load: @escaping @MainActor () async -> Void) {
        reloadDebounce?.cancel()
        reloadDebounce = Task {
            try? await Task.sleep(nanoseconds: 250_000_000)
            await load()
        }
    }

    func enqueueMutationReload(_ load: @escaping @MainActor () async -> Void) {
        mutationReload?.cancel()
        mutationReload = Task {
            try? await Task.sleep(nanoseconds: 150_000_000)
            await load()
        }
    }
}

// MARK: - Ticker

protocol HabitTickerType {
    func start(interval: Duration, tick: @escaping @MainActor () -> Void)
    func stop()
}

final class HabitTicker: HabitTickerType {
    private var task: Task<Void, Never>?

    func start(interval: Duration, tick: @escaping @MainActor () -> Void) {
        task?.cancel()
        task = Task {
            while !Task.isCancelled {
                try? await Task.sleep(for: interval)
                if Task.isCancelled { break }
                await tick()
            }
        }
    }

    func stop() {
        task?.cancel()
        task = nil
    }
}
