import Foundation

@MainActor
final class AuthFactory: AuthViewModelFactory {
    private let authManager: AuthSessionManager
    private let authFlowManager: AuthFlowManager
    private let profileManager: ProfileManager
    private let keyboardDismisser: KeyboardDismissing
    private let contactsService: ContactsServiceProtocol
    
    init(
        authManager: AuthSessionManager,
        authFlowManager: AuthFlowManager,
        profileManager: ProfileManager,
        keyboardDismisser: KeyboardDismissing,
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
