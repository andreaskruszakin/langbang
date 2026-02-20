import Foundation
import RevenueCat

enum RevenueCatEntitlementResolver {
    static let primaryEntitlementID = "Tunnelvision Pro"
    static let legacyEntitlementID = "premium"

    static let preferredEntitlementIDs: [String] = [
        primaryEntitlementID,
        legacyEntitlementID
    ]

    static func activeEntitlementID(in customerInfo: CustomerInfo) -> String? {
        for id in preferredEntitlementIDs {
            if customerInfo.entitlements.activeInCurrentEnvironment[id]?.isActive == true {
                return id
            }
        }

        for id in preferredEntitlementIDs {
            if customerInfo.entitlements.active[id]?.isActive == true {
                return id
            }
        }

        return nil
    }
}

