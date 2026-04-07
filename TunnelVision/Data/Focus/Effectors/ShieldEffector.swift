import Foundation
import FamilyControls
import ManagedSettings
import DeviceActivity

/// The sole actor responsible for applying app shields via ManagedSettings.
/// It encapsulates all platform-specific FamilyControls and ManagedSettings logic.
public actor ShieldEffector {
    // Use an explicit shared store name so the app and DeviceActivity monitor
    // are composing against the same Screen Time surface.
    private let store = ManagedSettingsStore(named: .init("TunnelVision.Blocking"))
    // Older builds wrote shields into the default unnamed store. Clear it on
    // every recomposition so stale legacy settings cannot keep apps blocked.
    private let legacyStore = ManagedSettingsStore()
    private let decoder = JSONDecoder()
    
    public init() {}
    
    /// Applies shields for the union of all provided sessions, subtracting any exemption tokens.
    public func applyShields(for sessions: [FocusSession]) {
        var combinedAppTokens = Set<ApplicationToken>()
        var combinedCategoryTokens = Set<ActivityCategoryToken>()
        var exemptedAppTokens = Set<ApplicationToken>()
        var exemptedCategoryTokens = Set<ActivityCategoryToken>()

        for session in sessions {
            let isExemption = session.type == .exemption

            for data in session.appTokens {
                if let token = try? decoder.decode(ApplicationToken.self, from: data) {
                    if isExemption {
                        exemptedAppTokens.insert(token)
                    } else {
                        combinedAppTokens.insert(token)
                    }
                }
            }
            for data in session.categoryTokens {
                if let token = try? decoder.decode(ActivityCategoryToken.self, from: data) {
                    if isExemption {
                        exemptedCategoryTokens.insert(token)
                    } else {
                        combinedCategoryTokens.insert(token)
                    }
                }
            }
        }

        #if DEBUG
        let beforeSubtract = combinedAppTokens.count
        let exemptionsInBlocked = combinedAppTokens.intersection(exemptedAppTokens).count
        #endif

        // Subtract exempted tokens from the shield set
        combinedAppTokens.subtract(exemptedAppTokens)
        combinedCategoryTokens.subtract(exemptedCategoryTokens)

        #if DEBUG
        print("🛡️ [ShieldEffector] Applying shields for \(sessions.count) sessions")
        print("   📱 Apps: \(combinedAppTokens.count), 📂 Categories: \(combinedCategoryTokens.count)")
        if !exemptedAppTokens.isEmpty || !exemptedCategoryTokens.isEmpty {
            print("   🔓 Exemptions: \(exemptedAppTokens.count) apps, \(exemptedCategoryTokens.count) categories")
            print("   🔍 Token match: \(exemptionsInBlocked)/\(exemptedAppTokens.count) exempted tokens found in blocked set (blocked before: \(beforeSubtract), after: \(combinedAppTokens.count))")
        }
        #endif

        legacyStore.clearAllSettings()

        if combinedAppTokens.isEmpty {
            store.shield.applications = nil
        } else {
            store.shield.applications = combinedAppTokens
        }

        if combinedCategoryTokens.isEmpty {
            store.shield.applicationCategories = nil
        } else {
            store.shield.applicationCategories = .specific(
                combinedCategoryTokens,
                except: exemptedAppTokens
            )
        }
    }
    
    /// Clears all applied shields.
    public func clearShields() {
        #if DEBUG
        print("🔓 [ShieldEffector] Clearing all shields")
        #endif
        legacyStore.clearAllSettings()
        store.shield.applications = nil
        store.shield.applicationCategories = nil
    }
}
