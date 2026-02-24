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

/// Manages when to show gift card offers based on user state.
@MainActor
@Observable
final class GiftCardOfferManager: GiftCardOfferManaging {
    private let persistence: GiftCardOfferPersistenceProtocol
    private let subscriptionStatusProvider: SubscriptionStatusProviding
    private let purchaseHistoryProvider: PurchaseHistoryProviding
    private let sessionProvider: AuthSessionProviding
    
    var shouldShowEarlyMemberOffer = false
    var shouldShowLimitedOffer = false
    var shouldRequestReview = false
    
    init(
        persistence: GiftCardOfferPersistenceProtocol,
        subscriptionStatusProvider: SubscriptionStatusProviding,
        purchaseHistoryProvider: PurchaseHistoryProviding,
        sessionProvider: AuthSessionProviding
    ) {
        self.persistence = persistence
        self.subscriptionStatusProvider = subscriptionStatusProvider
        self.purchaseHistoryProvider = purchaseHistoryProvider
        self.sessionProvider = sessionProvider
    }
    
    // MARK: - Habit Completion Milestones
    
    /// Call whenever a habit is completed.
    /// Triggers native review prompts on milestones (1 and 10 total completions).
    func onHabitCompleted() {
        syncReviewPromptScopeIfNeeded()

        let baselineCount = max(
            persistence.habitCompletionCount(),
            persistence.hasCompletedFirstHabit() ? 1 : 0
        )
        let newCount = baselineCount + 1
        persistence.setHabitCompletionCount(newCount)

        #if DEBUG
        print("📝 [ReviewPrompt] onHabitCompleted user=\(sessionProvider.getCurrentSession()?.userId.uuidString ?? "nil") baseline=\(baselineCount) new=\(newCount) firstFlag=\(persistence.hasRequestedReviewAtFirstHabit()) tenFlag=\(persistence.hasRequestedReviewAtTenHabits())")
        #endif

        // Keep legacy key updated for migration/debug compatibility.
        if !persistence.hasCompletedFirstHabit() {
            persistence.setHasCompletedFirstHabit(true)
        }

        if newCount == 1, !persistence.hasRequestedReviewAtFirstHabit() {
            persistence.setHasRequestedReviewAtFirstHabit(true)
            shouldRequestReview = true
            #if DEBUG
            print("✅ [ReviewPrompt] Triggered first-habit review request")
            #endif
            return
        }

        if newCount == 10, !persistence.hasRequestedReviewAtTenHabits() {
            persistence.setHasRequestedReviewAtTenHabits(true)
            shouldRequestReview = true
            #if DEBUG
            print("✅ [ReviewPrompt] Triggered ten-habits review request")
            #endif
        }
    }

    /// Called by the UI layer after firing `requestReview()`.
    func markReviewPromptHandled() {
        shouldRequestReview = false
        #if DEBUG
        print("✅ [ReviewPrompt] Marked handled")
        #endif
    }
    
    /// Check if Early Member offer should show.
    /// Deprecated path for first-habit trigger: kept for manual/legacy flows.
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
        shouldRequestReview = false
    }
    #endif

    private func syncReviewPromptScopeIfNeeded() {
        guard let currentUserId = sessionProvider.getCurrentSession()?.userId else { return }
        let scopedUserId = persistence.reviewPromptUserId()
        guard scopedUserId != currentUserId else { return }

        persistence.setReviewPromptUserId(currentUserId)
        persistence.setHasCompletedFirstHabit(false)
        persistence.setHabitCompletionCount(0)
        persistence.setHasRequestedReviewAtFirstHabit(false)
        persistence.setHasRequestedReviewAtTenHabits(false)
        shouldRequestReview = false

        #if DEBUG
        print("🔄 [ReviewPrompt] Switched review scope to user=\(currentUserId.uuidString). Reset review milestones.")
        #endif
    }
}
