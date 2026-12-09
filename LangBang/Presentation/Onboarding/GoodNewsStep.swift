import SwiftUI

/// Good news: a small card lands, then shrinks to 0.9 and fades to half as a big one lands in front
/// of it, then two reviews slide in 80 ms apart and rest tilted. TunnelVision's stacking results
/// and the review card from its routine insight. Under Reduce Motion everything fades in where it
/// rests.
struct GoodNewsStep: View {
    /// "It's getting serious" on Level gets its own small card.
    let serious: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var smallIn = false
    @State private var bigIn = false
    @State private var reviewsIn = false

    /// Each review's resting tilt and which side it sits in from.
    private let tilts: [Double] = [-3, 2]

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                ZStack(alignment: .top) {
                    smallCard
                    bigCard.padding(.top, 48)
                }
                VStack(spacing: 14) {
                    ForEach(Array(OnboardingSamples.goodNews.enumerated()), id: \.element.id) { offset, review in
                        ReviewCard(review: review)
                            .padding(.leading, offset == 0 ? 0 : 22)
                            .padding(.trailing, offset == 0 ? 18 : 0)
                            .modifier(SlideIn(shown: reviewsIn, restingTilt: tilts[offset % tilts.count],
                                              delay: Double(offset) * LBMotion.reviewGap, still: reduceMotion))
                    }
                }
                .padding(.top, 56)
            }
            .padding(.horizontal, LBOnboard.gutter)
            .padding(.top, 30)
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
            .scaleEffect(bigIn ? 0.9 : 1, anchor: .top)
            .opacity(smallIn ? (bigIn ? 0.5 : 1) : 0)
            .offset(y: smallIn || reduceMotion ? 0 : 12)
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
                .accessibilityAddTraits(.isHeader)
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(LBColor.paperCard, in: RoundedRectangle(cornerRadius: LBOnboard.cardCorner, style: .continuous))
        .opacity(bigIn ? 1 : 0)
        .offset(y: bigIn || reduceMotion ? 0 : 24)
    }

    /// Small card, a beat, big card, a beat, the reviews.
    private func play() async {
        guard !reduceMotion else {
            withAnimation(.easeOut(duration: 0.3)) { smallIn = true; bigIn = true; reviewsIn = true }
            return
        }
        withAnimation(LBMotion.arrive) { smallIn = true }
        try? await Task.sleep(for: .milliseconds(450))
        withAnimation(LBMotion.arrive) { bigIn = true }
        try? await Task.sleep(for: .milliseconds(350))
        reviewsIn = true
    }
}

/// A review arriving: from a small drop, a little more tilt and a blur of 8 that clears to nothing,
/// on a soft spring. Still, it only fades in where it rests.
private struct SlideIn: ViewModifier {
    let shown: Bool
    let restingTilt: Double
    let delay: Double
    let still: Bool

    func body(content: Content) -> some View {
        content
            .rotationEffect(.degrees(shown || still ? restingTilt : restingTilt * 2.5))
            .offset(y: shown || still ? 0 : 28)
            .blur(radius: shown || still ? 0 : 8)
            .opacity(shown ? 1 : 0)
            .animation(still ? .easeOut(duration: 0.3) : LBMotion.review.delay(delay), value: shown)
    }
}
