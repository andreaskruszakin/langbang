import Foundation

final class ShieldRepositoryImpl: ShieldRepository {
    private let store = ShieldContextStore.shared
    
    func setActiveHabit(id: UUID?, name: String?, emoji: String?) {
        store.setActiveHabit(id: id, name: name, emoji: emoji)
    }
    
    func setActiveHabit(_ name: String?, emoji: String?) {
        store.setActiveHabit(name, emoji: emoji)
    }
    
    func setActiveVision(_ name: String?) {
        store.setActiveVision(name)
    }
    
    func clearContext() {
        store.clearContext()
    }
    
    var activeHabitId: UUID? {
        store.activeHabitId
    }
    
    var activeHabitName: String? {
        store.activeHabitName
    }
    
    var activeHabitEmoji: String? {
        store.activeHabitEmoji
    }
    
    var activeVisionName: String? {
        store.activeVisionName
    }

    // MARK: - Break State

    private func startKey(_ id: UUID) -> String { "habitBreak_\(id.uuidString)" }
    private func endKey(_ id: UUID) -> String { "habitBreakEnd_\(id.uuidString)" }
    private func minutesKey(_ id: UUID) -> String { "habitBreakMinutes_\(id.uuidString)" }

    func setBreakState(habitId: UUID, startTime: Date?, endTime: Date?, durationMinutes: Int) {
        let defaults = UserDefaults.standard
        let appGroup = UserDefaults(suiteName: ShieldContextStore.appGroupId)
        
        let sKey = startKey(habitId)
        let eKey = endKey(habitId)
        let mKey = minutesKey(habitId)
        
        func set(_ value: Any?, forKey key: String) {
            defaults.set(value, forKey: key)
            appGroup?.set(value, forKey: key)
        }
        
        set(startTime?.timeIntervalSince1970, forKey: sKey)
        set(endTime?.timeIntervalSince1970, forKey: eKey)
        set(durationMinutes, forKey: mKey)
    }
    
    func removeBreakState(habitId: UUID) {
        let defaults = UserDefaults.standard
        let appGroup = UserDefaults(suiteName: ShieldContextStore.appGroupId)
        
        let sKey = startKey(habitId)
        let eKey = endKey(habitId)
        let mKey = minutesKey(habitId)
        
        defaults.removeObject(forKey: sKey)
        defaults.removeObject(forKey: eKey)
        defaults.removeObject(forKey: mKey)
        
        appGroup?.removeObject(forKey: sKey)
        appGroup?.removeObject(forKey: eKey)
        appGroup?.removeObject(forKey: mKey)
    }
    
    func getBreakState(habitId: UUID) -> (startTime: Date?, endTime: Date?, durationMinutes: Int)? {
        let defaults = UserDefaults.standard
        let sKey = startKey(habitId)
        
        guard let timestamp = defaults.object(forKey: sKey) as? TimeInterval else {
            return nil
        }
        
        let startTime = Date(timeIntervalSince1970: timestamp)
        let eKey = endKey(habitId)
        let mKey = minutesKey(habitId)
        
        let endTime: Date? = {
            if let endTimestamp = defaults.object(forKey: eKey) as? TimeInterval {
                return Date(timeIntervalSince1970: endTimestamp)
            }
            return nil
        }()
        
        let durationMinutes = defaults.integer(forKey: mKey)
        
        return (startTime, endTime, durationMinutes)
    }

    // MARK: - Reset State

    private let resetKeyPrefix = "habit.reset."

    func markAsReset(habitId: UUID, dayKey: String) {
        let key = "\(resetKeyPrefix)\(habitId.uuidString).\(dayKey)"
        UserDefaults.standard.set(true, forKey: key)
    }
    
    func clearReset(habitId: UUID, dayKey: String) {
        let key = "\(resetKeyPrefix)\(habitId.uuidString).\(dayKey)"
        UserDefaults.standard.removeObject(forKey: key)
    }
    
    func wasResetToday(habitId: UUID, dayKey: String) -> Bool {
        let key = "\(resetKeyPrefix)\(habitId.uuidString).\(dayKey)"
        return UserDefaults.standard.bool(forKey: key)
    }
    
    func clearAllResets(for habitId: UUID) {
        let prefix = "\(resetKeyPrefix)\(habitId.uuidString)"
        let defaults = UserDefaults.standard
        let keys = defaults.dictionaryRepresentation().keys.filter { $0.hasPrefix(prefix) }
        for key in keys {
            defaults.removeObject(forKey: key)
        }
    }
}
