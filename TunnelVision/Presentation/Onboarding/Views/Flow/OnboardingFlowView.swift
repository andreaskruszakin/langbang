import SwiftUI

/// Thin coordinator for the first-launch onboarding question flow.
struct OnboardingFlowView: View {
    @Binding private var step: OnboardingFlowStep
    @Binding private var answers: OnboardingFlowAnswers

    var onComplete: (OnboardingAnswerProfile) -> Void
    var onExit: (() -> Void)? = nil

    @State private var topBarFeedbackTrigger = false

    private let horizontalPadding: CGFloat = 20
    private let questionTopInset: CGFloat = 108

    init(
        step: Binding<OnboardingFlowStep>,
        answers: Binding<OnboardingFlowAnswers>,
        onComplete: @escaping (OnboardingAnswerProfile) -> Void,
        onExit: (() -> Void)? = nil
    ) {
        self._step = step
        self._answers = answers
        self.onComplete = onComplete
        self.onExit = onExit
    }

    var body: some View {
        ZStack(alignment: .top) {
            FluidAuroraBackground()

            content
                .padding(.horizontal, step.isQuestion ? horizontalPadding : 0)
                .padding(.top, step.isQuestion ? questionTopInset : 0)

            if step.isQuestion {
                OnboardingQuestionTopBar(
                    progress: topProgress,
                    onBack: handleBack
                )
                .padding(.horizontal, 14)
            }
        }
        .preferredColorScheme(.dark)
        .animation(.easeInOut(duration: 0.25), value: step)
        .sensoryFeedback(.impact(weight: .light), trigger: topBarFeedbackTrigger)
    }

    @ViewBuilder
    private var content: some View {
        switch step {
        case .age:
            AgeQuestionView(
                selectedOption: $answers.ageRange,
                onContinue: { step = .routineSatisfaction }
            )
        case .routineSatisfaction:
            RoutineSatisfactionQuestionView(
                selectedOption: $answers.routineSatisfaction,
                onContinue: { step = .routineInsight }
            )
        case .routineInsight:
            RoutineSatisfactionInsightView(
                routineSatisfaction: answers.routineSatisfaction,
                onContinue: { step = .blocker }
            )
        case .blocker:
            BlockerTypeQuestionView(
                selectedOption: $answers.screenTimeRange,
                onContinue: { step = .habitChange }
            )
        case .habitChange:
            HabitChangeQuestionView(
                selectedOptions: $answers.habitChanges,
                onContinue: { step = .personalization }
            )
        case .personalization:
            PersonalizationSetupView(
                focusAreas: answers.answerProfile.focusAreas,
                screenTimeRange: answers.screenTimeRange,
                onContinue: { step = .screenTimeImpact }
            )
        case .screenTimeImpact:
            ScreenTimeImpactView(
                screenTimeRange: answers.screenTimeRange,
                onContinue: { step = .compoundGrowth }
            )
        case .compoundGrowth:
            CompoundGrowthView {
                onComplete(answers.answerProfile)
            }
        }
    }

    private func handleBack() {
        topBarFeedbackTrigger.toggle()
        switch step {
        case .age:
            onExit?()
        case .routineSatisfaction:
            withAnimation {
                step = .age
            }
        case .routineInsight:
            withAnimation {
                step = .routineSatisfaction
            }
        case .blocker:
            withAnimation {
                step = .routineInsight
            }
        case .habitChange:
            withAnimation {
                step = .blocker
            }
        case .personalization:
            withAnimation {
                step = .habitChange
            }
        case .screenTimeImpact:
            withAnimation {
                step = .personalization
            }
        case .compoundGrowth:
            withAnimation {
                step = .screenTimeImpact
            }
        }
    }

    private var topProgress: CGFloat {
        UnifiedOnboardingProgress.progress(for: step)
    }
}

#Preview {
    OnboardingFlowPreview()
}

private struct OnboardingFlowPreview: View {
    @State private var step: OnboardingFlowStep = .age
    @State private var answers = OnboardingFlowAnswers()

    var body: some View {
        OnboardingFlowView(
            step: $step,
            answers: $answers,
            onComplete: { _ in }
        )
    }
}
