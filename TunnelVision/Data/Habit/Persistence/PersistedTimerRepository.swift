import Foundation

/// Keeps `synchronize()`: the device activity monitor reads `activeTimers` right after a write.
public final class PersistedTimerRepository: PersistedTimerRepositoryProtocol {
    private static let appGroupId = "group.com.davidpukha.TunnelVision"
    private static let activeTimersKey = "activeTimers"
    
    private let defaults: UserDefaults?
    
    public init() {
        defaults = UserDefaults(suiteName: Self.appGroupId)
    }
    
    public func save(_ timer: PersistedTimer) {
        var timers = getActiveTimers()
        timers.removeAll { $0.habitId == timer.habitId }
        timers.append(timer)
        
        if let data = try? JSONEncoder().encode(timers) {
            defaults?.set(data, forKey: Self.activeTimersKey)
            defaults?.synchronize()
        }
    }
    
    public func remove(habitId: UUID) {
        var timers = getActiveTimers()
        let habitIdString = habitId.uuidString.lowercased()
        timers.removeAll { $0.habitId.lowercased() == habitIdString }
        
        if let data = try? JSONEncoder().encode(timers) {
            defaults?.set(data, forKey: Self.activeTimersKey)
            defaults?.synchronize()
        }
    }
    
    public func getActiveTimers() -> [PersistedTimer] {
        guard let data = defaults?.data(forKey: Self.activeTimersKey) else {
            return []
        }
        
        do {
            return try JSONDecoder().decode([PersistedTimer].self, from: data)
        } catch {
            return []
        }
    }
    
    public func getValidActiveTimers() -> [PersistedTimer] {
        let now = Date.now
        return getActiveTimers().filter { timer in
            let endAt = timer.startAt.addingTimeInterval(TimeInterval(timer.durationSeconds))
            return endAt > now
        }
    }
    
    public func clearAll() {
        defaults?.removeObject(forKey: Self.activeTimersKey)
        defaults?.synchronize()
    }
}
