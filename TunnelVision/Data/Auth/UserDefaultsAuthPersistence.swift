import Foundation

public final class UserDefaultsAuthPersistence: AuthPersistenceProtocol, @unchecked Sendable {
    private let defaults: UserDefaults
    private let legacyKey = "AuthFlowManager.isProfileComplete"
    private let onboardingStepKey = "AuthFlowManager.pendingOnboardingStep"
    
    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }
    
    public func isProfileComplete(userId: UUID) -> Bool {
        defaults.bool(forKey: profileCompletionKey(for: userId))
    }
    
    public func setProfileComplete(_ complete: Bool, userId: UUID) {
        defaults.set(complete, forKey: profileCompletionKey(for: userId))
    }
    
    public func clearProfileComplete(userId: UUID) {
        defaults.removeObject(forKey: profileCompletionKey(for: userId))
    }

    public func pendingOnboardingStep(userId: UUID) -> AuthOnboardingStep? {
        guard let rawValue = defaults.string(forKey: onboardingStepStorageKey(for: userId)) else {
            return nil
        }
        return AuthOnboardingStep(rawValue: rawValue)
    }

    public func setPendingOnboardingStep(_ step: AuthOnboardingStep?, userId: UUID) {
        let key = onboardingStepStorageKey(for: userId)
        guard let step else {
            defaults.removeObject(forKey: key)
            return
        }
        defaults.set(step.rawValue, forKey: key)
    }

    public func clearPendingOnboardingStep(userId: UUID) {
        defaults.removeObject(forKey: onboardingStepStorageKey(for: userId))
    }
    
    public func wasLegacyProfileComplete() -> Bool {
        defaults.bool(forKey: legacyKey)
    }
    
    public func clearLegacyProfileComplete() {
        defaults.removeObject(forKey: legacyKey)
    }
    
    private func profileCompletionKey(for userId: UUID) -> String {
        "\(legacyKey).\(userId.uuidString)"
    }

    private func onboardingStepStorageKey(for userId: UUID) -> String {
        "\(onboardingStepKey).\(userId.uuidString)"
    }
}
