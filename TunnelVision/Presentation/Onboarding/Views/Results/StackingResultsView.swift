import SwiftUI

private struct StackingResultsCurrentStepKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var isStackingResultsCurrentStep: Bool {
        get { self[StackingResultsCurrentStepKey.self] }
        set { self[StackingResultsCurrentStepKey.self] = newValue }
    }
}

/// Reusable stacked-card animation with step-by-step CTA progression.
struct StackingResultsView<StepView: View>: View {
    let stepCount: Int
    let intermediateButtonTitle: String
    let finalButtonTitle: String
    let onComplete: () -> Void
    @ViewBuilder let stepView: (Int) -> StepView

    @State private var currentStep = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let stackedTopPositions: [CGFloat] = [140, 110, 90, 70]
    private let centerYRatio: CGFloat = 0.42

    init(
        stepCount: Int,
        intermediateButtonTitle: String = "Continue",
        finalButtonTitle: String = "Continue",
        onComplete: @escaping () -> Void,
        @ViewBuilder stepView: @escaping (Int) -> StepView
    ) {
        self.stepCount = stepCount
        self.intermediateButtonTitle = intermediateButtonTitle
        self.finalButtonTitle = finalButtonTitle
        self.onComplete = onComplete
        self.stepView = stepView
    }

    /// Backward-compatible initializer kept to satisfy stale preview/link artifacts.
    /// The `useSharedActionButton` flag is intentionally ignored.
    init(
        stepCount: Int,
        intermediateButtonTitle: String = "Continue",
        finalButtonTitle: String = "Continue",
        useSharedActionButton: Bool = false,
        onComplete: @escaping () -> Void,
        @ViewBuilder stepView: @escaping (Int) -> StepView
    ) {
        _ = useSharedActionButton
        self.init(
            stepCount: stepCount,
            intermediateButtonTitle: intermediateButtonTitle,
            finalButtonTitle: finalButtonTitle,
            onComplete: onComplete,
            stepView: stepView
        )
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
        if currentStep < stepCount - 1 {
            ctaButton(title: intermediateButtonTitle) {
                currentStep += 1
            }
        } else {
            ctaButton(title: finalButtonTitle, action: onComplete)
        }
    }

    @ViewBuilder
    private func ctaButton(title: String, action: @escaping () -> Void) -> some View {
        if #available(iOS 26.0, *) {
            Button(action: action) {
                Text(title)
                    .font(.headline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .foregroundStyle(.black)
            }
            .buttonStyle(.glassProminent)
            .tint(.white)
        } else {
            Button(action: action) {
                Text(title)
                    .font(.headline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .foregroundStyle(.black)
                    .background(
                        Capsule(style: .continuous)
                            .fill(Color.white)
                    )
            }
            .buttonStyle(.plain)
            .clipShape(Capsule(style: .continuous))
        }
    }
}

#Preview("Stacking Results Demo") {
    ZStack {
        FluidAuroraBackground()

        StackingResultsView(
            stepCount: 4,
            finalButtonTitle: "Start Free Trial",
            onComplete: {}
        ) { step in
            Group {
                switch step {
                case 0:
                    previewStep(
                        title: "TunnelVision is free to use",
                        number: "Try Pro free for 7 days",
                        accentStyle: AnyShapeStyle(.white)
                    )
                case 1:
                    previewStep(
                        title: "Cancel anytime",
                        number: "We'll remind you before trial ends",
                        accentStyle: AnyShapeStyle(.white)
                    )
                case 2:
                    previewStep(
                        title: "One-time offer",
                        number: "50% OFF if you start now",
                        accentStyle: AnyShapeStyle(.orange)
                    )
                default:
                    previewStep(
                        title: "Offer applied",
                        number: "Start your 7-day FREE trial",
                        accentStyle: AnyShapeStyle(.white)
                    )
                }
            }
            .padding(.horizontal, 24)
        }
        .padding(.top, 116)
    }
}

private func previewStep(title: String, number: String, accentStyle: AnyShapeStyle) -> some View {
    VStack(alignment: .leading, spacing: 0) {
        Text(title)
            .font(.body.weight(.medium))
            .foregroundStyle(.gray)
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)

        Text(number)
            .font(.largeTitle.weight(.bold))
            .foregroundStyle(accentStyle)
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
