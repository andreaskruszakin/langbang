//
//  HabitOccurrenceMapper.swift
//  TunnelVision
//
//  Translates PublicSchema habit occurrence DTOs → HabitOccurrence domain model.
//  No business logic—faithful translation only.
//

import Foundation

enum HabitOccurrenceMapper {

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
                unit: p.unit,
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

    // MARK: - Private Helpers

    private static func parseDate(_ dateString: String) -> Date {
        iso8601Formatter.date(from: dateString)
            ?? iso8601FallbackFormatter.date(from: dateString)
            ?? Date()
    }
}
