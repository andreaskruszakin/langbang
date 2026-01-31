import Foundation

/// Data structure for persisted timer state (for cold launch recovery)
public struct PersistedTimer: Codable {
    public let habitId: String
    public let habitName: String
    public let habitEmoji: String
    public let startAt: Date
    public let durationSeconds: Int
    public let appTokens: [String]
    public let categoryTokens: [String]

    public init(
        habitId: String,
        habitName: String,
        habitEmoji: String,
        startAt: Date,
        durationSeconds: Int,
        appTokens: [String] = [],
        categoryTokens: [String] = []
    ) {
        self.habitId = habitId
        self.habitName = habitName
        self.habitEmoji = habitEmoji
        self.startAt = startAt
        self.durationSeconds = durationSeconds
        self.appTokens = appTokens
        self.categoryTokens = categoryTokens
    }
}

public protocol PersistedTimerRepository: AnyObject {
    func save(_ timer: PersistedTimer)
    func remove(habitId: UUID)
    func getActiveTimers() -> [PersistedTimer]
    func getValidActiveTimers() -> [PersistedTimer]
    func clearAll()
}

public final class PersistedTimerRepositoryImpl: PersistedTimerRepository {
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
        let now = Date()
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