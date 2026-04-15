import CoreGraphics

/// Shared progress mapping so pre-auth onboarding and post-auth onboarding
/// read as one continuous journey instead of two separate flows.
enum UnifiedOnboardingProgress {
    private static let questionRange: ClosedRange<CGFloat> = 0.12...1.0
    private static let focusAreaRange: ClosedRange<CGFloat> = 0.76...0.88

    static let signup: CGFloat = 1.0
    static let username: CGFloat = 0.70
    static let starterPlan: CGFloat = 0.92
    static let freeTrial: CGFloat = 0.95
    static let paywall: CGFloat = 0.975
    static let notifications: CGFloat = 0.99
    static let streak: CGFloat = 1.0

    static func progress(for step: OnboardingFlowStep) -> CGFloat {
        return interpolatedProgress(
            index: step.rawValue,
            totalCount: OnboardingFlowStep.allCases.count,
            in: questionRange
        )
    }

    static func focusAreaFlowProgress(currentStepIndex: Int, totalSteps: Int) -> CGFloat {
        interpolatedProgress(
            index: currentStepIndex,
            totalCount: totalSteps,
            in: focusAreaRange
        )
    }

    private static func interpolatedProgress(
        index: Int,
        totalCount: Int,
        in range: ClosedRange<CGFloat>
    ) -> CGFloat {
        guard totalCount > 1 else { return range.upperBound }
        let clampedIndex = max(0, min(index, totalCount - 1))
        let fraction = CGFloat(clampedIndex) / CGFloat(totalCount - 1)
        return range.lowerBound + ((range.upperBound - range.lowerBound) * fraction)
    }
}
