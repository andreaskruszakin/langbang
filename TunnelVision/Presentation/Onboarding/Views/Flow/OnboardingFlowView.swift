import SwiftUI

/// Thin coordinator for the first-launch onboarding question flow.
struct OnboardingFlowView: View {
    var onComplete: (OnboardingAnswerProfile) -> Void
    var onExit: (() -> Void)? = nil

    @State private var step: OnboardingFlowStep = .dayStart
    @State private var answers = OnboardingFlowAnswers()
    @State private var topBarFeedbackTrigger = false

    private let horizontalPadding: CGFloat = 20
    private let questionTopInset: CGFloat = 108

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
        switch step {
        case .dayStart:
            return 0.14
        case .energyWindow:
            return 0.28
        case .routineSatisfaction:
            return 0.42
        case .routineInsight:
            return 0.49
        case .blocker:
            return 0.56
        case .sleepDuration:
            return 0.7
        case .focusArea:
            return 0.84
        case .personalization:
            return 0.94
        case .compoundGrowth:
            return 1.0
        }
    }
}

#Preview {
    OnboardingFlowView(onComplete: { _ in })
}
