//
//  VisionGroupRepositoryProtocol.swift
//  TunnelVision
//
//  Domain interface defining vision group data operations.
//  Implemented by SupabaseVisionGroupRepository in the Data layer.
//

import Foundation

protocol VisionGroupRepositoryProtocol {
    func fetchVisionGroup(id: UUID) async throws -> VisionGroup
    func fetchVisionGroups(userId: UUID) async throws -> [VisionGroup]
    func createVisionGroup(_ group: VisionGroup) async throws -> VisionGroup
    func updateVisionGroup(_ group: VisionGroup) async throws -> VisionGroup
    func deleteVisionGroup(id: UUID) async throws
}
