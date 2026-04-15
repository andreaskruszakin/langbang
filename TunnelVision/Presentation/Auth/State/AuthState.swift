import Foundation

/// Possible states in the authentication/onboarding flow.
public enum AuthState: String, Equatable {
    case login              // Initial login/signup screen
    // case signIn             // Sign in screen
    case checkingProfile    // Atomic state for profile status check
    case passwordReset      // Reset password after recovery link
    case profileUsername    // Profile creation: username input
    case profileStarterPlan // Starter habits/plan step
    case profileAppLimits   // App limits setup step
    case profileFoundersFeedback // Founders feedback/story step
    case profileNotifications // Notification permission step
    case profileWidget      // Widget setup step
    case profileFriends     // Friend invite / Leaderboard mock step
    case addFriends         // Real contact integration step
    case profileGravity     // Post-auth focus-area follow-up flow
    case profileScreenTime  // Screen Time permission step
    case profileOfferPitch  // Animated one-time offer pitch before paywall
    case profilePaywall     // Premium offer before streak
    case profileStreak      // Final streak start animation screen
    case complete           // Auth flow complete

    public var isProfileCreation: Bool {
        switch self {
        case .profileUsername, .profileStarterPlan, .profileAppLimits, .profileFoundersFeedback, .profileNotifications, .profileWidget, .profileFriends, .addFriends,
             .profileGravity, .profileScreenTime, .profileOfferPitch, .profilePaywall, .profileStreak:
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
    public var shouldRequestReviewAfterFoundersFeedback = false
    var answerProfile = OnboardingAnswerProfile()
    var focusAreaFollowUp = AuthFocusAreaFollowUpSessionState()
    var selectedStarterHabits: [OnboardingSelectedHabit] = []
    
    public init() {}
}

struct OnboardingSelectedHabit: Equatable, Identifiable, Sendable {
    let id: String
    let title: String
    let emoji: String
    let focusArea: FocusArea?

    init(title: String, emoji: String, focusArea: FocusArea? = nil) {
        self.id = focusArea?.rawValue ?? "\(emoji)-\(title)"
        self.title = title
        self.emoji = emoji
        self.focusArea = focusArea
    }
}
