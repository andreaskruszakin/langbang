import Foundation

@MainActor
final class PaywallFactory: PaywallViewModelFactory {
    private let subscriptionManager: SubscriptionManagerProtocol
    private let subscriptionStatusProvider: SubscriptionStatusProviding
    private let analyticsService: AnalyticsServiceProtocol?
    
    init(
        subscriptionManager: SubscriptionManagerProtocol,
        subscriptionStatusProvider: SubscriptionStatusProviding,
        analyticsService: AnalyticsServiceProtocol?
    ) {
        self.subscriptionManager = subscriptionManager
        self.subscriptionStatusProvider = subscriptionStatusProvider
        self.analyticsService = analyticsService
    }
    
    func makePaywallViewModel() -> PaywallViewModel {
        PaywallViewModel(
            subscriptionManager: subscriptionManager,
            subscriptionStatusProvider: subscriptionStatusProvider,
            analyticsService: analyticsService
        )
    }
}
