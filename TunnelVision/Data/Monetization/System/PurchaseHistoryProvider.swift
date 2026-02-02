import Foundation
import StoreKit

public final class StoreKitPurchaseHistoryProvider: PurchaseHistoryProviding {
    public init() {}
    
    public func wasInTrial() async -> Bool {
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result {
                // Check if this is a trial (introductory offer)
                if let offer = transaction.offer, offer.type == .introductory {
                    return true
                }
            }
        }
        return false
    }
}
