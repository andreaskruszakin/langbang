import SwiftUI

/// Root container that switches between auth flow screens based on state.
struct AuthFlowContainerView: View {
   @Environment(AuthFlowManager.self) private var authManager
   private let factory: PresentationDependencyFactory
   
   @State private var authViewModel: AuthViewModel

   init(factory: PresentationDependencyFactory, viewModel: AuthViewModel? = nil) {
       self.factory = factory
               let vm = viewModel ?? factory.auth.makeAuthViewModel()
       
       _authViewModel = State(initialValue: vm)
   }

   var body: some View {
       ZStack {
           AppBackground()

           currentScreen
               .transition(.opacity)
       }
       .animation(.easeInOut(duration: 0.25), value: authManager.currentState)
   }

   // MARK: - Screen Router

    @ViewBuilder
    private var currentScreen: some View {
        switch authManager.currentState {
        case .login:
            AuthWelcomeView(viewModel: authViewModel)
        case .checkingProfile:
            LoadingView(tint: .white)
        case .passwordReset:
            AuthResetPasswordView(viewModel: authViewModel)
        case .profileUsername:
            AuthUsernameInputView(viewModel: authViewModel)
        case .profileNotifications:
            AuthNotificationView(factory: factory)
        case .profileFriends:
            AuthFriendInviteView()
        case .addFriends:
            AuthAddFriendsView(factory: factory)
        case .profileGravity:
            AuthOnboardingGoalsView()
        case .profileScreenTime:
            ScreenTimePermissionView(
                onComplete: {
                    authManager.proceed(to: .profilePaywall)
                },
                onSkip: {
                    authManager.proceed(to: .profilePaywall)
                },
                selectedVision: authManager.sessionData.selectedVision
            )
        case .profilePaywall:
            AuthPaywallView(factory: factory)
        case .profileStreak:
            AuthStreakStartView()
        case .complete:
            Color.clear.onAppear {
                if !factory.system.authStore.isAuthenticated {
                    authManager.reset()
                }
            }
        }
    }
}

#Preview {
   let deps = MockAppContainer()
   AuthFlowContainerView(factory: deps)
       .withAppContainer(deps)
}
