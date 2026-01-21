import SwiftUI

/// Root container that switches between auth flow screens based on state.
struct AuthFlowContainerView: View {
    @EnvironmentObject private var authManager: AuthFlowManager
    @Environment(\.appDependencies) private var dependencies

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
            AuthWelcomeView(dependencies: dependencies)

        case .checkingProfile:
            ZStack {
                AppBackground()
                ProgressView()
                    .tint(.white)
            }

        case .passwordReset:
            ResetPasswordView()

        case .profileUsername:
            UsernameInputView(dependencies: dependencies)

        case .profileNotifications:
            NotificationPermissionView()

        case .profileFriends:
            FriendInviteView()

        case .addFriends:
            AddFriendsView()

        case .profileGravity:
            OnboardingGravityView()

        case .profileScreenTime:
            ScreenTimePermissionView(
                onComplete: {
                    authManager.proceedToPaywall()
                },
                onSkip: {
                    authManager.proceedToPaywall()
                },
                selectedVision: authManager.selectedVision
            )

        case .profilePaywall:
            OnboardingPaywallView()

        case .profileStreak:
            OnboardingStreakView()

        case .complete:
            // Transition state — TunnelVisionApp handles navigation.
            // If we ever get here unauthenticated, reset to login to avoid a blank screen.
            Color.clear.onAppear {
                if !dependencies.authStore.isAuthenticated {
                    authManager.reset()
                }
            }
        }
    }
}

#Preview {
    let deps = AppDependencies()
    return AuthFlowContainerView()
        .withAppDependencies(deps)
}
