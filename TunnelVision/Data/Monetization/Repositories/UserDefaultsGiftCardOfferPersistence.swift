import Foundation

public final class UserDefaultsGiftCardOfferPersistence: GiftCardOfferPersistenceProtocol, @unchecked Sendable {
    private let defaults: UserDefaults
    
    private enum Keys {
        static let reviewPromptUserId = "giftcard_reviewPromptUserId"
        static let hasCompletedFirstHabit = "giftcard_hasCompletedFirstHabit"
        static let habitCompletionCount = "giftcard_habitCompletionCount"
        static let hasRequestedReviewAtFirstHabit = "giftcard_hasRequestedReviewAtFirstHabit"
        static let hasRequestedReviewAtTenHabits = "giftcard_hasRequestedReviewAtTenHabits"
        static let hasShownEarlyMemberOffer = "giftcard_hasShownEarlyMemberOffer"
        static let hasShownLimitedOffer = "giftcard_hasShownLimitedOffer"
        static let wasInTrial = "giftcard_wasInTrial"
    }
    
    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public func setReviewPromptUserId(_ value: UUID?) {
        if let value {
            defaults.set(value.uuidString, forKey: Keys.reviewPromptUserId)
        } else {
            defaults.removeObject(forKey: Keys.reviewPromptUserId)
        }
    }

    public func reviewPromptUserId() -> UUID? {
        guard let raw = defaults.string(forKey: Keys.reviewPromptUserId) else { return nil }
        return UUID(uuidString: raw)
    }
    
    public func setHasCompletedFirstHabit(_ value: Bool) {
        defaults.set(value, forKey: Keys.hasCompletedFirstHabit)
    }
    
    public func hasCompletedFirstHabit() -> Bool {
        defaults.bool(forKey: Keys.hasCompletedFirstHabit)
    }

    public func setHabitCompletionCount(_ value: Int) {
        defaults.set(value, forKey: Keys.habitCompletionCount)
    }

    public func habitCompletionCount() -> Int {
        defaults.integer(forKey: Keys.habitCompletionCount)
    }

    public func setHasRequestedReviewAtFirstHabit(_ value: Bool) {
        defaults.set(value, forKey: Keys.hasRequestedReviewAtFirstHabit)
    }

    public func hasRequestedReviewAtFirstHabit() -> Bool {
        defaults.bool(forKey: Keys.hasRequestedReviewAtFirstHabit)
    }

    public func setHasRequestedReviewAtTenHabits(_ value: Bool) {
        defaults.set(value, forKey: Keys.hasRequestedReviewAtTenHabits)
    }

    public func hasRequestedReviewAtTenHabits() -> Bool {
        defaults.bool(forKey: Keys.hasRequestedReviewAtTenHabits)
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
        defaults.removeObject(forKey: Keys.reviewPromptUserId)
        defaults.removeObject(forKey: Keys.hasCompletedFirstHabit)
        defaults.removeObject(forKey: Keys.habitCompletionCount)
        defaults.removeObject(forKey: Keys.hasRequestedReviewAtFirstHabit)
        defaults.removeObject(forKey: Keys.hasRequestedReviewAtTenHabits)
        defaults.removeObject(forKey: Keys.hasShownEarlyMemberOffer)
        defaults.removeObject(forKey: Keys.hasShownLimitedOffer)
        defaults.removeObject(forKey: Keys.wasInTrial)
    }
    #endif
}
