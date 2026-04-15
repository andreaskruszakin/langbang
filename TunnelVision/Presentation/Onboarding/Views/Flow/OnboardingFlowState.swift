import Foundation

/// Canonical steps for the first-launch onboarding question flow.
enum OnboardingFlowStep: Int, CaseIterable {
    case age
    case routineSatisfaction
    case routineInsight
    case blocker
    case habitChange
    case personalization
    case screenTimeImpact
    case compoundGrowth

    var isQuestion: Bool {
        switch self {
        case .age, .routineSatisfaction, .routineInsight, .blocker, .habitChange, .personalization, .screenTimeImpact, .compoundGrowth:
            return true
        }
    }
}

/// Transient in-memory answers for the first-launch question flow.
/// These values are intentionally not persisted.
struct OnboardingFlowAnswers {
    var ageRange: AgeRange?
    var routineSatisfaction: RoutineSatisfaction?
    var screenTimeRange: ScreenTimeRange?
    var habitChanges: Set<HabitChangeOption> = []
}

extension OnboardingFlowAnswers {
    var answerProfile: OnboardingAnswerProfile {
        OnboardingAnswerProfile(
            ageRange: ageRange,
            routineSatisfaction: routineSatisfaction,
            screenTimeRange: screenTimeRange,
            sleepDuration: nil,
            focusAreas: HabitChangeOption.derivedFocusAreas(from: habitChanges)
        )
    }
}
