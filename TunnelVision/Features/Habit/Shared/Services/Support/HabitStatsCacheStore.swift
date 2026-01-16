import Foundation

struct HabitStatsSnapshot: Codable, Sendable {
    let momentum: Int
    let completions: Int
}

final class HabitStatsCacheStore {
    static let shared = HabitStatsCacheStore()

    private let store = CacheStore<HabitStatsSnapshot>(namespace: "habit-stats-cache")
    private let policy = CachePolicy(ttl: 3600)

    func get(habitId: UUID) -> CacheResult<HabitStatsSnapshot> {
        store.get(habitId.uuidString.lowercased(), policy: policy)
    }

    func set(habitId: UUID, momentum: Int, completions: Int) {
        store.set(HabitStatsSnapshot(momentum: momentum, completions: completions), for: habitId.uuidString.lowercased())
    }

    func invalidate(habitId: UUID) {
        store.invalidate(habitId.uuidString.lowercased())
    }
}
