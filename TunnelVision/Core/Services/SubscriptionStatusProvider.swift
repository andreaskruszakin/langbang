import Foundation
import SuperwallKit

@MainActor
protocol SubscriptionStatusProviding: AnyObject {
    var isActive: Bool { get }
    func setActive(entitlementId: String)
}

@MainActor
final class SuperwallSubscriptionStatusProvider: SubscriptionStatusProviding {
    var isActive: Bool {
        Superwall.shared.subscriptionStatus.isActive
    }

    func setActive(entitlementId: String) {
        let entitlement = Entitlement(id: entitlementId)
        Superwall.shared.subscriptionStatus = .active(Set([entitlement]))
    }
}
