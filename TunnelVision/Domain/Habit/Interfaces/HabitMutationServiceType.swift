import Foundation

public protocol HabitMutationServiceProtocol: Sendable {
    func createHabit(from draft: HabitDraft, withId forcedId: UUID?) async throws -> Habit
    func updateHabit(id: UUID, from draft: HabitDraft) async throws -> Habit
    func deleteHabit(id: UUID) async throws
}

public extension HabitMutationServiceProtocol {
    func createHabit(from draft: HabitDraft) async throws -> Habit {
        try await createHabit(from: draft, withId: nil)
    }
}
