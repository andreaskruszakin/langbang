import Foundation

public protocol AuthPersistenceProtocol: Sendable {
    func isProfileComplete(userId: UUID) -> Bool
    func setProfileComplete(_ complete: Bool, userId: UUID)
    func clearProfileComplete(userId: UUID)

    func pendingOnboardingStepRawValue(userId: UUID) -> String?
    func setPendingOnboardingStepRawValue(_ stepRawValue: String?, userId: UUID)
    func clearPendingOnboardingStep(userId: UUID)
    
    // For migration/legacy support
    func wasLegacyProfileComplete() -> Bool
    func clearLegacyProfileComplete()
}
