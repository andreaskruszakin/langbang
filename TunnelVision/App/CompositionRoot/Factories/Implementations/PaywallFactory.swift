import Foundation

@MainActor
final class PaywallFactory: PaywallViewModelFactory {
    private let subscriptionManager: SubscriptionManagerProtocol
    private let subscriptionStatusProvider: SubscriptionStatusProviding
    
    init(
        subscriptionManager: SubscriptionManagerProtocol,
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
