import Foundation

public protocol HabitDraftServiceType: Sendable {
    func loadHabitForEdit(id: UUID) async throws -> HabitDraft
    func createFreshDraft(type: HabitType) -> HabitDraft
}
