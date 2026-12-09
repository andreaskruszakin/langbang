import SwiftUI

/// Reviews: a rating, a head count and two reviews. TunnelVision's paywall social proof, with no
/// paywall after it. Every number and review here is a sample (`OnboardingSamples`).
struct ReviewsStep: View {
    var body: some View {
        OnboardingPage(title: OnboardingCopy.Reviews.title) {
            VStack(spacing: 10) {
                HStack(alignment: .top, spacing: LBOnboard.optionGap) {
                    fact(OnboardingSamples.rating, OnboardingSamples.ratingLine, stars: true)
                    fact(OnboardingSamples.learners, OnboardingSamples.learnersLine, stars: false)
                }
                .fixedSize(horizontal: false, vertical: true)
                ForEach(OnboardingSamples.reviews) { review in
                    ReviewCard(review: review)
                }
            }
        }
    }

    private func fact(_ value: String, _ line: String, stars: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(value)
                .font(LBFont.headline(LBOnboard.headline))
                .tracking(-1)
                .monospacedDigit()
            if stars { Stars().padding(.top, 5) }
            Spacer(minLength: 6)
            Text(line)
                .font(.system(size: 13.5))
                .foregroundStyle(LBColor.paperMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(LBColor.paperInk)
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(LBColor.paperCard, in: RoundedRectangle(cornerRadius: LBOnboard.smallCorner, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}
