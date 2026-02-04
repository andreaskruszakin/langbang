//
//  VisionGroupMapper.swift
//  TunnelVision
//
//  Translates PublicSchema.VisionGroupsSelect → VisionGroup domain model.
//  No business logic—faithful translation only.
//

import Foundation

enum VisionGroupMapper {
    static func toDomain(_ dto: PublicSchema.VisionGroupsSelect) -> VisionGroup {
        VisionGroup(
            id: dto.id,
            userId: dto.userId,
            name: dto.name,
            emoji: dto.emoji,
            colorHex: dto.colorHex,
            createdAt: dto.createdAt.iso8601ToDateOrNow()
        )
    }
}
