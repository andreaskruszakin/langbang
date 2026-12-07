import SwiftUI

/// Interstitial pitch shown after routine satisfaction, before blocker selection.
struct RoutineSatisfactionInsightView: View {
    let routineSatisfaction: RoutineSatisfaction?
    var onContinue: () -> Void
    private let offerHighlightGradient = LinearGradient(
        colors: [
            .white,
            DSColors.auroraIce,
            Color(red: 0.52, green: 0.85, blue: 1)
        ],
        startPoint: .top,
        endPoint: .bottom
    )
    private let motivationFadeGradient = LinearGradient(
        colors: [
            .white,
            Color(white: 0.82),
            Color(white: 0.68)
        ],
        startPoint: .leading,
        endPoint: .trailing
    )

    var body: some View {
        StackingResultsView(
            stepCount: stepCount,
            onComplete: onContinue
        ) { step in
            stepContent(for: step)
        }
        .preferredColorScheme(.dark)
    }

    @ViewBuilder
    private func stepContent(for step: Int) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if let header = headerText(for: step) {
                Text(header)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.gray)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            bodyTextView(for: step)
                .font(.title.weight(.bold))
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 24)
        .overlay(alignment: .topTrailing) {
            if shouldShowSocialProof(for: step) {
                RoutineInsightSocialProofCard()
                    .offset(x: -34, y: -190)
                    .allowsHitTesting(false)
            }
        }
        // The review card is pinned at a fixed offset above the copy, so on that step neither may
        // grow past the default size, where the copy would start running under the card.
        .dynamicTypeSize(
            shouldShowSocialProof(for: step)
                ? DynamicTypeSize.xSmall...DynamicTypeSize.large
                : DynamicTypeSize.xSmall...DynamicTypeSize.accessibility5
        )
    }

    private var stepCount: Int {
        isMostlyConsistent ? 1 : 2
    }

    private var isMostlyConsistent: Bool {
        routineSatisfaction == .solid
    }

    private func headerText(for step: Int) -> String? {
        if isMostlyConsistent {
            return "Fantastic!"
        }

        switch step {
        case 0:
            return "You're not alone."
        case 1:
            return "Good news."
        default:
            return nil
        }
    }

    private func bodyTextView(for step: Int) -> Text {
        if isMostlyConsistent {
            return
                Text("TunnelVision helps you keep that structure in place when ")
                .foregroundStyle(.white)
                + Text("distractions start competing for your attention.")
                .foregroundStyle(offerHighlightGradient)
        }

        switch step {
        case 0:
            return
                Text("Many people struggle with habits because ")
                .foregroundStyle(.white)
                + Text("distractions win.")
                .foregroundStyle(motivationFadeGradient)
        case 1:
            return
                Text("TunnelVision helps you with this")
                .foregroundStyle(offerHighlightGradient)
        default:
            return Text("")
        }
    }

    private func shouldShowSocialProof(for step: Int) -> Bool {
        if isMostlyConsistent {
            return step == 0
        }

        return step == 1
    }
}

private struct RoutineInsightSocialProofCard: View {
    @Environment(\.isStackingResultsCurrentStep) private var isCurrentStep
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isVisible = false

    private let reviews: [RoutineInsightReview] = [
        .init(
            title: "Actually helped",
            metadata: "Sep 12 • focuspilot21",
            body: "Keeps you accountable, keeps you off Instagram. Thank you for helping me end my doom scrolling. My friends have full control of my screen time, and I like that."
        ),
        .init(
            title: "Less mindless scrolling",
            metadata: "Oct 3 • dailyreset",
            body: "I finally stop opening the same distracting apps without thinking."
        )
    ]

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(Array(reviews.enumerated()), id: \.offset) { index, review in
                socialProofCard(for: review)
                    .opacity(isVisible ? 1 : 0)
                    .scaleEffect(isVisible ? visibleScale(for: index) : hiddenScale(for: index))
                    .rotationEffect(.degrees(isVisible ? visibleRotation(for: index) : hiddenRotation(for: index)))
                    .offset(
                        x: isVisible ? visibleXOffset(for: index) : hiddenXOffset(for: index),
                        y: isVisible ? visibleYOffset(for: index) : hiddenYOffset(for: index)
                    )
                    .blur(radius: isVisible ? 0 : 8)
                    .animation(animation(for: index), value: isVisible)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onAppear {
            updateVisibility(isCurrentStep, delayed: true)
        }
        .onChange(of: isCurrentStep) { _, newValue in
            updateVisibility(newValue, delayed: false)
        }
    }

    private func visibleScale(for index: Int) -> CGFloat {
        index == 0 ? 0.6 : 0.7
    }

    private func hiddenScale(for index: Int) -> CGFloat {
        max(0.5, visibleScale(for: index) - 0.06)
    }

    private func visibleRotation(for index: Int) -> Double {
        index == 0 ? -4 : -4
    }

    private func hiddenRotation(for index: Int) -> Double {
        visibleRotation(for: index) - 2
    }

    private func visibleXOffset(for index: Int) -> CGFloat {
        index == 0 ? 74 : -16
    }

    private func hiddenXOffset(for index: Int) -> CGFloat {
        visibleXOffset(for: index) + 12
    }

    private func visibleYOffset(for index: Int) -> CGFloat {
        index == 0 ? -90 : 410
    }

    private func hiddenYOffset(for index: Int) -> CGFloat {
        visibleYOffset(for: index) + 24
    }

    private func socialProofCard(for review: RoutineInsightReview) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(review.title)
                .font(.title3.weight(.bold))
                .foregroundStyle(.white)

            let starsPart = Text("★★★★★")
                .foregroundStyle(.white)
            let metadataPart = Text("  \(review.metadata)")
                .foregroundStyle(.white.opacity(0.58))
            Text("\(starsPart)\(metadataPart)")
                .font(.headline.weight(.semibold))
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)

            Text(review.body)
                .font(.title3.weight(.semibold))
                .foregroundStyle(.white.opacity(0.72))
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(.white.opacity(0.1))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .strokeBorder(.white.opacity(0.08), lineWidth: 1)
        )
        .clipShape(.rect(cornerRadius: 26))
        .shadow(color: .black.opacity(0.35), radius: 18, x: 0, y: 10)
    }

    private func animation(for index: Int) -> Animation? {
        if reduceMotion {
            return nil
        }

        if isVisible {
            return .spring(response: 0.6, dampingFraction: 0.82)
                .delay(0.05 + (Double(index) * 0.08))
        } else {
            return .easeInOut(duration: 0.24)
        }
    }

    private func updateVisibility(_ shouldShow: Bool, delayed: Bool) {
        if reduceMotion {
            isVisible = shouldShow
            return
        }

        let delay = (shouldShow && delayed) ? 0.18 : 0
        let animation: Animation = shouldShow
            ? .spring(response: 0.6, dampingFraction: 0.82)
            : .easeInOut(duration: 0.24)

        Task { @MainActor in
            try? await Task.sleep(for: .seconds(delay))
            withAnimation(animation) {
                isVisible = shouldShow
            }
        }
    }
}

private struct RoutineInsightReview {
    let title: String
    let metadata: String
    let body: String
}

#Preview {
    RoutineSatisfactionInsightView(
        routineSatisfaction: .chaotic,
        onContinue: {}
    )
}
