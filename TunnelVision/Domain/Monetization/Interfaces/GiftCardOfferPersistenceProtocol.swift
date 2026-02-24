import Foundation

public protocol GiftCardOfferPersistenceProtocol: Sendable {
    func setReviewPromptUserId(_ value: UUID?)
    func reviewPromptUserId() -> UUID?

    func setHasCompletedFirstHabit(_ value: Bool)
    func hasCompletedFirstHabit() -> Bool

    func setHabitCompletionCount(_ value: Int)
    func habitCompletionCount() -> Int

    func setHasRequestedReviewAtFirstHabit(_ value: Bool)
    func hasRequestedReviewAtFirstHabit() -> Bool

    func setHasRequestedReviewAtTenHabits(_ value: Bool)
    func hasRequestedReviewAtTenHabits() -> Bool
    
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
