import SwiftUI
import FluidGradient

/// Reusable full-screen fluid gradient background with a dark aurora look.
public struct FluidAuroraBackground: View {
    @State private var animateTopGlow = false
    @State private var animateBottomGlow = false
    @State private var hasStartedAnimation = false
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Zero stops the gradient's timers while the app is in the background or the person asked
    /// for less motion. The blobs hold their last position, so nothing jumps.
    private var gradientSpeed: CGFloat {
        scenePhase == .active && !reduceMotion ? 0.15 : 0
    }

    public init() {}

    public var body: some View {
        ZStack {
            BackgroundTokens.appBackground

            FluidGradient(
                blobs: [
                    DSColors.auroraIce,
                    Color(red: 0.03, green: 0.12, blue: 0.18),
                    DSColors.auroraSlate,
                    Color.black
                ],
                highlights: [
                    Color.white.opacity(0.10),
                    Color(red: 0.55, green: 0.73, blue: 0.94).opacity(0.12)
                ],
                speed: gradientSpeed,
                blur: 0.90
            )
            .opacity(0.55)
            .saturation(1.2)
            .brightness(-0.15)
            .blendMode(.screen)

            topGlow
            bottomGlow
            vignette
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .onAppear(perform: startAnimationsIfNeeded)
    }

    private var topGlow: some View {
        RadialGradient(
            colors: [
                Color(red: 0.43, green: 0.72, blue: 0.91).opacity(animateTopGlow ? 0.24 : 0.16),
                .clear
            ],
            center: .topLeading,
            startRadius: 36,
            endRadius: 520
        )
        .scaleEffect(animateTopGlow ? 1.12 : 0.95)
        .offset(x: animateTopGlow ? -24 : 18, y: animateTopGlow ? -104 : -66)
        .blur(radius: 28)
        .animation(.easeInOut(duration: 12).repeatForever(autoreverses: true), value: animateTopGlow)
    }

    private var bottomGlow: some View {
        RadialGradient(
            colors: [
                Color(red: 0.16, green: 0.62, blue: 0.73).opacity(animateBottomGlow ? 0.23 : 0.14),
                .clear
            ],
            center: .bottom,
            startRadius: 54,
            endRadius: 430
        )
        .scaleEffect(animateBottomGlow ? 1.1 : 0.95)
        .offset(y: animateBottomGlow ? 90 : 120)
        .blur(radius: 34)
        .animation(.easeInOut(duration: 10).repeatForever(autoreverses: true), value: animateBottomGlow)
    }

    private var vignette: some View {
        RadialGradient(
            colors: [
                .clear,
                Color.black.opacity(0.60),
                Color.black.opacity(0.90)
            ],
            center: .center,
            startRadius: 180,
            endRadius: 880
        )
    }

    private func startAnimationsIfNeeded() {
        guard !hasStartedAnimation else { return }
        hasStartedAnimation = true
        animateTopGlow = true
        animateBottomGlow = true
    }
}

#Preview {
    ZStack {
        FluidAuroraBackground()
        Text("Onboarding")
            .font(.title.weight(.semibold))
            .foregroundStyle(.white)
    }
}
