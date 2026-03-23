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
        case .dayStart:
            DayStartQuestionView(
                selectedTime: $answers.dayStartTime,
                onContinue: { step = .energyWindow }
            )
        case .energyWindow:
            EnergyWindowQuestionView(
                selectedOption: $answers.energyWindow,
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
                selectedOptions: $answers.blockers,
                onContinue: { step = .sleepDuration }
            )
        case .sleepDuration:
            SleepDurationQuestionView(
                selectedOption: $answers.sleepDuration,
                onContinue: { step = .focusArea }
            )
        case .focusArea:
            FocusAreaQuestionView(
                selectedOptions: $answers.focusAreas,
                onContinue: { step = .personalization }
            )
        case .personalization:
            PersonalizationSetupView(
                focusAreas: answers.focusAreas,
                blockers: answers.blockers,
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
        case .dayStart:
            onExit?()
        case .energyWindow:
            withAnimation {
                step = .dayStart
            }
        case .routineInsight:
            withAnimation {
                step = .routineSatisfaction
            }
        case .blocker:
            withAnimation {
                step = .routineInsight
            }
        case .sleepDuration:
            withAnimation {
                step = .blocker
            }
        case .focusArea:
            withAnimation {
                step = .sleepDuration
            }
        case .personalization:
            withAnimation {
                step = .focusArea
            }
        case .routineSatisfaction:
            withAnimation {
                step = .energyWindow
            }
        case .compoundGrowth:
            withAnimation {
                step = .personalization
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
    @State private var step: OnboardingFlowStep = .dayStart
    @State private var answers = OnboardingFlowAnswers()

    var body: some View {
        OnboardingFlowView(
            step: $step,
            answers: $answers,
            onComplete: { _ in }
        )
    }
}
