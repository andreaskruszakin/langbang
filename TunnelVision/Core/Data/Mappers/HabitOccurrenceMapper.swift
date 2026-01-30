//
//  HabitOccurrenceMapper.swift
//  TunnelVision
//
//  Translates PublicSchema habit occurrence DTOs → HabitOccurrence domain model.
//  No business logic—faithful translation only.
//

import Foundation

enum HabitOccurrenceMapper {
    /// Maps occurrence DTO to domain model.
    /// - Parameters:
    ///   - occurrence: The occurrence row
    ///   - progress: Optional progress data (joined from habit_progress)
    static func toDomain(
        _ occurrence: PublicSchema.HabitOccurrencesSelect,
        progress: PublicSchema.HabitProgressSelect? = nil
    ) -> HabitOccurrence {
        let progressData: HabitOccurrence.ProgressData? = progress.map { p in
            HabitOccurrence.ProgressData(
                id: p.id,
                value: NSDecimalNumber(decimal: p.value).doubleValue,
                unit: ProgressUnit(rawValue: p.unit.rawValue) ?? .reps,
                completed: p.completed,
                completedAt: p.completedAt.flatMap { $0.iso8601ToDateOrNow() },
                isSkipped: p.isSkipped,
                updatedAt: p.updatedAt.iso8601ToDateOrNow()
            )
        }

        return HabitOccurrence(
            id: occurrence.id,
            habitId: occurrence.habitId,
            dayKey: occurrence.dayKey,
            startAt: occurrence.startAt.flatMap { $0.iso8601ToDateOrNow() },
            endAt: occurrence.endAt.flatMap { $0.iso8601ToDateOrNow() },
            updatedAt: occurrence.updatedAt.iso8601ToDateOrNow(),
            progress: progressData
        )
    }

    /// Maps view row to domain model (occurrence + progress in one row).
    static func toDomain(_ row: HabitOccurrenceProgressRow) -> HabitOccurrence {
        let progress: HabitOccurrence.ProgressData?
        if let progressId = row.progressId,
           let value = row.value,
           let unitRaw = row.unit,
           let completed = row.completed,
           let isSkipped = row.isSkipped,
           let progressUpdatedAt = row.progressUpdatedAt?.iso8601ToDateOrNow() {
            let unit = ProgressUnit(rawValue: unitRaw) ?? .reps
            progress = HabitOccurrence.ProgressData(
                id: progressId,
                value: NSDecimalNumber(decimal: value).doubleValue,
                unit: unit,
                completed: completed,
                completedAt: row.completedAt?.iso8601ToDateOrNow(),
                isSkipped: isSkipped,
                updatedAt: progressUpdatedAt
            )
        } else {
            progress = nil
        }

        return HabitOccurrence(
            id: row.id,
            habitId: row.habitId,
            dayKey: row.dayKey,
            startAt: row.startAt?.iso8601ToDateOrNow(),
            endAt: row.endAt?.iso8601ToDateOrNow(),
            updatedAt: row.updatedAt.iso8601ToDateOrNow(),
            progress: progress
        )
    }
}
