//
//  HabitBlockMapper.swift
//  TunnelVision
//
//  Translates PublicSchema habit block DTOs → HabitBlock domain model.
//

import Foundation

enum HabitBlockMapper {
    static func toDomain(_ dto: PublicSchema.HabitBlocksSelect) -> HabitBlock {
        let identifiers: [String] = {
            switch dto.identifiers.value {
            case let array as [String]:
                return array
            case let string as String:
                return [string]
            case let array as [Any]:
                return array.compactMap { $0 as? String }
            default:
                return []
            }
        }()

        return HabitBlock(
            id: dto.id,
            habitId: dto.habitId,
            itemType: dto.itemType,
            identifiers: identifiers,
            active: dto.active
        )
    }

    static func toDomain(_ row: HabitBlockRow) -> HabitBlock {
        let identifiers: [String] = {
            switch row.identifiers.value {
            case let array as [String]:
                return array
            case let string as String:
                return [string]
            case let array as [Any]:
                return array.compactMap { $0 as? String }
            default:
                return []
            }
        }()

        return HabitBlock(
            id: row.id,
            habitId: row.habitId,
            itemType: row.itemType,
            identifiers: identifiers,
            active: row.active
        )
    }
}
