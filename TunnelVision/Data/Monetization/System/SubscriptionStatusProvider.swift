import Foundation

@MainActor
final class RevenueCatSubscriptionStatusProvider: SubscriptionStatusProviding {
    private var activeEntitlementID: String?

    var isActive: Bool {
        activeEntitlementID != nil
    }

    func setActive(entitlementId: String) {
        activeEntitlementID = entitlementId
    }

    func setInactive() {
        activeEntitlementID = nil
    }
}
