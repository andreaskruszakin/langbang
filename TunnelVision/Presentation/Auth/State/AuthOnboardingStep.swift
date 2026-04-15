import Foundation

/// Canonical onboarding steps used by the auth flow state machine.
public enum AuthOnboardingStep: String, CaseIterable, Equatable, Sendable {
    case username
    case goals
    case starterPlan
    case appLimits
    case foundersFeedback
    case freeTrial
    case notifications
    // Optional/post-onboarding steps (not in default flow)
    case widget
    case friends
    case streak
    // Legacy compatibility (not used in default flow)
    case friendsIntro
    case addFriends
    case screenTime
    case paywall
}

/// Configurable onboarding order and skip behavior.
/// Reordering/removing onboarding screens should mostly happen here.
public struct AuthOnboardingFlowConfiguration: Equatable, Sendable {
    public let orderedSteps: [AuthOnboardingStep]
    public let skipTargets: [AuthOnboardingStep: AuthOnboardingStep]

    public init(
        orderedSteps: [AuthOnboardingStep],
        skipTargets: [AuthOnboardingStep: AuthOnboardingStep] = [:]
    ) {
        var seen = Set<AuthOnboardingStep>()
        var deduped: [AuthOnboardingStep] = []
        for step in orderedSteps where !seen.contains(step) {
            seen.insert(step)
            deduped.append(step)
        }
        self.orderedSteps = deduped
        self.skipTargets = skipTargets
    }

    public static let `default` = AuthOnboardingFlowConfiguration(
        orderedSteps: [
            .username,
            .starterPlan,
            .appLimits,
            .foundersFeedback,
            .friends,
            .freeTrial,
            .paywall,
            .streak
        ],
        skipTargets: [:]
    )

    public var firstStep: AuthOnboardingStep? {
        orderedSteps.first
    }

    public func nextStep(after step: AuthOnboardingStep) -> AuthOnboardingStep? {
        guard let index = orderedSteps.firstIndex(of: step) else { return nil }
        let nextIndex = orderedSteps.index(after: index)
        return nextIndex < orderedSteps.endIndex ? orderedSteps[nextIndex] : nil
    }

    public func previousStep(before step: AuthOnboardingStep) -> AuthOnboardingStep? {
        guard let index = orderedSteps.firstIndex(of: step), index > orderedSteps.startIndex else {
            return nil
        }
        let previousIndex = orderedSteps.index(before: index)
        return orderedSteps[previousIndex]
    }

    public func skipStep(from step: AuthOnboardingStep) -> AuthOnboardingStep? {
        if let explicitTarget = skipTargets[step], orderedSteps.contains(explicitTarget) {
            return explicitTarget
        }
        return nextStep(after: step)
    }
}

extension AuthState {
    init(onboardingStep: AuthOnboardingStep) {
        switch onboardingStep {
        case .username:
            self = .profileUsername
        case .starterPlan:
            self = .profileStarterPlan
        case .appLimits:
            self = .profileAppLimits
        case .foundersFeedback:
            self = .profileFoundersFeedback
        case .notifications:
            self = .profileNotifications
        case .widget:
            self = .profileWidget
        case .friends:
            self = .profileFriends
        case .friendsIntro:
            self = .profileFriends
        case .addFriends:
            self = .addFriends
        case .goals:
            self = .profileGravity
        case .screenTime:
            self = .profileScreenTime
        case .freeTrial:
            self = .profileOfferPitch
        case .paywall:
            self = .profilePaywall
        case .streak:
            self = .profileStreak
        }
    }

    var onboardingStep: AuthOnboardingStep? {
        switch self {
        case .profileUsername:
            return .username
        case .profileStarterPlan:
            return .starterPlan
        case .profileAppLimits:
            return .appLimits
        case .profileFoundersFeedback:
            return .foundersFeedback
        case .profileNotifications:
            return .notifications
        case .profileWidget:
            return .widget
        case .profileFriends:
            return .friends
        case .addFriends:
            return .addFriends
        case .profileGravity:
            return .goals
        case .profileScreenTime:
            return .screenTime
        case .profileOfferPitch:
            return .freeTrial
        case .profilePaywall:
            return .paywall
        case .profileStreak:
            return .streak
        default:
            return nil
        }
    }
}
