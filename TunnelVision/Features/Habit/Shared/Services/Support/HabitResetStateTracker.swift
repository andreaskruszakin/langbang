import Foundation

// MARK: - HabitResetStateTracker

/// Tracks whether a scheduled habit was reset/undone for a given day.
/// When reset, the habit should behave like a timer on the next start,
/// ignoring the original schedule window and using full planned duration.
enum HabitResetStateTracker {
    
    private static let userDefaults = UserDefaults.standard
    private static let keyPrefix = "habit.reset."
    
    // MARK: - Public API
    
    /// Mark a habit as reset for the given day
    static func markAsReset(habitId: UUID, dayKey: String) {
        let key = makeKey(habitId: habitId, dayKey: dayKey)
        userDefaults.set(true, forKey: key)
        #if DEBUG
        print("🔄 [ResetTracker] Marked as reset: \(habitId) on \(dayKey)")
        #endif
    }
    
    /// Clear the reset mark (called when user manually starts the habit)
    /// After starting, we don't clear immediately - the habit remains in "timer mode"
    /// until the day ends or the habit is completed
    static func clearReset(habitId: UUID, dayKey: String) {
        let key = makeKey(habitId: habitId, dayKey: dayKey)
        userDefaults.removeObject(forKey: key)
        #if DEBUG
        print("✅ [ResetTracker] Cleared reset mark: \(habitId) on \(dayKey)")
        #endif
    }
    
    /// Check if the habit was reset/undone for this day
    /// If true, the habit should use timer mode instead of schedule mode
    static func wasResetToday(habitId: UUID, dayKey: String) -> Bool {
        let key = makeKey(habitId: habitId, dayKey: dayKey)
        return userDefaults.bool(forKey: key)
    }
    
    /// Clear all reset marks for a habit (e.g., when habit is deleted)
    static func clearAll(for habitId: UUID) {
        let prefix = "\(keyPrefix)\(habitId.uuidString)"
        let keys = userDefaults.dictionaryRepresentation().keys.filter { $0.hasPrefix(prefix) }
        for key in keys {
            userDefaults.removeObject(forKey: key)
        }
    }
    
    // MARK: - Private
    
    private static func makeKey(habitId: UUID, dayKey: String) -> String {
        "\(keyPrefix)\(habitId.uuidString).\(dayKey)"
    }
}
