import Foundation

/// Stores context about the active blocking session for the Shield extension to read.
/// Uses App Group UserDefaults for cross-process communication.
final class ShieldContextStore {
    static let shared = ShieldContextStore()
    
    // MARK: - Constants
    
    private static let appGroupId = "group.com.davidpukha.TunnelVision"
    private static let activeHabitKey = "activeHabitName"
    private static let activeVisionKey = "activeVisionName"
    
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
    
    /// Sets the active habit name for the shield to display
    func setActiveHabit(_ name: String?) {
        defaults?.set(name, forKey: Self.activeHabitKey)
        defaults?.synchronize()
        #if DEBUG
        print("🛡️ [ShieldContextStore] Set active habit: \(name ?? "nil")")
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
        defaults?.removeObject(forKey: Self.activeHabitKey)
        defaults?.removeObject(forKey: Self.activeVisionKey)
        defaults?.synchronize()
        #if DEBUG
        print("🛡️ [ShieldContextStore] Cleared shield context")
        #endif
    }
    
    /// Gets the current active habit name (for debugging)
    var activeHabitName: String? {
        defaults?.string(forKey: Self.activeHabitKey)
    }
    
    /// Gets the current active vision name (for debugging)
    var activeVisionName: String? {
        defaults?.string(forKey: Self.activeVisionKey)
    }
}
