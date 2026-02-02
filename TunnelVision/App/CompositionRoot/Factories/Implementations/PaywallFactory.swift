import Foundation

@MainActor
final class PaywallFactory: PaywallViewModelFactory {
    private let subscriptionManager: SubscriptionManager
    private let subscriptionStatusProvider: SubscriptionStatusProviding
    
    init(
        subscriptionManager: SubscriptionManager,
        subscriptionStatusProvider: SubscriptionStatusProviding
    ) {
        self.subscriptionManager = subscriptionManager
        self.subscriptionStatusProvider = subscriptionStatusProvider
    }
    
    func makePaywallViewModel() -> PaywallViewModel {
        PaywallViewModel(
            subscriptionManager: subscriptionManager,
            subscriptionStatusProvider: subscriptionStatusProvider
        )
    }
}
