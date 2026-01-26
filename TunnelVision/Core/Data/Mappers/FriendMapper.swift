//
//  FriendMapper.swift
//  TunnelVision
//
//  Translates PublicSchema.FriendsSelect → Friend domain model.
//  No business logic—faithful translation only.
//

import Foundation

enum FriendMapper {
    // Uses centralized AppDateFormatters from Core/Utils/DateFormatters.swift

    static func toDomain(_ dto: PublicSchema.FriendsSelect) -> Friend {
        Friend(
            id: dto.id,
            requesterId: dto.requesterId,
            addresseeId: dto.addresseeId,
            status: SupabaseEnumMapper.toDomain(dto.status),
            createdAt: dto.createdAt.flatMap { parseDate($0) } ?? Date()
        )
    }

    private static func parseDate(_ dateString: String) -> Date {
        dateString.iso8601ToDate() ?? Date()
    }
}
