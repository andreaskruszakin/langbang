import Foundation

@MainActor
protocol SystemServicesFactory {
    var urlOpener: URLOpening { get }
    var keyboardDismisser: KeyboardDismissing { get }
    var notificationAuthorizationService: NotificationAuthorizationProviding { get }
    var remoteNotificationRegistrar: RemoteNotificationRegistering { get }
    var imageCache: ImageCaching { get }
    
    // Some domain services are used widely in UI for simple checks
    var subscriptionManager: SubscriptionManagerProtocol { get }
    var authStore: AuthStoreProtocol { get }
    var authFlowManager: AuthFlowManagerProtocol { get }
    var habitFacade: HabitFacadeProtocol { get }
    var giftCardOfferManager: GiftCardOfferManaging { get }
    var deepLinkManager: DeepLinkManaging { get }
    var shieldRepository: ShieldRepositoryProtocol { get }
}
