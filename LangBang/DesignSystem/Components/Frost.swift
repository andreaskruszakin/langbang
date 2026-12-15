import SwiftUI

/// One reflection across a selected control or a newly dealt card. The surface clips the light.
struct FrostSweep: View {
    @Environment(\.cardsStill) private var still
    @State private var crossed = false

    static let colors: [Color] = [.clear, LBColor.spillBlue, .white, LBColor.spillRed, .clear]

    var body: some View {
        if !still {
            GeometryReader { proxy in
                LinearGradient(colors: Self.colors, startPoint: .leading, endPoint: .trailing)
                    .frame(width: proxy.size.width * 0.5, height: proxy.size.height * 2)
                    .rotationEffect(.degrees(16))
                    .position(x: proxy.size.width * (crossed ? 1.6 : -0.6), y: proxy.size.height / 2)
            }
            .opacity(0.28)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .onAppear { withAnimation(.easeOut(duration: 0.88).delay(0.16)) { crossed = true } }
        }
    }
}

/// The white fill records progress. One reflection crosses the whole track per gain.
struct FrostTrack<Trigger: Equatable>: View {
    let progress: CGFloat
    let trigger: Trigger
    @Environment(\.cardsStill) private var still

    var body: some View {
        let fraction = min(1, max(0, progress))
        Capsule()
            .fill(.white.opacity(0.18))
            .overlay {
                GeometryReader { proxy in
                    let width = proxy.size.width
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(LBColor.primary)
                            .offset(x: width * (fraction - 1))
                            .animation(still ? nil : LBMotion.tintFill, value: fraction)
                        if !still {
                            let band = min(58, width * 0.32)
                            LinearGradient(colors: FrostSweep.colors, startPoint: .leading, endPoint: .trailing)
                                .frame(width: band)
                                .keyframeAnimator(initialValue: CGFloat(0), trigger: trigger) { light, phase in
                                    light.offset(x: (width + band) * phase - band)
                                } keyframes: { _ in
                                    MoveKeyframe(0)
                                    LinearKeyframe(1, duration: 0.8)
                                }
                        }
                    }
                }
            }
            .clipShape(Capsule())
    }
}
