import SwiftUI

/// Real post-auth focus-area flow driven by the areas selected in Q5.
/// Each selected area gets a follow-up question and one habit suggestion step.
struct AuthFocusAreaOnboardingFlowView: View {
    @Environment(AuthFlowManager.self) private var authManager

    let factory: PresentationDependencyFactory

    private let horizontalPadding: CGFloat = 20
    private let questionTopInset: CGFloat = 108

    var body: some View {
        ZStack(alignment: .top) {
            FluidAuroraBackground()

            currentStepView
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)

            if !steps.isEmpty {
                AuthOnboardingTopChrome(
                    progress: progress,
                    onBack: handleBack
                )
            }
        }
        .preferredColorScheme(.dark)
        .animation(.easeInOut(duration: 0.25), value: currentStepIndex)
        .task(id: focusAreaKey) {
            guard !steps.isEmpty else {
                authManager.continueOnboarding()
                return
            }

            if currentStepIndex >= steps.count {
                currentStepIndex = max(steps.count - 1, 0)
            }
        }
    }

    // MARK: - Flow State

    private var selectedFocusAreas: [FocusArea] {
        FocusArea.allCases.filter(authManager.sessionData.answerProfile.focusAreas.contains)
    }

    private var steps: [FocusAreaFlowStep] {
        selectedFocusAreas.flatMap { focusArea in
            [.question(focusArea), .suggestion(focusArea)]
        }
    }

    private var focusAreaKey: String {
        selectedFocusAreas.map(\.rawValue).joined(separator: "|")
    }

    private var progress: CGFloat {
        guard !steps.isEmpty else { return UnifiedOnboardingProgress.focusAreaFlowProgress(currentStepIndex: 0, totalSteps: 1) }
        return UnifiedOnboardingProgress.focusAreaFlowProgress(
            currentStepIndex: currentStepIndex,
            totalSteps: steps.count
        )
    }

    private var currentStep: FocusAreaFlowStep? {
        guard steps.indices.contains(currentStepIndex) else { return nil }
        return steps[currentStepIndex]
    }

    private var currentStepIndex: Int {
        get { authManager.sessionData.focusAreaFollowUp.currentStepIndex }
        nonmutating set { authManager.sessionData.focusAreaFollowUp.currentStepIndex = newValue }
    }

    private var exerciseOptions: Binding<Set<ExerciseGoalOption>> {
        Binding(
            get: { authManager.sessionData.focusAreaFollowUp.exerciseGoals },
            set: { authManager.sessionData.focusAreaFollowUp.exerciseGoals = $0 }
        )
    }

    private var dietOptions: Binding<Set<DietNutritionGoalOption>> {
        Binding(
            get: { authManager.sessionData.focusAreaFollowUp.dietGoals },
            set: { authManager.sessionData.focusAreaFollowUp.dietGoals = $0 }
        )
    }

    private var sleepOptions: Binding<Set<SleepChallengeOption>> {
        Binding(
            get: { authManager.sessionData.focusAreaFollowUp.sleepChallenges },
            set: { authManager.sessionData.focusAreaFollowUp.sleepChallenges = $0 }
        )
    }

    private var mindfulnessOption: Binding<MindfulnessTechniqueOption?> {
        Binding(
            get: { authManager.sessionData.focusAreaFollowUp.mindfulnessTechnique },
            set: { authManager.sessionData.focusAreaFollowUp.mindfulnessTechnique = $0 }
        )
    }

    private var focusOption: Binding<FocusScreenGoalOption?> {
        Binding(
            get: { authManager.sessionData.focusAreaFollowUp.focusGoal },
            set: { authManager.sessionData.focusAreaFollowUp.focusGoal = $0 }
        )
    }

    private var addictiveOptions: Binding<Set<AddictiveBehaviorOption>> {
        Binding(
            get: { authManager.sessionData.focusAreaFollowUp.addictiveBehaviors },
            set: { authManager.sessionData.focusAreaFollowUp.addictiveBehaviors = $0 }
        )
    }

    // MARK: - Content

    @ViewBuilder
    private var currentStepView: some View {
        switch currentStep {
        case .question(let focusArea):
            questionStepView(for: focusArea)
                .padding(.horizontal, horizontalPadding)
                .padding(.top, questionTopInset)
                .padding(.bottom, 16)
        case .suggestion(let focusArea):
            suggestionStepView(for: focusArea)
        case nil:
            Color.clear
        }
    }

    @ViewBuilder
    private func questionStepView(for focusArea: FocusArea) -> some View {
        switch focusArea {
        case .exercise:
            ExerciseGoalsQuestionView(
                selectedOptions: exerciseOptions,
                onContinue: advance
            )
        case .health:
            DietNutritionGoalsQuestionView(
                selectedOptions: dietOptions,
                onContinue: advance
            )
        case .sleep:
            SleepChallengesQuestionView(
                selectedOptions: sleepOptions,
                onContinue: advance
            )
        case .learning:
            MindfulnessTechniqueQuestionView(
                selectedOption: mindfulnessOption,
                onContinue: advance
            )
        case .focus:
            FocusScreenHabitsGoalQuestionView(
                selectedOption: focusOption,
                onContinue: advance
            )
        case .dailyLife:
            AddictiveBehaviorsReduceQuestionView(
                selectedOptions: addictiveOptions,
                onContinue: advance
            )
        }
    }

    @ViewBuilder
    private func suggestionStepView(for focusArea: FocusArea) -> some View {
        switch focusArea {
        case .exercise:
            ExerciseHabitSuggestionsView(
                factory: factory,
                selectedGoals: exerciseOptions.wrappedValue,
                onSelectHabit: { _ in advance() },
                onSkip: {
                    authManager.removeSelectedStarterHabit(for: .exercise)
                    advance()
                }
            )
        case .health:
            DietHabitSuggestionsView(
                factory: factory,
                selectedGoals: dietOptions.wrappedValue,
                onSelectHabit: { _ in advance() },
                onSkip: {
                    authManager.removeSelectedStarterHabit(for: .health)
                    advance()
                }
            )
        case .sleep:
            SleepHabitSuggestionsView(
                factory: factory,
                selectedChallenges: sleepOptions.wrappedValue,
                onSelectHabit: { _ in advance() },
                onSkip: {
                    authManager.removeSelectedStarterHabit(for: .sleep)
                    advance()
                }
            )
        case .learning:
            MindfulnessHabitSuggestionsView(
                factory: factory,
                selectedTechnique: mindfulnessOption.wrappedValue,
                onSelectHabit: { _ in advance() },
                onSkip: {
                    authManager.removeSelectedStarterHabit(for: .learning)
                    advance()
                }
            )
        case .focus:
            FocusScreenTimeHabitSuggestionsView(
                factory: factory,
                selectedGoal: focusOption.wrappedValue,
                onSelectHabit: { _ in advance() },
                onSkip: {
                    authManager.removeSelectedStarterHabit(for: .focus)
                    advance()
                }
            )
        case .dailyLife:
            AddictiveBehaviorsHabitSuggestionsView(
                factory: factory,
                selectedBehaviors: addictiveOptions.wrappedValue,
                onSelectHabit: { _ in advance() },
                onSkip: {
                    authManager.removeSelectedStarterHabit(for: .dailyLife)
                    advance()
                }
            )
        }
    }

    // MARK: - Navigation

    private func handleBack() {
        if currentStepIndex == 0 {
            authManager.goBackOnboarding()
            return
        }

        currentStepIndex -= 1
    }

    private func advance() {
        guard currentStepIndex + 1 < steps.count else {
            authManager.continueOnboarding()
            return
        }

        currentStepIndex += 1
    }
}

// MARK: - Models

private enum FocusAreaFlowStep: Equatable {
    case question(FocusArea)
    case suggestion(FocusArea)
}

// MARK: - Top Chrome

private struct AuthOnboardingTopChrome: View {
    let progress: CGFloat
    let onBack: () -> Void

    var body: some View {
        LinearGradient(
            stops: [
                .init(color: .black.opacity(0.98), location: 0.0),
                .init(color: .black.opacity(0.9), location: 0.38),
                .init(color: .black.opacity(0.0), location: 1.0)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
        .frame(height: 170)
        .ignoresSafeArea(edges: .top)
        .overlay(alignment: .top) {
            OnboardingQuestionTopBar(
                progress: progress,
                onBack: onBack
            )
            .padding(.horizontal, 14)
            .padding(.bottom, 12)
        }
    }
}

// MARK: - Previews

#Preview("Auth Focus-Area Flow") {
    let deps = MockAppContainer()
    deps.observableAuthFlowManager.currentState = .profileGravity
    deps.observableAuthFlowManager.sessionData.answerProfile = OnboardingAnswerProfile(
        focusAreas: [.exercise, .sleep, .health]
    )

    return AuthFocusAreaOnboardingFlowView(factory: deps)
        .withAppContainer(deps)
}
