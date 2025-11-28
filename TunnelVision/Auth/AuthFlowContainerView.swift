import SwiftUI

/// Root container that switches between auth flow screens based on state.
struct AuthFlowContainerView: View {
    @ObservedObject private var authManager = AuthFlowManager.shared

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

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
            AuthWelcomeView()
                .environmentObject(authManager)

        case .profileName:
            NameInputView()
                .environmentObject(authManager)

        case .profileUsername:
            if let displayName = authManager.displayName {
                UsernameInputView(displayName: displayName)
                    .environmentObject(authManager)
            } else {
                // Fallback: missing display name, go back
                Color.clear.onAppear {
                    authManager.currentState = .profileName
                }
            }

        case .profileNotifications:
            NotificationPermissionView()
                .environmentObject(authManager)

        case .complete:
            // Transition state — TunnelVisionApp handles navigation
            Color.clear
        }
    }
}

#Preview {
    AuthFlowContainerView()
}
