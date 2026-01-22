//
//  VisionGroupMapper.swift
//  TunnelVision
//
//  Translates PublicSchema.VisionGroupsSelect → VisionGroup domain model.
//  No business logic—faithful translation only.
//

import Foundation

enum VisionGroupMapper {
    // Uses centralized AppDateFormatters from Core/Utils/DateFormatters.swift

    static func toDomain(_ dto: PublicSchema.VisionGroupsSelect) -> VisionGroup {
        VisionGroup(
            id: dto.id,
            userId: dto.userId,
            name: dto.name,
            emoji: dto.emoji,
            createdAt: dto.createdAt.iso8601ToDate() ?? Date()
        )
    }
}
