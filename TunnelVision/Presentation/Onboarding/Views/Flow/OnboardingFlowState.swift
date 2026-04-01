import Foundation

/// Canonical steps for the first-launch onboarding question flow.
enum OnboardingFlowStep: Int, CaseIterable {
    case dayStart
    case energyWindow
    case routineSatisfaction
    case routineInsight
    case blocker
    case sleepDuration
    case focusArea
    case personalization
    case compoundGrowth

    var isQuestion: Bool {
        switch self {
        case .dayStart, .energyWindow, .routineSatisfaction, .routineInsight, .blocker, .sleepDuration, .focusArea, .personalization, .compoundGrowth:
            return true
        }
    }
}

/// Transient in-memory answers for the first-launch question flow.
/// These values are intentionally not persisted.
struct OnboardingFlowAnswers {
    var dayStartTime: Date = {
        let components = DateComponents(hour: 9, minute: 0)
        return Calendar.current.date(from: components) ?? Date.now
    }()
    var energyWindow: EnergyWindow?
    var routineSatisfaction: RoutineSatisfaction?
    var blockers: Set<BlockerType> = []
    var sleepDuration: SleepDuration?
    var focusAreas: Set<FocusArea> = []
}

extension OnboardingFlowAnswers {
    var answerProfile: OnboardingAnswerProfile {
        OnboardingAnswerProfile(
            energyWindow: energyWindow,
            routineSatisfaction: routineSatisfaction,
            blockers: blockers,
            sleepDuration: sleepDuration,
            focusAreas: focusAreas
        )
    }
}
