import Foundation

/// Stores context about the active blocking session for the Shield extension to read.
/// Uses App Group UserDefaults for cross-process communication.
final class ShieldContextStore: @unchecked Sendable {
    static let shared = ShieldContextStore()
    
    // MARK: - Constants
    
    static let appGroupId = "group.com.davidpukha.TunnelVision"
    private static let activeHabitIdKey = "activeHabitId"
    private static let activeHabitNameKey = "activeHabitName"
    private static let activeHabitEmojiKey = "activeHabitEmoji"
    private static let activeVisionKey = "activeVisionName"
    
    // Timer persistence keys (for cold launch recovery)
    private static let activeTimersKey = "activeTimers"
    
    // MARK: - Private Properties
    
    private let defaults: UserDefaults?
    
    private init() {
        defaults = UserDefaults(suiteName: Self.appGroupId)
        #if DEBUG
        if defaults == nil {
            print("⚠️ [ShieldContextStore] Failed to access App Group UserDefaults")
        }
        #endif
    }
    
    // MARK: - Public API
    
    /// Sets the active habit for the shield to display and for deep linking
    func setActiveHabit(id: UUID?, name: String?, emoji: String?) {
        defaults?.set(id?.uuidString, forKey: Self.activeHabitIdKey)
        defaults?.set(name, forKey: Self.activeHabitNameKey)
        defaults?.set(emoji, forKey: Self.activeHabitEmojiKey)
        defaults?.synchronize()
        #if DEBUG
        print("🛡️ [ShieldContextStore] Set active habit: \(emoji ?? "") \(name ?? "nil") (id: \(id?.uuidString ?? "nil"))")
        #endif
    }
    
    /// Sets the active habit name only (legacy support)
    func setActiveHabit(_ name: String?, emoji: String? = nil) {
        defaults?.set(name, forKey: Self.activeHabitNameKey)
        defaults?.set(emoji, forKey: Self.activeHabitEmojiKey)
        defaults?.synchronize()
        #if DEBUG
        print("🛡️ [ShieldContextStore] Set active habit: \(emoji ?? "") \(name ?? "nil")")
        #endif
    }
    
    /// Sets the active vision name for the shield to display
    func setActiveVision(_ name: String?) {
        defaults?.set(name, forKey: Self.activeVisionKey)
        defaults?.synchronize()
        #if DEBUG
        print("🛡️ [ShieldContextStore] Set active vision: \(name ?? "nil")")
        #endif
    }
    
    /// Clears the active session context
    func clearContext() {
        defaults?.removeObject(forKey: Self.activeHabitIdKey)
        defaults?.removeObject(forKey: Self.activeHabitNameKey)
        defaults?.removeObject(forKey: Self.activeHabitEmojiKey)
        defaults?.removeObject(forKey: Self.activeVisionKey)
        defaults?.synchronize()
        #if DEBUG
        print("🛡️ [ShieldContextStore] Cleared shield context")
        #endif
    }
    
    /// Gets the current active habit ID
    var activeHabitId: UUID? {
        guard let idString = defaults?.string(forKey: Self.activeHabitIdKey) else { return nil }
        return UUID(uuidString: idString)
    }
    
    /// Gets the current active habit name
    var activeHabitName: String? {
        defaults?.string(forKey: Self.activeHabitNameKey)
    }
    
    /// Gets the current active habit emoji
    var activeHabitEmoji: String? {
        defaults?.string(forKey: Self.activeHabitEmojiKey)
    }
    
    /// Gets the current active vision name
    var activeVisionName: String? {
        defaults?.string(forKey: Self.activeVisionKey)
    }
    
    // MARK: - Active Timer Persistence (Cold Launch Recovery)
    
    /// Data structure for persisted timer state
    struct PersistedTimer: Codable, Sendable {
        let habitId: String
        let habitName: String
        let habitEmoji: String
        let startAt: Date
        let durationSeconds: Int
        let appTokens: [String]
        let categoryTokens: [String]

        init(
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

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            habitId = try container.decode(String.self, forKey: .habitId)
            habitName = try container.decode(String.self, forKey: .habitName)
            habitEmoji = try container.decode(String.self, forKey: .habitEmoji)
            startAt = try container.decode(Date.self, forKey: .startAt)
            durationSeconds = try container.decode(Int.self, forKey: .durationSeconds)
            appTokens = try container.decodeIfPresent([String].self, forKey: .appTokens) ?? []
            categoryTokens = try container.decodeIfPresent([String].self, forKey: .categoryTokens) ?? []
        }
    }
    
    /// Saves an active timer for cold launch recovery
    func saveActiveTimer(_ timer: PersistedTimer) {
        var timers = getActiveTimers()
        timers.removeAll { $0.habitId == timer.habitId }
        timers.append(timer)
        
        if let data = try? JSONEncoder().encode(timers) {
            defaults?.set(data, forKey: Self.activeTimersKey)
            defaults?.synchronize()
        }
    }
    
    /// Removes an active timer when it completes or is stopped
    func removeActiveTimer(habitId: UUID) {
        var timers = getActiveTimers()
        let habitIdString = habitId.supabaseString
        timers.removeAll { $0.habitId.lowercased() == habitIdString }
        
        if let data = try? JSONEncoder().encode(timers) {
            defaults?.set(data, forKey: Self.activeTimersKey)
            defaults?.synchronize()
            #if DEBUG
            print("🗑️ [ShieldContextStore] Removed active timer: \(habitId)")
            #endif
        }
    }
    
    /// Gets all persisted active timers (for cold launch recovery)
    func getActiveTimers() -> [PersistedTimer] {
        guard let data = defaults?.data(forKey: Self.activeTimersKey) else {
            return []
        }
        
        do {
            return try JSONDecoder().decode([PersistedTimer].self, from: data)
        } catch {
            #if DEBUG
            print("💾 [ShieldContextStore] getActiveTimers decode failed: \(error)")
            #endif
            return []
        }
    }
    
    /// Gets active timers that haven't expired yet
    func getValidActiveTimers() -> [PersistedTimer] {
        let now = Date()
        return getActiveTimers().filter { timer in
            let endAt = timer.startAt.addingTimeInterval(TimeInterval(timer.durationSeconds))
            return endAt > now
        }
    }
    
    /// Clears all persisted active timers
    func clearAllActiveTimers() {
        defaults?.removeObject(forKey: Self.activeTimersKey)
        defaults?.synchronize()
        #if DEBUG
        print("🗑️ [ShieldContextStore] Cleared all active timers")
        #endif
    }
}
