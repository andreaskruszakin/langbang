import Foundation
import StoreKit
import Observation

enum GiftCardOfferType {
    case earlyMember   // First habit completed by free user
    case limitedOffer  // User cancelled free trial
    
    var badge: String {
        switch self {
        case .earlyMember: return "EARLY MEMBER OFFER"
        case .limitedOffer: return "Our last offer."
        }
    }
    
    var headline: String {
        switch self {
        case .earlyMember: return "Here is 50% off"
        case .limitedOffer: return "Here is 50% off"
        }
    }
    
    var subtitle: String {
        switch self {
        case .earlyMember: return "Everyone deserves focus"
        case .limitedOffer: return "Everyone deserves focus"
        }
    }
}

@MainActor
protocol GiftCardOfferManaging: AnyObject {
    func onFirstHabitCompleted()
}

/// Manages when to show gift card offers based on user state.
@MainActor
@Observable
final class GiftCardOfferManager: GiftCardOfferManaging {
    private let defaults: UserDefaults
    private let subscriptionStatusProvider: SubscriptionStatusProviding
    
    // UserDefaults keys
    private enum Keys {
        static let hasCompletedFirstHabit = "giftcard_hasCompletedFirstHabit"
        static let hasShownEarlyMemberOffer = "giftcard_hasShownEarlyMemberOffer"
        static let hasShownLimitedOffer = "giftcard_hasShownLimitedOffer"
        static let wasInTrial = "giftcard_wasInTrial"
    }
    
    var shouldShowEarlyMemberOffer = false
    var shouldShowLimitedOffer = false
    
    init(
        defaults: UserDefaults = .standard,
        subscriptionStatusProvider: SubscriptionStatusProviding
    ) {
        self.defaults = defaults
        self.subscriptionStatusProvider = subscriptionStatusProvider
    }
    
    // MARK: - Early Member Offer (First Habit Completed)
    
    /// Call when user completes their first habit
    func onFirstHabitCompleted() {
        guard !defaults.bool(forKey: Keys.hasCompletedFirstHabit) else { return }
        
        // Mark first habit as completed
        defaults.set(true, forKey: Keys.hasCompletedFirstHabit)
        
        // Check if should show offer
        checkEarlyMemberOffer()
    }
    
    /// Check if Early Member offer should show
    func checkEarlyMemberOffer() {
        // Don't show if already premium
        guard !subscriptionStatusProvider.isActive else { return }
        
        // Don't show if already shown
        guard !defaults.bool(forKey: Keys.hasShownEarlyMemberOffer) else { return }
        
        // Only show if first habit was completed
        guard defaults.bool(forKey: Keys.hasCompletedFirstHabit) else { return }
        
        shouldShowEarlyMemberOffer = true
    }
    
    // MARK: - Limited Offer (Trial Cancelled)
    
    /// Call on app launch to track trial status
    func trackTrialStatus() async {
        // Check current subscription status
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result {
                if transaction.productID == PaywallProductIds.yearly ||
                   transaction.productID == PaywallProductIds.monthly ||
                   transaction.productID == PaywallProductIds.yearlyIntro {
                    // User has active subscription - mark as was in trial if in trial period
                    if let expirationDate = transaction.expirationDate,
                       expirationDate > Date() {
                        // Check if this is a trial (introductory offer)
                        // Use offer.type for iOS 17.2+ compatibility
                        if let offer = transaction.offer, offer.type == .introductory {
                            defaults.set(true, forKey: Keys.wasInTrial)
                        }
                    }
                    return
                }
            }
        }
        
        // No active entitlement - check if user was previously in trial
        if defaults.bool(forKey: Keys.wasInTrial) {
            // User was in trial but no longer has subscription = cancelled
            checkLimitedOffer()
        }
    }
    
    /// Check if Limited offer should show
    func checkLimitedOffer() {
        // Don't show if already premium
        guard !subscriptionStatusProvider.isActive else { return }
        
        // Don't show if already shown
        guard !defaults.bool(forKey: Keys.hasShownLimitedOffer) else { return }
        
        // Only show if user was in trial before
        guard defaults.bool(forKey: Keys.wasInTrial) else { return }
        
        shouldShowLimitedOffer = true
    }
    
    // MARK: - Mark Shown
    
    func markOfferShown(_ type: GiftCardOfferType) {
        switch type {
        case .earlyMember:
            defaults.set(true, forKey: Keys.hasShownEarlyMemberOffer)
            shouldShowEarlyMemberOffer = false
        case .limitedOffer:
            defaults.set(true, forKey: Keys.hasShownLimitedOffer)
            shouldShowLimitedOffer = false
        }
    }
    
    // MARK: - Reset (for testing)
    
    #if DEBUG
    func resetAll() {
        defaults.removeObject(forKey: Keys.hasCompletedFirstHabit)
        defaults.removeObject(forKey: Keys.hasShownEarlyMemberOffer)
        defaults.removeObject(forKey: Keys.hasShownLimitedOffer)
        defaults.removeObject(forKey: Keys.wasInTrial)
        shouldShowEarlyMemberOffer = false
        shouldShowLimitedOffer = false
    }
    #endif
}
