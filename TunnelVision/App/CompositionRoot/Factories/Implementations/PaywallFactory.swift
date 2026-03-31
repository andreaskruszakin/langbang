import Foundation

@MainActor
final class PaywallFactory: PaywallViewModelFactory {
    private let subscriptionManager: SubscriptionManagerProtocol
    private let subscriptionStatusProvider: SubscriptionStatusProviding
    private let subscriptionStorefront: SubscriptionStorefrontProtocol
    private let analyticsService: AnalyticsServiceProtocol?
    
    init(
        subscriptionManager: SubscriptionManagerProtocol,
        subscriptionStatusProvider: SubscriptionStatusProviding,
        subscriptionStorefront: SubscriptionStorefrontProtocol,
        analyticsService: AnalyticsServiceProtocol?
    ) {
        self.subscriptionManager = subscriptionManager
        self.subscriptionStatusProvider = subscriptionStatusProvider
        self.subscriptionStorefront = subscriptionStorefront
        self.analyticsService = analyticsService
    }
    
    func makePaywallViewModel() -> PaywallViewModel {
        PaywallViewModel(
            subscriptionManager: subscriptionManager,
            subscriptionStatusProvider: subscriptionStatusProvider,
            subscriptionStorefront: subscriptionStorefront,
            analyticsService: analyticsService
        )
    }

    func makeAuthOneTimeOfferPaywallViewModel() -> AuthOneTimeOfferPaywallViewModel {
        AuthOneTimeOfferPaywallViewModel(
            subscriptionManager: subscriptionManager,
            subscriptionStatusProvider: subscriptionStatusProvider,
            subscriptionStorefront: subscriptionStorefront,
            analyticsService: analyticsService
        )
    }
}
