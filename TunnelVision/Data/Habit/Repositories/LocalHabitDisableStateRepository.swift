import Foundation
 // Assuming it's needed if in a different module, but here it's likely just available.

/// Implementation of HabitDisableStateProtocol using UserDefaults.
public final class LocalHabitDisableStateRepository: HabitDisableStateProtocol, @unchecked Sendable {
    private let userDefaults: UserDefaults
    private let keyPrefix = "habitDisableUntil_"
    private let indefiniteDayKey = "9999-12-31"
    
    public init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
    }
    
    public func disable(habitId: UUID, untilDayKey: String) {
        guard DayKeyUtils.isValid(untilDayKey) else { return }
        userDefaults.set(untilDayKey, forKey: key(habitId))
    }
    
    public func disableIndefinitely(habitId: UUID) {
        userDefaults.set(indefiniteDayKey, forKey: key(habitId))
    }
    
    public func clear(habitId: UUID) {
        userDefaults.removeObject(forKey: key(habitId))
    }
    
    public func isDisabled(habitId: UUID, dayKey: String) -> Bool {
        guard DayKeyUtils.isValid(dayKey),
              let stored = userDefaults.string(forKey: key(habitId)) else {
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

    public func disabledUntilDayKey(habitId: UUID, dayKey: String) -> String? {
        guard DayKeyUtils.isValid(dayKey),
              let stored = userDefaults.string(forKey: key(habitId)) else {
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

    public func isIndefiniteDayKey(_ dayKey: String) -> Bool {
        dayKey == indefiniteDayKey
    }
    
    private func key(_ habitId: UUID) -> String {
        "\(keyPrefix)\(habitId.uuidString)"
    }
}
