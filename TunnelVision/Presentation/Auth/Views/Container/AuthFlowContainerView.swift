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
            AuthSignupOptionsView(viewModel: authViewModel)
        case .checkingProfile:
            LoadingView(tint: .white)
        case .passwordReset:
            AuthResetPasswordView(viewModel: authViewModel)
        case .profileUsername:
            AuthUsernameInputView(viewModel: authViewModel)
        case .profileStarterPlan:
            NewHabitDiscoverySheet(
                factory: factory,
                presentationStyle: .onboarding,
                dismissAfterSave: false,
                onSavedHabit: {
                    authManager.continueOnboarding()
                },
                onSkip: {
                    authManager.continueOnboarding()
                }
            )
        case .profileAppLimits:
            AuthAppLimitsView(factory: factory)
        case .profileFoundersFeedback:
            AuthFoundersFeedbackView()
        case .profileNotifications:
            AuthNotificationView(factory: factory)
        case .profileWidget:
            AuthWidgetSetupView()
        case .profileFriends:
            AuthFriendInviteView(factory: factory)
        case .addFriends:
            AuthAddFriendsView(factory: factory)
        case .profileGravity:
            AuthFocusAreaOnboardingFlowView(factory: factory)
        case .profileScreenTime:
            ScreenTimePermissionView(
                onComplete: {
                    authManager.continueOnboarding()
                },
                requestAuthorization: {
                    await authViewModel.requestScreenTimePermission()
                }
            )
        case .profileOfferPitch:
            AuthOneTimeOfferPitchView(factory: factory)
        case .profilePaywall:
            AuthPaywallView(factory: factory, isOnboarding: true)
        case .profileStreak:
            AuthStreakStartView()
        case .complete:
            Color.clear.onAppear {
                authViewModel.resetIfUnauthenticatedAfterCompletion()
            }
        }
    }
}

#Preview {
   let deps = MockAppContainer()
   AuthFlowContainerView(factory: deps)
       .withAppContainer(deps)
}

#Preview("Post-Auth Onboarding (Username → End)") {
    let deps = MockAppContainer()
    deps.observableAuthFlowManager.currentState = .profileUsername
    deps.observableAuthFlowManager.sessionData.answerProfile = OnboardingAnswerProfile(
        focusAreas: [.exercise, .sleep]
    )

    return AuthFlowContainerView(factory: deps)
        .withAppContainer(deps)
}
