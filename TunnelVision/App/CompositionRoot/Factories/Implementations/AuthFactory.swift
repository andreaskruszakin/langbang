import Foundation

@MainActor
final class AuthFactory: AuthViewModelFactory {
    private let authManager: AuthManagerProtocol
    private let authFlowManager: AuthFlowManagerProtocol
    private let profileManager: ProfileManagerProtocol
    private let keyboardDismisser: KeyboardDismissingProtocol
    private let authStore: AuthStoreProtocol
    private let contactsService: ContactsServiceProtocol
    private let urlOpener: URLOpeningProtocol
    private let notificationAuthorizationService: NotificationAuthorizationProviding
    private let remoteNotificationRegistrar: RemoteNotificationRegisteringProtocol
    private let screenTimeAuthorizationService: ScreenTimeAuthorizationServiceProtocol
    
    init(
        authManager: AuthManagerProtocol,
        authFlowManager: AuthFlowManagerProtocol,
        profileManager: ProfileManagerProtocol,
        keyboardDismisser: KeyboardDismissingProtocol,
        authStore: AuthStoreProtocol,
        contactsService: ContactsServiceProtocol,
        urlOpener: URLOpeningProtocol,
        notificationAuthorizationService: NotificationAuthorizationProviding,
        remoteNotificationRegistrar: RemoteNotificationRegisteringProtocol,
        screenTimeAuthorizationService: ScreenTimeAuthorizationServiceProtocol
    ) {
        self.authManager = authManager
        self.authFlowManager = authFlowManager
        self.profileManager = profileManager
        self.keyboardDismisser = keyboardDismisser
        self.authStore = authStore
        self.contactsService = contactsService
        self.urlOpener = urlOpener
        self.notificationAuthorizationService = notificationAuthorizationService
        self.remoteNotificationRegistrar = remoteNotificationRegistrar
        self.screenTimeAuthorizationService = screenTimeAuthorizationService
    }
    
    func makeAuthViewModel() -> AuthViewModel {
        AuthViewModel(
            authManager: authManager,
            authFlowManager: authFlowManager,
            profileManager: profileManager,
            keyboardDismisser: keyboardDismisser,
            authStore: authStore,
            notificationAuthorizationService: notificationAuthorizationService,
            remoteNotificationRegistrar: remoteNotificationRegistrar,
            screenTimeAuthorizationService: screenTimeAuthorizationService
        )
    }
    
    func makeOnboardingAddFriendsViewModel() -> AuthAddFriendsViewModel {
        AuthAddFriendsViewModel(
            contactsService: contactsService,
            urlOpener: urlOpener
        )
    }
}
