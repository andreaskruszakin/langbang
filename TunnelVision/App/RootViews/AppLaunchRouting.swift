import Foundation

enum AppLaunchRouting {
    static func resolve(
        isInitialized: Bool,
        isAuthenticated: Bool,
        hasCompletedOnboarding: Bool
    ) -> AppAuthState {
        guard isInitialized else {
            return .loading
        }

        if isAuthenticated {
            return .authenticated
        }

        return hasCompletedOnboarding ? .unauthenticated : .needsOnboarding
    }
}
