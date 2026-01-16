import Foundation

struct HabitDayCachePayload: Codable, Sendable {
    let bundle: HabitDayBundle
    let progress: [DayProgress]
}

final class HabitDayCacheStore {
    private let store = CacheStore<HabitDayCachePayload>(namespace: "habit-day-cache")
    private let policy = CachePolicy(ttl: 120, staleWhileRevalidate: 86400)

    func get(userId: String, dayKey: String) -> CacheResult<HabitDayCachePayload> {
        store.get(cacheKey(userId: userId, dayKey: dayKey), policy: policy)
    }

    func set(userId: String, dayKey: String, bundle: HabitDayBundle, progress: [DayProgress]) {
        let payload = HabitDayCachePayload(bundle: bundle, progress: progress)
        store.set(payload, for: cacheKey(userId: userId, dayKey: dayKey))
    }

    func invalidate(userId: String, dayKey: String) {
        store.invalidate(cacheKey(userId: userId, dayKey: dayKey))
    }

    func invalidateAll(userId: String) {
        let prefix = "\(userId.lowercased())|"
        for key in store.allKeys() where key.hasPrefix(prefix) {
            store.invalidate(key)
        }
    }

    func pruneHabit(userId: String, habitId: UUID) {
        let prefix = "\(userId.lowercased())|"
        for key in store.allKeys() where key.hasPrefix(prefix) {
            guard let payload = store.peek(key) else { continue }
            let prunedBundle = HabitDayBundle(
                dateKey: payload.bundle.dateKey,
                now: payload.bundle.now.filter { $0.id != habitId },
                upcoming: payload.bundle.upcoming.filter { $0.id != habitId },
                completed: payload.bundle.completed.filter { $0.id != habitId },
                skipped: payload.bundle.skipped.filter { $0.id != habitId },
                windowStats: payload.bundle.windowStats
            )
            store.set(HabitDayCachePayload(bundle: prunedBundle, progress: payload.progress), for: key)
        }
    }

    func clearAll() {
        store.clearAllCache()
    }

    private func cacheKey(userId: String, dayKey: String) -> String {
        "\(userId.lowercased())|\(dayKey)"
    }
}
