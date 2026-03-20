import Foundation

public protocol HabitHealthLinkRepositoryProtocol: Sendable {
    func fetchHealthLink(habitId: UUID) async throws -> HabitHealthLink?
    func fetchHealthLinks(habitIds: [UUID]) async throws -> [HabitHealthLink]
    func upsertHealthLink(_ link: HabitHealthLink) async throws -> HabitHealthLink
    func deleteHealthLink(habitId: UUID) async throws
}

