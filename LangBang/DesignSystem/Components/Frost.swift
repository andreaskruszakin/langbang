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

/// The white fill and its reflection share a mask, so the unearned track always stays grey.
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
                    let filled = proxy.size.width * fraction
                    ZStack(alignment: .leading) {
                        LBColor.primary
                        if !still {
                            // Leave a small split of colour on the leading edge between gains.
                            LinearGradient(colors: [.clear, LBColor.spillBlue.opacity(0.6), .white, LBColor.spillRed],
                                           startPoint: .leading, endPoint: .trailing)
                                .frame(width: 14)
                                .offset(x: filled - 14)
                                .animation(LBMotion.tintFill, value: fraction)
                            LinearGradient(colors: FrostSweep.colors, startPoint: .leading, endPoint: .trailing)
                                .frame(width: 36)
                                .keyframeAnimator(initialValue: CGFloat(-36), trigger: trigger) { light, x in
                                    light.offset(x: x)
                                } keyframes: { _ in
                                    MoveKeyframe(-36)
                                    LinearKeyframe(filled, duration: 0.68)
                                }
                        }
                    }
                    .mask {
                        Capsule().offset(x: filled - proxy.size.width)
                            .animation(still ? nil : LBMotion.tintFill, value: fraction)
                    }
                }
            }
            .clipShape(Capsule())
    }
}
