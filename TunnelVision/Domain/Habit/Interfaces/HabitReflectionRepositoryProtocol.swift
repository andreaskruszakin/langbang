import Foundation

public protocol HabitReflectionRepositoryProtocol: Sendable {
    func fetchReflections(userId: UUID, habitId: UUID, limit: Int) async throws -> [HabitReflectionSummary]
    func fetchReflectionDetail(userId: UUID, reflectionId: UUID) async throws -> HabitReflectionDetail
    func createReflection(_ request: HabitReflectionCreateRequest) async throws -> HabitReflectionSummary
    func deleteReflection(userId: UUID, reflectionId: UUID) async throws
}
