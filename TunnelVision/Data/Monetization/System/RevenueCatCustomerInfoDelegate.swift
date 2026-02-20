import Foundation
import RevenueCat

/// Keeps local premium gating state aligned with RevenueCat customer info updates.
final class RevenueCatCustomerInfoDelegate: NSObject, PurchasesDelegate {
    private weak var subscriptionStatusProvider: SubscriptionStatusProviding?

    init(subscriptionStatusProvider: SubscriptionStatusProviding) {
        self.subscriptionStatusProvider = subscriptionStatusProvider
    }

    nonisolated func purchases(_ purchases: Purchases, receivedUpdated customerInfo: CustomerInfo) {
        Task { @MainActor [weak self] in
            guard let provider = self?.subscriptionStatusProvider else { return }
            if let entitlementID = RevenueCatEntitlementResolver.activeEntitlementID(in: customerInfo) {
                provider.setActive(entitlementId: entitlementID)
            } else {
                provider.setInactive()
            }
        }
    }
}
