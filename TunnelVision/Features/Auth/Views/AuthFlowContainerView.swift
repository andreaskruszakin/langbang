import SwiftUI

/// Root container that switches between auth flow screens based on state.
struct AuthFlowContainerView: View {
    @ObservedObject private var authManager = AuthFlowManager.shared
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
                .environmentObject(authManager)

        case .passwordReset:
            ResetPasswordView()
                .environmentObject(authManager)

        case .profileUsername:
            UsernameInputView(dependencies: dependencies)
                .environmentObject(authManager)

        case .profileNotifications:
            NotificationPermissionView()
                .environmentObject(authManager)

        case .profileFriends:
            FriendInviteView()
                .environmentObject(authManager)

        case .addFriends:
            AddFriendsView()
                .environmentObject(authManager)

        case .profileGravity:
            OnboardingGravityView()
                .environmentObject(authManager)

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
                .environmentObject(authManager)

        case .profileStreak:
            OnboardingStreakView()
                .environmentObject(authManager)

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
    AuthFlowContainerView()
        .withAppDependencies(AppDependencies())
}
