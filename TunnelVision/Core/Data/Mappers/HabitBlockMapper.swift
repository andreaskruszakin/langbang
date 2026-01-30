//
//  HabitBlockMapper.swift
//  TunnelVision
//
//  Translates PublicSchema habit block DTOs → HabitBlock domain model.
//

import Foundation

enum HabitBlockMapper {
    static func toDomain(_ dto: PublicSchema.HabitBlocksSelect) -> HabitBlock {
        HabitBlock(
            id: dto.id,
            habitId: dto.habitId,
            itemType: dto.itemType,
            identifiers: AnyJSONMapper.toStringArray(dto.identifiers),
            active: dto.active
        )
    }

    static func toDomain(_ row: HabitBlockRow) -> HabitBlock {
        HabitBlock(
            id: row.id,
            habitId: row.habitId,
            itemType: row.itemType,
            identifiers: AnyJSONMapper.toStringArray(row.identifiers),
            active: row.active
        )
    }
}
