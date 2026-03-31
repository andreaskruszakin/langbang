import Foundation

@MainActor
protocol SystemServicesFactory {
    var urlOpener: URLOpeningProtocol { get }
    var keyboardDismisser: KeyboardDismissingProtocol { get }
    var notificationAuthorizationService: NotificationAuthorizationProviding { get }
    var remoteNotificationRegistrar: RemoteNotificationRegisteringProtocol { get }
    var imageCache: ImageCaching { get }
    var screenTimeAuthorizationService: ScreenTimeAuthorizationServiceProtocol { get }
    
    // Some domain services are used widely in UI for simple checks
    var subscriptionManager: SubscriptionManagerProtocol { get }
    var subscriptionStatusProvider: SubscriptionStatusProviding { get }
    var subscriptionStorefront: SubscriptionStorefrontProtocol { get }
    var analyticsService: AnalyticsServiceProtocol? { get }
    var authStore: AuthStoreProtocol { get }
    var authFlowManager: AuthFlowManagerProtocol { get }
    var habitFacade: HabitFacadeProtocol { get }
    var giftCardOfferManager: GiftCardOfferManaging { get }
    var deepLinkManager: DeepLinkManaging { get }
    var shieldRepository: ShieldRepositoryProtocol { get }
    var habitEventsBus: HabitEventsBusType { get }
}
