import Foundation

public final class UserDefaultsGiftCardOfferPersistence: GiftCardOfferPersistenceProtocol, @unchecked Sendable {
    private let defaults: UserDefaults
    
    private enum Keys {
        static let hasCompletedFirstHabit = "giftcard_hasCompletedFirstHabit"
        static let hasShownEarlyMemberOffer = "giftcard_hasShownEarlyMemberOffer"
        static let hasShownLimitedOffer = "giftcard_hasShownLimitedOffer"
        static let wasInTrial = "giftcard_wasInTrial"
    }
    
    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }
    
    public func setHasCompletedFirstHabit(_ value: Bool) {
        defaults.set(value, forKey: Keys.hasCompletedFirstHabit)
    }
    
    public func hasCompletedFirstHabit() -> Bool {
        defaults.bool(forKey: Keys.hasCompletedFirstHabit)
    }
    
    public func setHasShownEarlyMemberOffer(_ value: Bool) {
        defaults.set(value, forKey: Keys.hasShownEarlyMemberOffer)
    }
    
    public func hasShownEarlyMemberOffer() -> Bool {
        defaults.bool(forKey: Keys.hasShownEarlyMemberOffer)
    }
    
    public func setHasShownLimitedOffer(_ value: Bool) {
        defaults.set(value, forKey: Keys.hasShownLimitedOffer)
    }
    
    public func hasShownLimitedOffer() -> Bool {
        defaults.bool(forKey: Keys.hasShownLimitedOffer)
    }
    
    public func setWasInTrial(_ value: Bool) {
        defaults.set(value, forKey: Keys.wasInTrial)
    }
    
    public func wasInTrial() -> Bool {
        defaults.bool(forKey: Keys.wasInTrial)
    }
    
    #if DEBUG
    public func resetAll() {
        defaults.removeObject(forKey: Keys.hasCompletedFirstHabit)
        defaults.removeObject(forKey: Keys.hasShownEarlyMemberOffer)
        defaults.removeObject(forKey: Keys.hasShownLimitedOffer)
        defaults.removeObject(forKey: Keys.wasInTrial)
    }
    #endif
}
