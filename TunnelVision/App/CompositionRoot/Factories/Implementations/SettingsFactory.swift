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
    
    init(
        authStore: AuthStoreProtocol,
        profileManager: ProfileManagerProtocol,
        authManager: AuthManagerProtocol,
        notificationAuthorizationService: NotificationAuthorizationProviding,
        urlOpener: URLOpeningProtocol,
        imageCache: ImageCaching,
        soundPreferences: SoundPreferencesProtocol
    ) {
        self.authStore = authStore
        self.profileManager = profileManager
        self.authManager = authManager
        self.notificationAuthorizationService = notificationAuthorizationService
        self.urlOpener = urlOpener
        self.imageCache = imageCache
        self.soundPreferences = soundPreferences
    }
    
    func makeSettingsViewModel() -> SettingsViewModel {
        SettingsViewModel(
            authStore: authStore,
            profileManager: profileManager,
            authSignOutProvider: authManager,
            notificationAuthorizationService: notificationAuthorizationService,
            urlOpener: urlOpener,
            imageCache: imageCache,
            soundPreferences: soundPreferences
        )
    }
}
