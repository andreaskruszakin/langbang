import Foundation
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
    func trackTrialStatus() async
}

/// Manages when to show gift card offers based on user state.
@MainActor
@Observable
final class GiftCardOfferManager: GiftCardOfferManaging {
    private let persistence: GiftCardOfferPersistenceProtocol
    private let subscriptionStatusProvider: SubscriptionStatusProviding
    private let purchaseHistoryProvider: PurchaseHistoryProviding
    
    var shouldShowEarlyMemberOffer = false
    var shouldShowLimitedOffer = false
    
    init(
        persistence: GiftCardOfferPersistenceProtocol,
        subscriptionStatusProvider: SubscriptionStatusProviding,
        purchaseHistoryProvider: PurchaseHistoryProviding
    ) {
        self.persistence = persistence
        self.subscriptionStatusProvider = subscriptionStatusProvider
        self.purchaseHistoryProvider = purchaseHistoryProvider
    }
    
    // MARK: - Early Member Offer (First Habit Completed)
    
    /// Call when user completes their first habit
    func onFirstHabitCompleted() {
        guard !persistence.hasCompletedFirstHabit() else { return }
        
        // Mark first habit as completed
        persistence.setHasCompletedFirstHabit(true)
        
        // Check if should show offer
        checkEarlyMemberOffer()
    }
    
    /// Check if Early Member offer should show
    func checkEarlyMemberOffer() {
        // Don't show if already premium
        guard !subscriptionStatusProvider.isActive else { return }
        
        // Don't show if already shown
        guard !persistence.hasShownEarlyMemberOffer() else { return }
        
        // Only show if first habit was completed
        guard persistence.hasCompletedFirstHabit() else { return }
        
        shouldShowEarlyMemberOffer = true
    }
    
    // MARK: - Limited Offer (Trial Cancelled)
    
    /// Call on app launch to track trial status
    func trackTrialStatus() async {
        if await purchaseHistoryProvider.wasInTrial() {
            persistence.setWasInTrial(true)
        }
        
        // No active entitlement - check if user was previously in trial
        if !subscriptionStatusProvider.isActive && persistence.wasInTrial() {
            // User was in trial but no longer has subscription = cancelled
            checkLimitedOffer()
        }
    }
    
    /// Check if Limited offer should show
    func checkLimitedOffer() {
        // Don't show if already premium
        guard !subscriptionStatusProvider.isActive else { return }
        
        // Don't show if already shown
        guard !persistence.hasShownLimitedOffer() else { return }
        
        // Only show if user was in trial before
        guard persistence.wasInTrial() else { return }
        
        shouldShowLimitedOffer = true
    }
    
    // MARK: - Mark Shown
    
    func markOfferShown(_ type: GiftCardOfferType) {
        switch type {
        case .earlyMember:
            persistence.setHasShownEarlyMemberOffer(true)
            shouldShowEarlyMemberOffer = false
        case .limitedOffer:
            persistence.setHasShownLimitedOffer(true)
            shouldShowLimitedOffer = false
        }
    }
    
    // MARK: - Reset (for testing)
    
    #if DEBUG
    func resetAll() {
        persistence.resetAll()
        shouldShowEarlyMemberOffer = false
        shouldShowLimitedOffer = false
    }
    #endif
}
