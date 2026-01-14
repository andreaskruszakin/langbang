//
//  HabitOccurrence.swift
//  TunnelVision
//
//  Domain model representing a single occurrence of a habit on a specific day.
//  Maps from PublicSchema.HabitOccurrencesSelect + HabitProgressSelect via HabitOccurrenceMapper.
//

import Foundation

struct HabitOccurrence: Identifiable, Codable, Equatable, Sendable {
    let id: UUID
    let habitId: UUID
    let dayKey: String // yyyy-MM-dd in habit's timezone
    let startAt: Date?
    let endAt: Date?
    let updatedAt: Date

    // Progress data (joined from habit_progress)
    let progress: ProgressData?
}

// MARK: - Nested Types

extension HabitOccurrence {

    struct ProgressData: Codable, Equatable, Sendable {
        let id: UUID
        let value: Double
        let unit: ProgressUnit
        let completed: Bool
        let completedAt: Date?
        let isSkipped: Bool
        let updatedAt: Date
    }

    /// Convenience: is this occurrence completed or skipped?
    var isDone: Bool {
        progress?.completed == true || progress?.isSkipped == true
    }

    /// Convenience: progress as a fraction (0.0 - 1.0) for track habits
    func progressFraction(goal: Int) -> Double {
        guard let p = progress, goal > 0 else { return 0 }
        return min(p.value / Double(goal), 1.0)
    }
}

// MARK: - ProgressUnit (reused from PublicSchema)

typealias ProgressUnit = PublicSchema.ProgressUnit
