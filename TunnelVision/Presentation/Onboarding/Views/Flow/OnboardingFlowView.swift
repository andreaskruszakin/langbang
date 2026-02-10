import SwiftUI

/// Drives the onboarding question flow.
/// Answers are kept in-memory only (not persisted).
struct OnboardingFlowView: View {
    enum Step: Int, CaseIterable {
        case question1      // Routine satisfaction
        case question2      // What gets in the way
        case compoundGrowth // Animated growth visualization -> Consistency (internal)
    }

    /// Transient in-memory answers — never persisted
    struct Answers {
        var routineSatisfaction: RoutineSatisfaction?
        var blocker: BlockerType?
    }

    var onComplete: () -> Void
    var onClose: (() -> Void)? = nil

    @State private var step: Step = .question1
    @State private var answers = Answers()
    @State private var skipTapFeedbackTrigger = false

    private let horizontalPadding: CGFloat = 20

    var body: some View {
        ZStack(alignment: .topTrailing) {
            AppBackground()

            content
                .padding(.horizontal, shouldApplyPadding ? horizontalPadding : 0)
                .padding(.top, shouldApplyPadding ? 24 : 0)
            
            Button {
                    skipTapFeedbackTrigger.toggle()
                    
                    if step == .question1 || step == .question2 {
                        withAnimation {
                            step = .compoundGrowth
                        }
                    } else if step == .compoundGrowth {
                        onComplete()
                    }
                } label: {
                    Text("Skip")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(.white.opacity(0.5))
                        .padding(16)
                }
            .sensoryFeedback(.impact(weight: .light), trigger: skipTapFeedbackTrigger)
        }
        .preferredColorScheme(.dark)
        .animation(.easeInOut(duration: 0.25), value: step)
    }
    
    private var shouldApplyPadding: Bool {
        step == .question1 || step == .question2
    }

    @ViewBuilder
    private var content: some View {
        switch step {
        case .question1:
            SelectionStepView<RoutineSatisfaction>(
                title: "How satisfied are you with\nyour daily routines?",
                selectedOption: $answers.routineSatisfaction,
                onContinue: { step = .question2 }
            )
        case .question2:
            SelectionStepView<BlockerType>(
                title: "What usually gets in the way?",
                selectedOption: $answers.blocker,
                onContinue: { step = .compoundGrowth }
            )
        case .compoundGrowth:
            CompoundGrowthView(onContinue: onComplete)
        }
    }
}

#Preview {
    OnboardingFlowView(onComplete: {})
}
