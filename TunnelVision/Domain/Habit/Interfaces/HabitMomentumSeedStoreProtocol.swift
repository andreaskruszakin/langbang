import Foundation

public protocol HabitMomentumSeedStoreProtocol: Sendable {
    func loadSeed(habitId: UUID, dayKey: String) -> HabitMomentumSeed?
    func saveSeed(_ seed: HabitMomentumSeed, habitId: UUID, dayKey: String)
    func clearSeed(habitId: UUID, dayKey: String)
}
