import Foundation

@MainActor
public protocol SubscriptionStatusProviding: AnyObject {
    var isActive: Bool { get }
    func setActive(entitlementId: String)
    func setInactive()
}
