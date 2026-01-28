import Foundation
import FamilyControls
import ManagedSettings
import DeviceActivity

/// The sole actor responsible for applying app shields via ManagedSettings.
/// It encapsulates all platform-specific FamilyControls and ManagedSettings logic.
public actor ShieldEffector {
    private let store = ManagedSettingsStore()
    private let decoder = JSONDecoder()
    
    public init() {}
    
    /// Applies shields for the union of all provided sessions.
    public func applyShields(for sessions: [FocusSession]) {
        var combinedAppTokens = Set<ApplicationToken>()
        var combinedCategoryTokens = Set<ActivityCategoryToken>()
        
        for session in sessions {
            for data in session.appTokens {
                if let token = try? decoder.decode(ApplicationToken.self, from: data) {
                    combinedAppTokens.insert(token)
                }
            }
            for data in session.categoryTokens {
                if let token = try? decoder.decode(ActivityCategoryToken.self, from: data) {
                    combinedCategoryTokens.insert(token)
                }
            }
        }
        
        #if DEBUG
        print("🛡️ [ShieldEffector] Applying shields for \(sessions.count) sessions")
        print("   📱 Apps: \(combinedAppTokens.count), 📂 Categories: \(combinedCategoryTokens.count)")
        #endif
        
        if combinedAppTokens.isEmpty {
            store.shield.applications = nil
        } else {
            store.shield.applications = combinedAppTokens
        }
        
        if combinedCategoryTokens.isEmpty {
            store.shield.applicationCategories = nil
        } else {
            store.shield.applicationCategories = .specific(combinedCategoryTokens)
        }
    }
    
    /// Clears all applied shields.
    public func clearShields() {
        #if DEBUG
        print("🔓 [ShieldEffector] Clearing all shields")
        #endif
        store.shield.applications = nil
        store.shield.applicationCategories = nil
    }
}