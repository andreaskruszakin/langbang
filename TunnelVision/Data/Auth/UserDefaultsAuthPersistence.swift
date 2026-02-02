import Foundation

public final class UserDefaultsAuthPersistence: AuthPersistenceProtocol, @unchecked Sendable {
    private let defaults: UserDefaults
    private let legacyKey = "AuthFlowManager.isProfileComplete"
    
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
    
    public func wasLegacyProfileComplete() -> Bool {
        defaults.bool(forKey: legacyKey)
    }
    
    public func clearLegacyProfileComplete() {
        defaults.removeObject(forKey: legacyKey)
    }
    
    private func profileCompletionKey(for userId: UUID) -> String {
        "\(legacyKey).\(userId.uuidString)"
    }
}
