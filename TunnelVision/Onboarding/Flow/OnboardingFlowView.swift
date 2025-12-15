import SwiftUI

/// Drives the 2-question "Momentum Gap" flow for onboarding.
/// Answers are kept in-memory only (not persisted) per product request.
struct OnboardingFlowView: View {
    enum Step: Int, CaseIterable {
        case question1  // Days followed through
        case question2  // What stops you
        case processing
        case results    // Stacking Bad News → Good News
        case divergence // Compound growth visualization
    }

    /// Transient in-memory answers — never persisted
    struct Answers {
        var daysFollowed: DaysFollowedThrough?
        var blocker: BlockerType?
    }

    var onComplete: () -> Void
    var onClose: (() -> Void)? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var step: Step = .question1
    @State private var answers = Answers()
    @State private var processingProgress: Double = 0
    @State private var processingRun = UUID()

    /// Computed results from transient answers
    private var results: MomentumGapResults {
        MomentumGapResults(
            daysFollowed: answers.daysFollowed ?? .twoToThree,
            blocker: answers.blocker ?? .distracted
        )
    }

    private let horizontalPadding: CGFloat = 20

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Color.black.ignoresSafeArea()

            content
                .padding(.horizontal, step == .divergence ? 0 : horizontalPadding)
                .padding(.top, step == .divergence ? 0 : 24)
        }
        .preferredColorScheme(.dark)
        .animation(.easeInOut(duration: 0.25), value: step)
    }

    @ViewBuilder
    private var content: some View {
        switch step {
        case .question1:
            SelectionStepView<DaysFollowedThrough>(
                title: "How many days this week did you do what you said you'd do?",
                detail: "Be honest. No judgment.",
                selectedOption: $answers.daysFollowed,
                onContinue: { step = .question2 }
            )
        case .question2:
            SelectionStepView<BlockerType>(
                title: "What breaks your momentum most often?",
                detail: "Pick the one that feels most true.",
                selectedOption: $answers.blocker,
                onContinue: startProcessing
            )
        case .processing:
            MomentumProcessingView(progress: processingProgress)
                .id(processingRun)
                .onAppear {
                    if processingProgress == 0 {
                        animateProcessing()
                    }
                }
        case .results:
            if results.isHighPerformer {
                // High performers skip stacking, go straight to celebration
                HighPerformerResultView(onComplete: { step = .divergence })
            } else {
                // Standard flow with stacking animation
                StackingResultsView(results: results, onComplete: { step = .divergence })
            }
        case .divergence:
            DivergenceView(onComplete: onComplete)
        }
    }

    private func startProcessing() {
        processingProgress = 0
        processingRun = UUID()
        step = .processing
    }

    private func animateProcessing() {
        let duration: Double = reduceMotion ? 0.01 : 2.3
        withAnimation(.easeInOut(duration: duration)) {
            processingProgress = 1
        }

        let delay: Double = reduceMotion ? 0.1 : duration + 0.2
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
            if step == .processing {
                step = .results
                processingProgress = 0
            }
        }
    }
}

#Preview {
    OnboardingFlowView(onComplete: {})
}
