//
//  FriendMapper.swift
//  TunnelVision
//
//  Translates PublicSchema.FriendsSelect → Friend domain model.
//  No business logic—faithful translation only.
//

import Foundation

enum FriendMapper {
    static func toDomain(_ dto: PublicSchema.FriendsSelect) -> Friend {
        Friend(
            id: dto.id,
            requesterId: dto.requesterId,
            addresseeId: dto.addresseeId,
            status: FriendStatus(rawValue: dto.status.rawValue) ?? .pending,
            createdAt: dto.createdAt.flatMap { $0.iso8601ToDateOrNow() } ?? Date.now
        )
    }
}
