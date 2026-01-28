//
//  HabitOccurrenceMapper.swift
//  TunnelVision
//
//  Translates PublicSchema habit occurrence DTOs → HabitOccurrence domain model.
//  No business logic—faithful translation only.
//

import Foundation

enum HabitOccurrenceMapper {
    // Uses centralized AppFormatters from Core/Utils/DateFormatters.swift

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
                unit: SupabaseEnumMapper.toDomain(p.unit),
                completed: p.completed,
                completedAt: p.completedAt.flatMap { parseDate($0) },
                isSkipped: p.isSkipped,
                updatedAt: parseDate(p.updatedAt)
            )
        }

        return HabitOccurrence(
            id: occurrence.id,
            habitId: occurrence.habitId,
            dayKey: occurrence.dayKey,
            startAt: occurrence.startAt.flatMap { parseDate($0) },
            endAt: occurrence.endAt.flatMap { parseDate($0) },
            updatedAt: parseDate(occurrence.updatedAt),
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
           let progressUpdatedAt = row.progressUpdatedAt.flatMap(parseDate) {
            let unit = ProgressUnit(rawValue: unitRaw) ?? .reps
            progress = HabitOccurrence.ProgressData(
                id: progressId,
                value: NSDecimalNumber(decimal: value).doubleValue,
                unit: unit,
                completed: completed,
                completedAt: row.completedAt.flatMap(parseDate),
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
            startAt: row.startAt.flatMap(parseDate),
            endAt: row.endAt.flatMap(parseDate),
            updatedAt: parseDate(row.updatedAt),
            progress: progress
        )
    }

    // MARK: - Private Helpers

    private static func parseDate(_ dateString: String) -> Date {
        dateString.iso8601ToDate() ?? Date()
    }
}
