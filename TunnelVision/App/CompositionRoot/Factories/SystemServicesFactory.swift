import Foundation

@MainActor
protocol SystemServicesFactory {
    var urlOpener: URLOpening { get }
    var keyboardDismisser: KeyboardDismissing { get }
    var notificationAuthorizationService: NotificationAuthorizationProviding { get }
    var remoteNotificationRegistrar: RemoteNotificationRegistering { get }
    var imageCache: ImageCaching { get }
    
    // Some domain services are used widely in UI for simple checks
    var subscriptionManager: SubscriptionManager { get }
    var authStore: AuthStore { get }
    var authFlowManager: AuthFlowManager { get }
    var habitFacade: HabitFacadeProtocol { get }
    var giftCardOfferManager: GiftCardOfferManager { get }
    var deepLinkManager: DeepLinkManager { get }
    var shieldRepository: ShieldRepositoryProtocol { get }
}
