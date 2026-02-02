import Foundation

public protocol PurchaseHistoryProviding: Sendable {
    func wasInTrial() async -> Bool
}
