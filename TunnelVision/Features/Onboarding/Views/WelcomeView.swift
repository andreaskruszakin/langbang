import SwiftUI

/// Splash screen with logo portal animation.
/// ✅ Waits for auth state AND minimum duration before animating.
struct WelcomeView: View {
    /// Called when animation completes
    var onAnimationComplete: () -> Void
    
    /// ✅ External signal: ready to start animation (auth determined + min duration passed)
    var readyToAnimate: Bool = false
    
    @State private var logoScale: CGFloat = 1.0
    @State private var overlayOpacity: Double = 1.0
    @State private var rotationAngle: Angle = .degrees(0)
    @State private var holeOpacity: Double = 0.0
    @State private var hasStartedAnimation = false
    
    // Timing constants
    private let animationDuration: Double = 0.8
    private let fadeStartPercent: Double = 0.5
    private let finalScale: CGFloat = 40
    private let logoSize: CGFloat = 60
    private let finalRotationDegrees: Double = 2
    
    /// ✅ Absolute max time before forcing animation (failsafe)
    private let maxWaitTime: Double = 10.0
    
    var body: some View {
        ZStack {
            // Black background with portal cutout
            Color.black
                .mask(
                    Rectangle()
                        .overlay(
                            Image("logo_mask")
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .frame(width: logoSize, height: logoSize)
                                .scaleEffect(logoScale)
                                .rotationEffect(rotationAngle)
                                .blendMode(.destinationOut)
                                .opacity(holeOpacity)
                        )
                        .compositingGroup()
                )
            
            // White logo arch (always visible)
            Image("logo")
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: logoSize, height: logoSize)
                .scaleEffect(logoScale)
                .rotationEffect(rotationAngle)
        }
        .opacity(overlayOpacity)
        .ignoresSafeArea()
        // ✅ Use .task(id:) - reliably re-runs when readyToAnimate changes
        .task(id: readyToAnimate) {
            #if DEBUG
            print("🎬 [Splash] task(id:) triggered, readyToAnimate=\(readyToAnimate), hasStarted=\(hasStartedAnimation)")
            #endif
            if readyToAnimate {
                tryStartAnimation()
            }
        }
        // ✅ Fallback: absolute timeout to prevent infinite hang
        .task {
            try? await Task.sleep(nanoseconds: UInt64(maxWaitTime * 1_000_000_000))
            if !hasStartedAnimation {
                #if DEBUG
                print("⚠️ [Splash] Failsafe timeout reached, forcing animation")
                #endif
                await MainActor.run {
                    tryStartAnimation()
                }
            }
        }
        .onAppear {
            #if DEBUG
            print("🎬 [Splash] onAppear, readyToAnimate=\(readyToAnimate)")
            #endif
            // If already ready on appear, start immediately
            if readyToAnimate {
                tryStartAnimation()
            }
        }
    }
    
    /// ✅ Wrapper to safely attempt starting animation
    private func tryStartAnimation() {
        guard !hasStartedAnimation else { return }
                startAnimation()
    }
    
    // MARK: - Animation
    
    private func startAnimation() {
        guard !hasStartedAnimation else { return }
        hasStartedAnimation = true
        
        #if DEBUG
        print("🎬 [Splash] Animation starting")
        #endif
        
        // Progressive hole reveal
        withAnimation(.easeOut(duration: animationDuration * 0.6)) {
            holeOpacity = 1.0
        }
        
        // Scale up the logo with rotation
        withAnimation(.easeOut(duration: animationDuration)) {
            logoScale = finalScale
            rotationAngle = .degrees(finalRotationDegrees)
        }
        
        // Fade out the entire overlay
        let fadeDelay = animationDuration * fadeStartPercent
        DispatchQueue.main.asyncAfter(deadline: .now() + fadeDelay) {
            withAnimation(.easeOut(duration: animationDuration * 0.5)) {
                overlayOpacity = 0
            }
        }
        
        // Notify completion
        DispatchQueue.main.asyncAfter(deadline: .now() + animationDuration) {
            #if DEBUG
            print("🎬 [Splash] Animation complete")
            #endif
            onAnimationComplete()
        }
    }
}

#Preview {
    ZStack {
        VStack {
            Text("Main Content")
                .font(.largeTitle)
                .foregroundStyle(.white)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.blue)
        
        WelcomeView(onAnimationComplete: {}, readyToAnimate: true)
    }
    .preferredColorScheme(.dark)
}
