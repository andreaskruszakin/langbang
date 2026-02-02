import Foundation

@MainActor
protocol AuthViewModelFactory {
    func makeAuthViewModel() -> AuthViewModel
    func makeOnboardingAddFriendsViewModel() -> AuthAddFriendsViewModel
}
