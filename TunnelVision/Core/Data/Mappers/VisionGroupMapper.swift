//
//  VisionGroupMapper.swift
//  TunnelVision
//
//  Translates PublicSchema.VisionGroupsSelect → VisionGroup domain model.
//  No business logic—faithful translation only.
//

import Foundation

enum VisionGroupMapper {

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

    static func toDomain(_ dto: PublicSchema.VisionGroupsSelect) -> VisionGroup {
        VisionGroup(
            id: dto.id,
            userId: dto.userId,
            name: dto.name,
            emoji: dto.emoji,
            createdAt: parseDate(dto.createdAt)
        )
    }

    private static func parseDate(_ dateString: String) -> Date {
        iso8601Formatter.date(from: dateString)
            ?? iso8601FallbackFormatter.date(from: dateString)
            ?? Date()
    }
}
