import Foundation

@MainActor
public protocol HabitBlockConfigServiceProtocol {
    func fetchBlocks(for habitId: UUID) async throws -> [HabitBlockPayload]
    func replaceBlocks(for habitId: UUID, payloads: [HabitBlockPayload]) async throws
    func deleteBlocks(for habitId: UUID) async throws
    func hasBlocks(for habitId: UUID) async -> Bool
    func countBlockedItems(for habitId: UUID) async -> Int
}
