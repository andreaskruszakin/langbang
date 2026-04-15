import Foundation

/// Canonical answers captured from the first-launch onboarding questions.
struct OnboardingAnswerProfile: Equatable, Sendable {
    var ageRange: AgeRange?
    var routineSatisfaction: RoutineSatisfaction?
    var screenTimeRange: ScreenTimeRange?
    var sleepDuration: SleepDuration?
    var focusAreas: Set<FocusArea>

    init(
        ageRange: AgeRange? = nil,
        routineSatisfaction: RoutineSatisfaction? = nil,
        screenTimeRange: ScreenTimeRange? = nil,
        sleepDuration: SleepDuration? = nil,
        focusAreas: Set<FocusArea> = []
    ) {
        self.ageRange = ageRange
        self.routineSatisfaction = routineSatisfaction
        self.screenTimeRange = screenTimeRange
        self.sleepDuration = sleepDuration
        self.focusAreas = focusAreas
    }

    var isEmpty: Bool {
        ageRange == nil &&
        routineSatisfaction == nil &&
        screenTimeRange == nil &&
        sleepDuration == nil &&
        focusAreas.isEmpty
    }
}
