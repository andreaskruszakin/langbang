import Foundation

public protocol HabitDraftServiceProtocol: Sendable {
    func loadHabitForEdit(id: UUID) async throws -> HabitDraft
    func createFreshDraft(type: HabitType) -> HabitDraft
}
