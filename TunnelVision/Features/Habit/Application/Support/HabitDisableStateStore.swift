import Foundation

// MARK: - HabitDisableStateStore

/// Stores per-habit disable windows (day-key based).
/// This is a local-only feature used to hide habits for a period.
enum HabitDisableStateStore {
    private static let keyPrefix = "habitDisableUntil_"
    private static let indefiniteDayKey = "9999-12-31"
    
    static func disable(habitId: UUID, untilDayKey: String) {
        guard DayKeyUtils.isValid(untilDayKey) else { return }
        UserDefaults.standard.set(untilDayKey, forKey: key(habitId))
    }
    
    static func disableIndefinitely(habitId: UUID) {
        UserDefaults.standard.set(indefiniteDayKey, forKey: key(habitId))
    }
    
    static func clear(habitId: UUID) {
        UserDefaults.standard.removeObject(forKey: key(habitId))
    }
    
    static func isDisabled(habitId: UUID, dayKey: String) -> Bool {
        guard DayKeyUtils.isValid(dayKey),
              let stored = UserDefaults.standard.string(forKey: key(habitId)) else {
            return false
        }
        
        guard DayKeyUtils.isValid(stored) else {
            clear(habitId: habitId)
            return false
        }
        
        if stored.compare(dayKey) == .orderedAscending {
            clear(habitId: habitId)
            return false
        }
        
        return true
    }

    static func disabledUntilDayKey(habitId: UUID, dayKey: String) -> String? {
        guard DayKeyUtils.isValid(dayKey),
              let stored = UserDefaults.standard.string(forKey: key(habitId)) else {
            return nil
        }

        guard DayKeyUtils.isValid(stored) else {
            clear(habitId: habitId)
            return nil
        }

        if stored.compare(dayKey) == .orderedAscending {
            clear(habitId: habitId)
            return nil
        }

        return stored
    }

    static func isIndefiniteDayKey(_ dayKey: String) -> Bool {
        dayKey == indefiniteDayKey
    }
    
    private static func key(_ habitId: UUID) -> String {
        "\(keyPrefix)\(habitId.uuidString)"
    }
}
