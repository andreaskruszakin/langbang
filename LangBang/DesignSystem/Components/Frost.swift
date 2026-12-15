import SwiftUI

extension View {
    func frostFace(phase: CGFloat) -> some View {
        colorEffect(ShaderLibrary.frostFace(.boundingRect, .float(phase)))
    }
}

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
                    .frostFace(phase: 0.5)
                    .rotationEffect(.degrees(16))
                    .position(x: proxy.size.width * (crossed ? 1.6 : -0.6), y: proxy.size.height / 2)
            }
            .opacity(0.42)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .onAppear { withAnimation(.easeOut(duration: 0.88).delay(0.16)) { crossed = true } }
        }
    }
}

/// The light crosses only the part earned. Reduce Motion keeps the same settled fill.
struct FrostTrack<Trigger: Equatable>: View {
    let progress: CGFloat
    let trigger: Trigger
    @Environment(\.cardsStill) private var still

    var body: some View {
        let fraction = min(1, max(0, progress))
        if still {
            FrostFill(fraction: fraction, phase: 1)
        } else {
            Color.clear.keyframeAnimator(initialValue: CGFloat(1), trigger: trigger) { [fill = LBMotion.tintFill] _, phase in
                FrostFill(fraction: fraction, phase: phase)
                    .animation(fill, value: fraction)
            } keyframes: { _ in
                MoveKeyframe(0)
                LinearKeyframe(1, duration: 0.8)
            }
        }
    }
}

private struct FrostFill: View, Animatable {
    var fraction: CGFloat
    let phase: CGFloat

    var animatableData: CGFloat {
        get { fraction }
        set { fraction = newValue }
    }

    var body: some View {
        let margin: CGFloat = 4
        Rectangle()
            .fill(ShaderLibrary.frostRail(.boundingRect, .float(fraction), .float(phase), .float(margin),
                                          .color(LBColor.spillRed), .color(LBColor.spillBlue)))
            .padding(.vertical, -margin)
    }
}
