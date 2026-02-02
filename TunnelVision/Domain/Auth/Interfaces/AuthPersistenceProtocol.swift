import Foundation

public protocol AuthPersistenceProtocol: Sendable {
    func isProfileComplete(userId: UUID) -> Bool
    func setProfileComplete(_ complete: Bool, userId: UUID)
    func clearProfileComplete(userId: UUID)
    
    // For migration/legacy support
    func wasLegacyProfileComplete() -> Bool
    func clearLegacyProfileComplete()
}
