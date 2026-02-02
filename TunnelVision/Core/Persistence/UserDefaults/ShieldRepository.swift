import Foundation

public protocol ShieldRepository: AnyObject, Sendable {
    func setActiveHabit(id: UUID?, name: String?, emoji: String?)
    func setActiveHabit(_ name: String?, emoji: String?)
    func setActiveVision(_ name: String?)
    func clearContext()
    
    var activeHabitId: UUID? { get }
    var activeHabitName: String? { get }
    var activeHabitEmoji: String? { get }
    var activeVisionName: String? { get }

    // MARK: - Break State
    
    func setBreakState(habitId: UUID, startTime: Date?, endTime: Date?, durationMinutes: Int)
    func removeBreakState(habitId: UUID)
    func getBreakState(habitId: UUID) -> (startTime: Date?, endTime: Date?, durationMinutes: Int)?

    // MARK: - Reset State
    
    func markAsReset(habitId: UUID, dayKey: String)
    func clearReset(habitId: UUID, dayKey: String)
    func wasResetToday(habitId: UUID, dayKey: String) -> Bool
    func clearAllResets(for habitId: UUID)
}

public final class ShieldRepositoryImpl: ShieldRepository {
    private static let appGroupId = "group.com.davidpukha.TunnelVision"
    private static let activeHabitIdKey = "activeHabitId"
    private static let activeHabitNameKey = "activeHabitName"
    private static let activeHabitEmojiKey = "activeHabitEmoji"
    private static let activeVisionKey = "activeVisionName"
    private static let activeTimersKey = "activeTimers"
    
    private nonisolated(unsafe) let defaults: UserDefaults?
    
    public init() {
        defaults = UserDefaults(suiteName: Self.appGroupId)
    }
    
    public func setActiveHabit(id: UUID?, name: String?, emoji: String?) {
        defaults?.set(id?.uuidString, forKey: Self.activeHabitIdKey)
        defaults?.set(name, forKey: Self.activeHabitNameKey)
        defaults?.set(emoji, forKey: Self.activeHabitEmojiKey)
        defaults?.synchronize()
    }
    
    public func setActiveHabit(_ name: String?, emoji: String?) {
        defaults?.set(name, forKey: Self.activeHabitNameKey)
        defaults?.set(emoji, forKey: Self.activeHabitEmojiKey)
        defaults?.synchronize()
    }
    
    public func setActiveVision(_ name: String?) {
        defaults?.set(name, forKey: Self.activeVisionKey)
        defaults?.synchronize()
    }
    
    public func clearContext() {
        defaults?.removeObject(forKey: Self.activeHabitIdKey)
        defaults?.removeObject(forKey: Self.activeHabitNameKey)
        defaults?.removeObject(forKey: Self.activeHabitEmojiKey)
        defaults?.removeObject(forKey: Self.activeVisionKey)
        defaults?.synchronize()
    }
    
    public var activeHabitId: UUID? {
        guard let idString = defaults?.string(forKey: Self.activeHabitIdKey) else { return nil }
        return UUID(uuidString: idString)
    }
    
    public var activeHabitName: String? {
        defaults?.string(forKey: Self.activeHabitNameKey)
    }
    
    public var activeHabitEmoji: String? {
        defaults?.string(forKey: Self.activeHabitEmojiKey)
    }
    
    public var activeVisionName: String? {
        defaults?.string(forKey: Self.activeVisionKey)
    }

    // MARK: - Break State

    private func startKey(_ id: UUID) -> String { "habitBreak_\(id.uuidString)" }
    private func endKey(_ id: UUID) -> String { "habitBreakEnd_\(id.uuidString)" }
    private func minutesKey(_ id: UUID) -> String { "habitBreakMinutes_\(id.uuidString)" }

    public func setBreakState(habitId: UUID, startTime: Date?, endTime: Date?, durationMinutes: Int) {
        let stores = breakStores()
        
        let sKey = startKey(habitId)
        let eKey = endKey(habitId)
        let mKey = minutesKey(habitId)
        
        func set(_ value: Any?, forKey key: String) {
            for store in stores {
                store.set(value, forKey: key)
            }
        }
        
        set(startTime?.timeIntervalSince1970, forKey: sKey)
        set(endTime?.timeIntervalSince1970, forKey: eKey)
        set(durationMinutes, forKey: mKey)
    }
    
    public func removeBreakState(habitId: UUID) {
        let stores = breakStores()
        
        let sKey = startKey(habitId)
        let eKey = endKey(habitId)
        let mKey = minutesKey(habitId)
        
        for store in stores {
            store.removeObject(forKey: sKey)
            store.removeObject(forKey: eKey)
            store.removeObject(forKey: mKey)
        }
    }
    
    public func getBreakState(habitId: UUID) -> (startTime: Date?, endTime: Date?, durationMinutes: Int)? {
        for store in breakStores(preferAppGroup: true) {
            if let state = readBreakState(habitId: habitId, from: store) {
                return state
            }
        }
        return nil
    }

    private func breakStores(preferAppGroup: Bool = false) -> [UserDefaults] {
        var stores: [UserDefaults] = []
        let appGroup = UserDefaults(suiteName: Self.appGroupId)
        if preferAppGroup {
            if let appGroup { stores.append(appGroup) }
            stores.append(.standard)
        } else {
            stores.append(.standard)
            if let appGroup { stores.append(appGroup) }
        }
        return stores
    }

    private func readBreakState(
        habitId: UUID,
        from store: UserDefaults
    ) -> (startTime: Date?, endTime: Date?, durationMinutes: Int)? {
        let sKey = startKey(habitId)
        guard let timestamp = store.object(forKey: sKey) as? TimeInterval else {
            return nil
        }
        
        let startTime = Date(timeIntervalSince1970: timestamp)
        let eKey = endKey(habitId)
        let mKey = minutesKey(habitId)
        
        let endTime: Date? = {
            if let endTimestamp = store.object(forKey: eKey) as? TimeInterval {
                return Date(timeIntervalSince1970: endTimestamp)
            }
            return nil
        }()
        
        let durationMinutes = store.integer(forKey: mKey)
        
        return (startTime, endTime, durationMinutes)
    }

    // MARK: - Reset State

    private let resetKeyPrefix = "habit.reset."

    public func markAsReset(habitId: UUID, dayKey: String) {
        let key = "\(resetKeyPrefix)\(habitId.uuidString).\(dayKey)"
        UserDefaults.standard.set(true, forKey: key)
    }
    
    public func clearReset(habitId: UUID, dayKey: String) {
        let key = "\(resetKeyPrefix)\(habitId.uuidString).\(dayKey)"
        UserDefaults.standard.removeObject(forKey: key)
    }
    
    public func wasResetToday(habitId: UUID, dayKey: String) -> Bool {
        let key = "\(resetKeyPrefix)\(habitId.uuidString).\(dayKey)"
        return UserDefaults.standard.bool(forKey: key)
    }
    
    public func clearAllResets(for habitId: UUID) {
        let prefix = "\(resetKeyPrefix)\(habitId.uuidString)"
        let defaults = UserDefaults.standard
        let keys = defaults.dictionaryRepresentation().keys.filter { $0.hasPrefix(prefix) }
        for key in keys {
            defaults.removeObject(forKey: key)
        }
    }
}
