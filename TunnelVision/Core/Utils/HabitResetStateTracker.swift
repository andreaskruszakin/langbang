import Foundation

// MARK: - HabitResetStateTracker

/// Tracks whether a scheduled habit was reset/undone for a given day.
/// When reset, the habit should behave like a timer on the next start,
/// ignoring the original schedule window and using full planned duration.
/// Moved to Core/Utils and refactored to use ShieldRepository.
public struct HabitResetStateTracker {
    private let shieldRepository: ShieldRepository
    
    public init(shieldRepository: ShieldRepository) {
        self.shieldRepository = shieldRepository
    }
    
    // MARK: - Public API
    
    /// Mark a habit as reset for the given day
    public func markAsReset(habitId: UUID, dayKey: String) {
        shieldRepository.markAsReset(habitId: habitId, dayKey: dayKey)
    }
    
    /// Clear the reset mark (called when user manually starts the habit)
    public func clearReset(habitId: UUID, dayKey: String) {
        shieldRepository.clearReset(habitId: habitId, dayKey: dayKey)
    }
    
    /// Check if the habit was reset/undone for this day
    public func wasResetToday(habitId: UUID, dayKey: String) -> Bool {
        shieldRepository.wasResetToday(habitId: habitId, dayKey: dayKey)
    }
    
    /// Clear all reset marks for a habit (e.g., when habit is deleted)
    public func clearAll(for habitId: UUID) {
        shieldRepository.clearAllResets(for: habitId)
    }
}