//
//  HabitOccurrence.swift
//  TunnelVision
//
//  Domain model representing a single occurrence of a habit on a specific day.
//  Maps from PublicSchema.HabitOccurrencesSelect + HabitProgressSelect via HabitOccurrenceMapper.
//

import Foundation

public struct HabitOccurrence: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public let habitId: UUID
    public let dayKey: String // yyyy-MM-dd in habit's timezone
    public let startAt: Date?
    public let endAt: Date?
    public let updatedAt: Date

    // Progress data (joined from habit_progress)
    public let progress: ProgressData?

    public init(
        id: UUID,
        habitId: UUID,
        dayKey: String,
        startAt: Date?,
        endAt: Date?,
        updatedAt: Date,
        progress: ProgressData?
    ) {
        self.id = id
        self.habitId = habitId
        self.dayKey = dayKey
        self.startAt = startAt
        self.endAt = endAt
        self.updatedAt = updatedAt
        self.progress = progress
    }
}

// MARK: - Nested Types

public extension HabitOccurrence {

    struct ProgressData: Codable, Equatable, Sendable {
        public let id: UUID
        public let value: Double
        public let unit: ProgressUnit
        public let completed: Bool
        public let completedAt: Date?
        public let isSkipped: Bool
        public let updatedAt: Date

        public init(
            id: UUID,
            value: Double,
            unit: ProgressUnit,
            completed: Bool,
            completedAt: Date?,
            isSkipped: Bool,
            updatedAt: Date
        ) {
            self.id = id
            self.value = value
            self.unit = unit
            self.completed = completed
            self.completedAt = completedAt
            self.isSkipped = isSkipped
            self.updatedAt = updatedAt
        }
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

public typealias ProgressUnit = PublicSchema.ProgressUnit
