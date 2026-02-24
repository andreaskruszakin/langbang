import Foundation

/// Canonical answers captured from the first-launch onboarding questions.
struct OnboardingAnswerProfile: Equatable, Sendable {
    var energyWindow: EnergyWindow?
    var routineSatisfaction: RoutineSatisfaction?
    var blockers: Set<BlockerType>
    var sleepDuration: SleepDuration?
    var focusAreas: Set<FocusArea>

    init(
        energyWindow: EnergyWindow? = nil,
        routineSatisfaction: RoutineSatisfaction? = nil,
        blockers: Set<BlockerType> = [],
        sleepDuration: SleepDuration? = nil,
        focusAreas: Set<FocusArea> = []
    ) {
        self.energyWindow = energyWindow
        self.routineSatisfaction = routineSatisfaction
        self.blockers = blockers
        self.sleepDuration = sleepDuration
        self.focusAreas = focusAreas
    }

    var isEmpty: Bool {
        energyWindow == nil &&
        routineSatisfaction == nil &&
        blockers.isEmpty &&
        sleepDuration == nil &&
        focusAreas.isEmpty
    }
}
