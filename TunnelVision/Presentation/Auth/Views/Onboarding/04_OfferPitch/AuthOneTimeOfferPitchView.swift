import SwiftUI

/// Animated one-time-offer pitch shown before the pricing paywall.
struct AuthOneTimeOfferPitchView: View {
    @Environment(AuthFlowManager.self) private var authManager
    @State private var viewModel: AuthOneTimeOfferPaywallViewModel
    private let freeTrialHighlight = LinearGradient(
        colors: [
            .white,
            Color(red: 0.82, green: 0.94, blue: 1),
            Color(red: 0.52, green: 0.85, blue: 1)
        ],
        startPoint: .top,
        endPoint: .bottom
    )
    private let isRunningPreview = ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1"

    @MainActor
    init(factory: PresentationDependencyFactory) {
        _viewModel = State(initialValue: factory.paywall.makeAuthOneTimeOfferPaywallViewModel())
    }

    var body: some View {
        OfferPitchStackedStepsView(
            stepCount: 2,
            finalButtonTitle: "Accept offer",
            firstStepCTA: { step, action in
                firstStepCTA(step: step, action: action)
            },
            onComplete: {
                authManager.continueOnboarding()
            }
        ) { step in
            offerStepContent(for: step)
        }
        .background(FluidAuroraBackground())
        .preferredColorScheme(.dark)
        .onAppear {
            viewModel.loadProductsIfNeeded()
        }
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

                let step0part1 = Text("We want you to ").foregroundStyle(.white)
                let step0part2 = Text("try Tunneivision for free").foregroundStyle(freeTrialHighlight)
                Text("\(step0part1)\(step0part2)")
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

                let step1part1 = Text("We'll send a reminder ").foregroundStyle(.white)
                let step1part2 = Text("2 days before").foregroundStyle(freeTrialHighlight)
                let step1part3 = Text(" your free trial ends").foregroundStyle(.white)
                Text("\(step1part1)\(step1part2)\(step1part3)")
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

    private func pitchButtonTitle(for step: Int) -> String {
        if step == 1 {
            return "Continue for free"
        }

        if isRunningPreview, viewModel.trialPriceText == PaywallPricingFallback.unavailable {
            return "Try for $0.00"
        }
        return viewModel.pitchCTATitle
    }

    private var pitchButtonSubtitle: String {
        if isRunningPreview, viewModel.yearlyPriceText == PaywallPricingFallback.unavailable {
            return "7 days free, then $29.99 per year ($2.50/mo)"
        }
        return viewModel.pitchCTASubtitle
    }

    private func firstStepCTA(step: Int, action: @escaping () -> Void) -> some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "checkmark.shield.fill")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)

                Text("NO PAYMENT DUE NOW")
                    .font(.footnote.weight(.black))
                    .foregroundStyle(.white.opacity(0.88))
                    .tracking(0.6)
            }
            .frame(maxWidth: .infinity)

            Button(action: action) {
                Text(pitchButtonTitle(for: step))
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
            }
            .modifier(OfferPitchPrimaryButtonStyle())

            Text(pitchButtonSubtitle)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.white.opacity(0.62))
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
        }
    }
}

private struct OfferPitchPrimaryButtonStyle: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content
                .buttonStyle(.glassProminent)
                .tint(.white)
        } else {
            content
                .background(
                    Capsule(style: .continuous)
                        .fill(Color.white)
                )
                .buttonStyle(.plain)
                .clipShape(Capsule(style: .continuous))
        }
    }
}

private struct OfferPitchStackedStepsView<StepView: View, FirstStepCTA: View>: View {
    let stepCount: Int
    let intermediateButtonTitle: String
    let finalButtonTitle: String
    let onComplete: () -> Void
    @ViewBuilder let firstStepCTA: (Int, @escaping () -> Void) -> FirstStepCTA
    @ViewBuilder let stepView: (Int) -> StepView

    @State private var currentStep = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let stackedTopPositions: [CGFloat] = [140, 110, 90, 70]
    private let centerYRatio: CGFloat = 0.42

    init(
        stepCount: Int,
        intermediateButtonTitle: String = "Continue",
        finalButtonTitle: String = "Continue",
        @ViewBuilder firstStepCTA: @escaping (Int, @escaping () -> Void) -> FirstStepCTA,
        onComplete: @escaping () -> Void,
        @ViewBuilder stepView: @escaping (Int) -> StepView
    ) {
        self.stepCount = stepCount
        self.intermediateButtonTitle = intermediateButtonTitle
        self.finalButtonTitle = finalButtonTitle
        self.firstStepCTA = firstStepCTA
        self.onComplete = onComplete
        self.stepView = stepView
    }

    var body: some View {
        GeometryReader { geometry in
            let centerY = geometry.size.height * centerYRatio

            ZStack {
                ForEach(0..<stepCount, id: \.self) { step in
                    stepView(step)
                        .environment(\.isStackingResultsCurrentStep, step == currentStep)
                        .scaleEffect(scaleFor(step: step))
                        .opacity(opacityFor(step: step))
                        .blur(radius: blurFor(step: step))
                        .position(
                            x: geometry.size.width / 2,
                            y: positionFor(step: step, centerY: centerY)
                        )
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .safeAreaInset(edge: .bottom) {
            ctaSection
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
                .background(
                    LinearGradient(
                        colors: [.black.opacity(0), .black, .black],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .ignoresSafeArea()
                )
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.8), value: currentStep)
    }

    private func scaleFor(step: Int) -> CGFloat {
        if step > currentStep { return 0.9 }
        if step == currentStep { return 1.0 }

        let depth = currentStep - step
        switch depth {
        case 1: return 0.4
        case 2: return 0.3
        default: return 0.2
        }
    }

    private func opacityFor(step: Int) -> Double {
        if step > currentStep { return 0.0 }
        if step == currentStep { return 1.0 }

        let depth = currentStep - step
        switch depth {
        case 1: return 0.4
        case 2: return 0.3
        default: return 0.2
        }
    }

    private func blurFor(step: Int) -> CGFloat {
        if step >= currentStep { return 0 }
        return CGFloat(currentStep - step) * 2
    }

    private func positionFor(step: Int, centerY: CGFloat) -> CGFloat {
        if step >= currentStep { return centerY }

        let depth = currentStep - step - 1
        let index = min(depth, stackedTopPositions.count - 1)
        return stackedTopPositions[index]
    }

    @ViewBuilder
    private var ctaSection: some View {
        firstStepCTA(currentStep) {
            if currentStep < stepCount - 1 {
                currentStep += 1
            } else {
                onComplete()
            }
        }
    }
}

private struct OneTimeOfferSocialProofCard: View {
    @Environment(\.isStackingResultsCurrentStep) private var isCurrentStep
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isVisible = false
    private let reviews: [SocialProofReview] = [
        .init(
            title: "Finally ",
            metadata: "Dec 20 • Cheybug22",
            body: "keeps me off instagram fr. finally stopped the doomscrolling, my friends hold the keys to my limits now and it sticks"
        ),
        .init(
            title: "Actually works",
            metadata: "Sep 12 • focuspilot21",
            body: "Daily limits I can’t just disable on a whim. My habits stuck for the first time ever."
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

private struct SocialProofReview {
    let title: String
    let metadata: String
    let body: String
}

#Preview {
    let deps = MockAppContainer()
    AuthOneTimeOfferPitchView(factory: deps)
        .withAppContainer(deps)
}
