import SwiftUI

/// Fake post-auth onboarding flow used for local previews.
/// Lets us test username -> focus follow-up -> habit suggestions -> starter plan -> end screens.
private struct AuthPostAuthFakeOnboardingPreviewFlow: View {
    private enum PreviewStep: Int, CaseIterable, Identifiable {
        case username
        case followUpQuestion
        case habitSuggestions
        case starterPlan
        case offerPitch
        case paywall
        case notifications
        case streak
        case done

        var id: Int { rawValue }
    }

    private enum FocusTrack: String, CaseIterable, Identifiable {
        case exercise = "Exercise"
        case diet = "Diet"
        case sleep = "Sleep"
        case mindfulness = "Mindfulness"
        case focus = "Focus"
        case addictive = "Addictive"

        var id: String { rawValue }
    }

    private let factory: PresentationDependencyFactory
    @State private var step: PreviewStep
    @State private var track: FocusTrack
    @State private var username: String = "focuspilot"

    @State private var exerciseOptions: Set<ExerciseGoalOption> = [.buildMuscle]
    @State private var dietOptions: Set<DietNutritionGoalOption> = [.fewerCalories]
    @State private var sleepOptions: Set<SleepChallengeOption> = [.wakeTooEarly]
    @State private var mindfulnessOption: MindfulnessTechniqueOption? = .meditation
    @State private var focusOption: FocusScreenGoalOption? = .reduceSocialMedia
    @State private var addictiveOptions: Set<AddictiveBehaviorOption> = [.socialMedia]

    init(
        factory: PresentationDependencyFactory,
        initialStepIndex: Int = 0,
        initialTrackIndex: Int = 0
    ) {
        self.factory = factory
        let resolvedStep = PreviewStep(rawValue: initialStepIndex) ?? .username
        let tracks = FocusTrack.allCases
        let resolvedTrack = tracks.indices.contains(initialTrackIndex) ? tracks[initialTrackIndex] : .exercise
        _step = State(initialValue: resolvedStep)
        _track = State(initialValue: resolvedTrack)
    }

    var body: some View {
        currentStepView
            .id(step.id)
        .animation(.easeInOut(duration: 0.22), value: step)
        .preferredColorScheme(.dark)
    }

    @ViewBuilder
    private var currentStepView: some View {
        switch step {
        case .username:
            previewUsernameStep
        case .followUpQuestion:
            focusTrackScaffold {
                followUpQuestionStep
            }
        case .habitSuggestions:
            focusTrackScaffold(horizontalPadding: 0) {
                habitSuggestionStep
            }
        case .starterPlan:
            AuthStarterPlanView()
        case .offerPitch:
            AuthOneTimeOfferPitchView(factory: factory)
        case .paywall:
            AuthPaywallView(factory: factory, isOnboarding: true)
        case .notifications:
            AuthNotificationView(factory: factory)
        case .streak:
            AuthStreakStartView()
        case .done:
            doneStep
        }
    }

    private var previewUsernameStep: some View {
        ScrollView {
            VStack(spacing: 40) {
                CenteredHeader(
                    headline: "What should we call you?",
                    subtitle: "Choose a unique username for the community."
                )

                StyledTextField(
                    placeholder: "Your Username",
                    text: $username
                )
            }
            .padding(.horizontal, AuthStyles.horizontalPadding)
            .padding(.top, 40)
            .frame(maxWidth: .infinity, alignment: .top)
        }
        .scrollDisabled(true)
        .authBackground()
        .safeAreaInset(edge: .bottom) {
            ActionButton(
                title: "Continue",
                isDisabled: username.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ) {
                moveForward()
            }
            .padding(.horizontal, AuthStyles.horizontalPadding)
            .padding(.bottom, 8)
            .background(Color.black)
        }
    }

    private var doneStep: some View {
        ZStack {
            FluidAuroraBackground()

            VStack(spacing: 14) {
                Text("Preview Complete")
                    .font(.title.bold())
                    .foregroundStyle(.white)

                Text("Select another preview variant in Xcode to test a different focus track.")
                    .font(.body)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.white.opacity(0.72))
                    .padding(.horizontal, 24)
            }
        }
    }

    @ViewBuilder
    private var followUpQuestionStep: some View {
        switch track {
        case .exercise:
            ExerciseGoalsQuestionView(
                selectedOptions: $exerciseOptions,
                onContinue: moveForward
            )
        case .diet:
            DietNutritionGoalsQuestionView(
                selectedOptions: $dietOptions,
                onContinue: moveForward
            )
        case .sleep:
            SleepChallengesQuestionView(
                selectedOptions: $sleepOptions,
                onContinue: moveForward
            )
        case .mindfulness:
            MindfulnessTechniqueQuestionView(
                selectedOption: $mindfulnessOption,
                onContinue: moveForward
            )
        case .focus:
            FocusScreenHabitsGoalQuestionView(
                selectedOption: $focusOption,
                onContinue: moveForward
            )
        case .addictive:
            AddictiveBehaviorsReduceQuestionView(
                selectedOptions: $addictiveOptions,
                onContinue: moveForward
            )
        }
    }

    @ViewBuilder
    private var habitSuggestionStep: some View {
        switch track {
        case .exercise:
            ExerciseHabitSuggestionsView(
                factory: factory,
                selectedGoals: exerciseOptions,
                onSelectHabit: { _ in moveForward() },
                onSkip: moveForward
            )
        case .diet:
            DietHabitSuggestionsView(
                factory: factory,
                selectedGoals: dietOptions,
                onSelectHabit: { _ in moveForward() },
                onSkip: moveForward
            )
        case .sleep:
            SleepHabitSuggestionsView(
                factory: factory,
                selectedChallenges: sleepOptions,
                onSelectHabit: { _ in moveForward() },
                onSkip: moveForward
            )
        case .mindfulness:
            MindfulnessHabitSuggestionsView(
                factory: factory,
                selectedTechnique: mindfulnessOption,
                onSelectHabit: { _ in moveForward() },
                onSkip: moveForward
            )
        case .focus:
            FocusScreenTimeHabitSuggestionsView(
                factory: factory,
                selectedGoal: focusOption,
                onSelectHabit: { _ in moveForward() },
                onSkip: moveForward
            )
        case .addictive:
            AddictiveBehaviorsHabitSuggestionsView(
                factory: factory,
                selectedBehaviors: addictiveOptions,
                onSelectHabit: { _ in moveForward() },
                onSkip: moveForward
            )
        }
    }

    @ViewBuilder
    private func focusTrackScaffold<Content: View>(
        horizontalPadding: CGFloat = 20,
        @ViewBuilder _ content: () -> Content
    ) -> some View {
        ZStack(alignment: .top) {
            FluidAuroraBackground()
            content()
                .padding(.horizontal, horizontalPadding)
                .safeAreaPadding(.top, 16)
        }
    }

    private func moveForward() {
        guard let next = PreviewStep(rawValue: step.rawValue + 1) else { return }
        step = next
    }
}

#Preview("Post-Auth Fake Onboarding (Username → End)") {
    let deps = MockAppContainer()
    AuthPostAuthFakeOnboardingPreviewFlow(factory: deps)
        .withAppContainer(deps)
}

#Preview("Follow-Up Question · Exercise") {
    let deps = MockAppContainer()
    AuthPostAuthFakeOnboardingPreviewFlow(
        factory: deps,
        initialStepIndex: 1,
        initialTrackIndex: 0
    )
    .withAppContainer(deps)
}

#Preview("Follow-Up Question · Diet") {
    let deps = MockAppContainer()
    AuthPostAuthFakeOnboardingPreviewFlow(
        factory: deps,
        initialStepIndex: 1,
        initialTrackIndex: 1
    )
    .withAppContainer(deps)
}

#Preview("Follow-Up Question · Sleep") {
    let deps = MockAppContainer()
    AuthPostAuthFakeOnboardingPreviewFlow(
        factory: deps,
        initialStepIndex: 1,
        initialTrackIndex: 2
    )
    .withAppContainer(deps)
}

#Preview("Follow-Up Question · Mindfulness") {
    let deps = MockAppContainer()
    AuthPostAuthFakeOnboardingPreviewFlow(
        factory: deps,
        initialStepIndex: 1,
        initialTrackIndex: 3
    )
    .withAppContainer(deps)
}

#Preview("Follow-Up Question · Focus") {
    let deps = MockAppContainer()
    AuthPostAuthFakeOnboardingPreviewFlow(
        factory: deps,
        initialStepIndex: 1,
        initialTrackIndex: 4
    )
    .withAppContainer(deps)
}

#Preview("Follow-Up Question · Addictive") {
    let deps = MockAppContainer()
    AuthPostAuthFakeOnboardingPreviewFlow(
        factory: deps,
        initialStepIndex: 1,
        initialTrackIndex: 5
    )
    .withAppContainer(deps)
}

#Preview("Habit Suggestions · Exercise") {
    let deps = MockAppContainer()
    AuthPostAuthFakeOnboardingPreviewFlow(
        factory: deps,
        initialStepIndex: 2,
        initialTrackIndex: 0
    )
    .withAppContainer(deps)
}

#Preview("Habit Suggestions · Diet") {
    let deps = MockAppContainer()
    AuthPostAuthFakeOnboardingPreviewFlow(
        factory: deps,
        initialStepIndex: 2,
        initialTrackIndex: 1
    )
    .withAppContainer(deps)
}

#Preview("Habit Suggestions · Sleep") {
    let deps = MockAppContainer()
    AuthPostAuthFakeOnboardingPreviewFlow(
        factory: deps,
        initialStepIndex: 2,
        initialTrackIndex: 2
    )
    .withAppContainer(deps)
}

#Preview("Habit Suggestions · Mindfulness") {
    let deps = MockAppContainer()
    AuthPostAuthFakeOnboardingPreviewFlow(
        factory: deps,
        initialStepIndex: 2,
        initialTrackIndex: 3
    )
    .withAppContainer(deps)
}

#Preview("Habit Suggestions · Focus") {
    let deps = MockAppContainer()
    AuthPostAuthFakeOnboardingPreviewFlow(
        factory: deps,
        initialStepIndex: 2,
        initialTrackIndex: 4
    )
    .withAppContainer(deps)
}

#Preview("Habit Suggestions · Addictive") {
    let deps = MockAppContainer()
    AuthPostAuthFakeOnboardingPreviewFlow(
        factory: deps,
        initialStepIndex: 2,
        initialTrackIndex: 5
    )
    .withAppContainer(deps)
}

#Preview("Starter Plan") {
    let deps = MockAppContainer()
    deps.observableAuthFlowManager.sessionData.selectedStarterHabits = [
        OnboardingSelectedHabit(title: "50 Pushups", emoji: "💪", focusArea: .exercise),
        OnboardingSelectedHabit(title: "No blue light after 8pm", emoji: "📱", focusArea: .sleep)
    ]

    return AuthPostAuthFakeOnboardingPreviewFlow(
        factory: deps,
        initialStepIndex: 3
    )
    .withAppContainer(deps)
}
