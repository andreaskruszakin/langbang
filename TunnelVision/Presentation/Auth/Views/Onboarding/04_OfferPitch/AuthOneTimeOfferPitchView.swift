import SwiftUI

/// Animated one-time-offer pitch shown before the pricing paywall.
struct AuthOneTimeOfferPitchView: View {
    @Environment(AuthFlowManager.self) private var authManager
    private let freeTrialHighlight = LinearGradient(
        colors: [
            .white,
            Color(red: 0.82, green: 0.94, blue: 1),
            Color(red: 0.52, green: 0.85, blue: 1)
        ],
        startPoint: .top,
        endPoint: .bottom
    )

    var body: some View {
        StackingResultsView(
            stepCount: 3,
            finalButtonTitle: "Accept offer",
            onComplete: {
                authManager.continueOnboarding()
            }
        ) { step in
            offerStepContent(for: step)
        }
        .background(FluidAuroraBackground())
        .preferredColorScheme(.dark)
    }

    @ViewBuilder
    private func offerStepContent(for step: Int) -> some View {
        switch step {
        case 0:
            VStack(alignment: .leading, spacing: 8) {
                Text("Your free trial is ready")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.gray)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)

                (
                    Text("Try Pro for ").foregroundStyle(.white)
                    + Text("7 days free! ").foregroundStyle(freeTrialHighlight)
                    + Text("\nNo charge today").foregroundStyle(.white)
                )
                .font(.title.weight(.bold))
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .overlay(alignment: .topTrailing) {
                OneTimeOfferSocialProofCard()
                    .offset(x: -40, y: -200)
                    .allowsHitTesting(false)
            }
            .padding(.horizontal, 24)
        case 1:
            VStack(alignment: .leading, spacing: 8) {
                Text("Free to cancel anytime")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.gray)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)

                (
                    Text("We'll send a reminder ").foregroundStyle(.white)
                    + Text("2 days before").foregroundStyle(freeTrialHighlight)
                    + Text(" your free trial ends").foregroundStyle(.white)
                )
                .font(.title.weight(.bold))
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 24)
        case 2:
            VStack(alignment: .leading, spacing: 8) {
                Text("One-time offer!")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.gray)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Text("50% OFF when you start your free trial now")
                    .font(.title.weight(.bold))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .shadow(color: .white.opacity(0.75), radius: 10, x: 0, y: 0)
                    .shadow(color: .white.opacity(0.45), radius: 22, x: 0, y: 0)
            }
            .padding(.horizontal, 24)
        default:
            EmptyView()
        }
    }
}

private struct OneTimeOfferSocialProofCard: View {
    @Environment(\.isStackingResultsCurrentStep) private var isCurrentStep
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isVisible = false
    private let reviews: [SocialProofReview] = [
        .init(
            title: "Good app",
            metadata: "Sep 7 • wareagle64",
            body: "In 90 days I shipped 3 projects. The streak system works."
        ),
        .init(
            title: "Actually works",
            metadata: "Sep 12 • focuspilot21",
            body: "Tunnelvision made it way easier to block distractions during work sessions. I finally keep my focus streak going every day."
        )
    ]

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(Array(reviews.enumerated()), id: \.offset) { index, review in
                socialProofCard(for: review)
                    .opacity(isVisible ? 1 : 0)
                    .scaleEffect(isVisible ? visibleScale(for: index) : hiddenScale(for: index))
                    .rotationEffect(.degrees(isVisible ? visibleRotation(for: index) : hiddenRotation(for: index)))
                    .offset(x: isVisible ? visibleXOffset(for: index) : hiddenXOffset(for: index),
                            y: isVisible ? visibleYOffset(for: index) : hiddenYOffset(for: index))
                    .blur(radius: isVisible ? 0 : 8)
                    .animation(
                        animation(for: index),
                        value: isVisible
                    )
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
        switch index {
        case 0: return 0.6
        default: return 0.7
        }
    }

    private func hiddenScale(for index: Int) -> CGFloat {
        max(0.5, visibleScale(for: index) - 0.06)
    }

    private func visibleRotation(for index: Int) -> Double {
        switch index {
        case 0: return -4
        default: return -4
        }
    }

    private func hiddenRotation(for index: Int) -> Double {
        visibleRotation(for: index) - 2
    }

    private func visibleXOffset(for index: Int) -> CGFloat {
        switch index {
        case 0: return 74
        default: return -16
        }
    }

    private func hiddenXOffset(for index: Int) -> CGFloat {
        visibleXOffset(for: index) + 12
    }

    private func visibleYOffset(for index: Int) -> CGFloat {
        switch index {
        case 0: return 12
        default: return 356
        }
    }

    private func hiddenYOffset(for index: Int) -> CGFloat {
        visibleYOffset(for: index) + 24
    }

    private func socialProofCard(for review: SocialProofReview) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(review.title)
                .font(.title3.weight(.bold))
                .foregroundStyle(.white)

            (
                Text("★★★★★")
                    .foregroundStyle(.white)
                + Text("  \(review.metadata)")
                    .foregroundStyle(.white.opacity(0.58))
            )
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

        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
            withAnimation(animation) {
                isVisible = shouldShow
            }
        }
    }
}

private struct SocialProofReview {
    let title: String
    let metadata: String
    let body: String
}

#Preview {
    let deps = MockAppContainer()
    AuthOneTimeOfferPitchView()
        .withAppContainer(deps)
}
