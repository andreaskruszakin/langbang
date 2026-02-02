import Foundation

public protocol GiftCardOfferPersistenceProtocol: Sendable {
    func setHasCompletedFirstHabit(_ value: Bool)
    func hasCompletedFirstHabit() -> Bool
    
    func setHasShownEarlyMemberOffer(_ value: Bool)
    func hasShownEarlyMemberOffer() -> Bool
    
    func setHasShownLimitedOffer(_ value: Bool)
    func hasShownLimitedOffer() -> Bool
    
    func setWasInTrial(_ value: Bool)
    func wasInTrial() -> Bool
    
    #if DEBUG
    func resetAll()
    #endif
}
