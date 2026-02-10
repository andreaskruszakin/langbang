import Foundation
import SuperwallKit

@MainActor
final class SuperwallSubscriptionStatusProvider: SubscriptionStatusProviding {
    var isActive: Bool {
        Superwall.shared.subscriptionStatus.isActive
    }

    func setActive(entitlementId: String) {
        let entitlement = Entitlement(id: entitlementId)
        Superwall.shared.subscriptionStatus = .active(Set([entitlement]))
    }

    func setInactive() {
        Superwall.shared.subscriptionStatus = .inactive
    }
}
