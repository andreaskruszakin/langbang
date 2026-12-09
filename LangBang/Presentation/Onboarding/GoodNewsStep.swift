import SwiftUI

/// Good news: a small card sits behind, already shrunk and faded, as the big card drops in from
/// 70 points above, slightly oversized, and lands with a thud. Bang perches on its top right corner.
/// Then two reviews slide in from the left and the right, 160 ms apart, and rest tilted. Under
/// Reduce Motion everything fades in where it rests.
struct GoodNewsStep: View {
    /// "It's getting serious" on Level gets its own small card.
    let serious: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var landed = false
    @State private var reviewsIn = false

    /// Each review's resting tilt.
    private let tilts: [Double] = [-3, 2]

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                ZStack(alignment: .top) {
                    smallCard
                        .onboardingRise(0)
                    bigCard.padding(.top, 48)
                }
                VStack(spacing: 14) {
                    ForEach(Array(OnboardingSamples.goodNews.enumerated()), id: \.element.id) { offset, review in
                        ReviewCard(review: review)
                            .padding(.leading, offset == 0 ? 0 : 22)
                            .padding(.trailing, offset == 0 ? 18 : 0)
                            .modifier(SlideIn(shown: reviewsIn, fromLeft: offset == 0, restingTilt: tilts[offset % tilts.count],
                                              delay: Double(offset) * LBMotion.reviewGap, still: reduceMotion))
                    }
                }
                .padding(.top, 40)
            }
            .padding(.horizontal, LBOnboard.gutter)
            .padding(.top, LBOnboard.Place.newsTop)
            .padding(.bottom, LBOnboard.gutter)
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        .task { await play() }
    }

    private var smallCard: some View {
        Text(serious ? OnboardingCopy.GoodNews.smallSerious : OnboardingCopy.GoodNews.small)
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(LBColor.paperInk)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 18)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity)
            .background(LBColor.paperCard, in: RoundedRectangle(cornerRadius: LBOnboard.cardCorner, style: .continuous))
            .padding(.horizontal, 44)
            .scaleEffect(0.9, anchor: .top)
            .opacity(0.5)
    }

    private var bigCard: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(OnboardingCopy.GoodNews.lead)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(LBColor.paperMuted)
            Text("\(OnboardingCopy.GoodNews.line.0)\(Text(OnboardingCopy.GoodNews.line.1).foregroundStyle(LBColor.accent))")
                .font(LBFont.headline(27))
                .tracking(-0.54)
                .foregroundStyle(LBColor.paperInk)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.trailing, 40)
                .accessibilityAddTraits(.isHeader)
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(LBColor.paperCard, in: RoundedRectangle(cornerRadius: LBOnboard.cardCorner, style: .continuous))
        .scaleEffect(landed || reduceMotion ? 1 : 1.12)
        .rotationEffect(.degrees(landed || reduceMotion ? 0 : -3))
        .offset(y: landed || reduceMotion ? 0 : -70)
        .opacity(landed ? 1 : 0)
    }

    /// The big card after 300 ms, the thud as it lands, then the reviews.
    private func play() async {
        guard !reduceMotion else {
            withAnimation(.easeOut(duration: 0.3)) { landed = true; reviewsIn = true }
            OnboardHaptic.thud.play()
            return
        }
        try? await Task.sleep(for: .milliseconds(300))
        withAnimation(.spring(duration: 0.62, bounce: 0.4)) { landed = true }
        try? await Task.sleep(for: .milliseconds(220))
        guard !Task.isCancelled else { return }
        OnboardHaptic.thud.play()
        try? await Task.sleep(for: .milliseconds(100))
        reviewsIn = true
    }
}

/// A review arriving from one side, 90 points out and turned 12 degrees, on the onboarding
/// spring. Still, it only fades in where it rests.
private struct SlideIn: ViewModifier {
    let shown: Bool
    let fromLeft: Bool
    let restingTilt: Double
    let delay: Double
    let still: Bool

    func body(content: Content) -> some View {
        let side: CGFloat = fromLeft ? -1 : 1
        content
            .rotationEffect(.degrees(shown || still ? restingTilt : restingTilt + 12 * side))
            .offset(x: shown || still ? 0 : 90 * side)
            .opacity(shown ? 1 : 0)
            .animation(still ? .easeOut(duration: 0.3) : .spring(duration: 0.6, bounce: 0.4).delay(delay), value: shown)
    }
}
