import Foundation

final class UserDefaultsHabitMomentumSeedStore: @unchecked Sendable, HabitMomentumSeedStoreProtocol {
    private let defaults: UserDefaults
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()
    private let keyPrefix = "habit_momentum_seed"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func loadSeed(habitId: UUID, dayKey: String) -> HabitMomentumSeed? {
        guard let data = defaults.data(forKey: storageKey(habitId: habitId, dayKey: dayKey)) else {
            return nil
        }

        return try? decoder.decode(HabitMomentumSeed.self, from: data)
    }

    func saveSeed(_ seed: HabitMomentumSeed, habitId: UUID, dayKey: String) {
        guard let data = try? encoder.encode(seed) else { return }
        defaults.set(data, forKey: storageKey(habitId: habitId, dayKey: dayKey))
    }

    func clearSeed(habitId: UUID, dayKey: String) {
        defaults.removeObject(forKey: storageKey(habitId: habitId, dayKey: dayKey))
    }

    private func storageKey(habitId: UUID, dayKey: String) -> String {
        "\(keyPrefix).\(habitId.uuidString).\(dayKey)"
    }
}
