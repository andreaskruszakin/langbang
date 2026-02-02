import Foundation

@MainActor
final class AuthFactory: AuthViewModelFactory {
    private let authManager: AuthManagerProtocol
    private let authFlowManager: AuthFlowManagerProtocol
    private let profileManager: ProfileManagerProtocol
    private let keyboardDismisser: KeyboardDismissingProtocol
    private let contactsService: ContactsServiceProtocol
    
    init(
        authManager: AuthManagerProtocol,
        authFlowManager: AuthFlowManagerProtocol,
        profileManager: ProfileManagerProtocol,
        keyboardDismisser: KeyboardDismissingProtocol,
        contactsService: ContactsServiceProtocol
    ) {
        self.authManager = authManager
        self.authFlowManager = authFlowManager
        self.profileManager = profileManager
        self.keyboardDismisser = keyboardDismisser
        self.contactsService = contactsService
    }
    
    func makeAuthViewModel() -> AuthViewModel {
        AuthViewModel(
            authManager: authManager,
            authFlowManager: authFlowManager,
            profileManager: profileManager,
            keyboardDismisser: keyboardDismisser
        )
    }
    
    func makeOnboardingAddFriendsViewModel() -> AuthAddFriendsViewModel {
        AuthAddFriendsViewModel(
            contactsService: contactsService
        )
    }
}
