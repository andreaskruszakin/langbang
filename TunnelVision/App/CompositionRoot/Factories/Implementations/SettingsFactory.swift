import Foundation

@MainActor
final class SettingsFactory: SettingsViewModelFactory {
    private let authStore: AuthStoreProtocol
    private let profileManager: ProfileManagerProtocol
    private let authManager: AuthManagerProtocol
    private let notificationAuthorizationService: NotificationAuthorizationProviding
    private let urlOpener: URLOpeningProtocol
    private let imageCache: ImageCaching
    private let soundPreferences: SoundPreferencesProtocol
    private let subscriptionManager: SubscriptionManagerProtocol
    private let subscriptionStatusProvider: SubscriptionStatusProviding
    private let subscriptionStorefront: SubscriptionStorefrontProtocol
    private let authResetSignal: AuthResetSignaling
    
    init(
        authStore: AuthStoreProtocol,
        profileManager: ProfileManagerProtocol,
        authManager: AuthManagerProtocol,
        notificationAuthorizationService: NotificationAuthorizationProviding,
        urlOpener: URLOpeningProtocol,
        imageCache: ImageCaching,
        soundPreferences: SoundPreferencesProtocol,
        subscriptionManager: SubscriptionManagerProtocol,
        subscriptionStatusProvider: SubscriptionStatusProviding,
        subscriptionStorefront: SubscriptionStorefrontProtocol,
        authResetSignal: AuthResetSignaling
    ) {
        self.authStore = authStore
        self.profileManager = profileManager
        self.authManager = authManager
        self.notificationAuthorizationService = notificationAuthorizationService
        self.urlOpener = urlOpener
        self.imageCache = imageCache
        self.soundPreferences = soundPreferences
        self.subscriptionManager = subscriptionManager
        self.subscriptionStatusProvider = subscriptionStatusProvider
        self.subscriptionStorefront = subscriptionStorefront
        self.authResetSignal = authResetSignal
    }
    
    func makeSettingsViewModel() -> SettingsViewModel {
        SettingsViewModel(
            authStore: authStore,
            profileManager: profileManager,
            authSignOutProvider: authManager,
            notificationAuthorizationService: notificationAuthorizationService,
            urlOpener: urlOpener,
            imageCache: imageCache,
            soundPreferences: soundPreferences,
            subscriptionManager: subscriptionManager,
            subscriptionStatusProvider: subscriptionStatusProvider,
            subscriptionStorefront: subscriptionStorefront,
            authResetSignal: authResetSignal
        )
    }
}
