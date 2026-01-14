//
//  FriendMapper.swift
//  TunnelVision
//
//  Translates PublicSchema.FriendsSelect → Friend domain model.
//  No business logic—faithful translation only.
//

import Foundation

enum FriendMapper {

    private static let iso8601Formatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()

    private static let iso8601FallbackFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }()

    static func toDomain(_ dto: PublicSchema.FriendsSelect) -> Friend {
        Friend(
            id: dto.id,
            requesterId: dto.requesterId,
            addresseeId: dto.addresseeId,
            status: dto.status,
            createdAt: dto.createdAt.flatMap { parseDate($0) } ?? Date()
        )
    }

    private static func parseDate(_ dateString: String) -> Date {
        iso8601Formatter.date(from: dateString)
            ?? iso8601FallbackFormatter.date(from: dateString)
            ?? Date()
    }
}
