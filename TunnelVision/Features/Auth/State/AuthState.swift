import Foundation

/// Possible states in the authentication/onboarding flow.
public enum AuthState: String, Equatable {
    case login              // Initial login/signup screen
    // case signIn             // Sign in screen
    case checkingProfile    // Atomic state for profile status check
    case passwordReset      // Reset password after recovery link
    case profileUsername    // Profile creation: username input
    case profileNotifications // Notification permission step
    case profileFriends     // Friend invite / Leaderboard mock step
    case addFriends         // Real contact integration step
    case profileGravity     // Focus scenario selection (falling chips)
    case profileScreenTime  // Screen Time permission step
    case profilePaywall     // Premium offer before streak
    case profileStreak      // Final streak start animation screen
    case complete           // Auth flow complete

    public var isProfileCreation: Bool {
        switch self {
        case .profileUsername, .profileNotifications, .profileFriends, .addFriends,
             .profileGravity, .profileScreenTime, .profilePaywall, .profileStreak:
            return true
        default:
            return false
        }
    }
}

/// Holds transient data collected during the onboarding flow.
public struct OnboardingSessionData: Equatable {
    public var username: String?
    public var selectedVision: String?
    public var selectedVisionEmoji: String?
    
    public init() {}
}
