import Foundation

public protocol VisionServiceProtocol: DefaultVisionProviding, OnboardingVisionProviding, VisionManaging {
    func listMine() async throws -> [VisionGroup]
    func listMine(limit: Int) async throws -> [VisionGroup]
    func listVisionGroupMetas(userId: UUID) async throws -> [VisionGroupMeta]
    func countHabits(in visionId: UUID) async throws -> Int
    func create(name: String, emoji: String?, colorHex: String?) async throws -> VisionGroup
    func rename(id: UUID, name: String, emoji: String?, colorHex: String?) async throws -> VisionGroup
    func clearCache() async
    func fetchLastUsedVision() async throws -> VisionGroup
    func fetchMostRecentVision(excluding excludingId: UUID) async throws -> VisionGroup
}
