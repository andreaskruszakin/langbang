import SwiftUI

/// Scale Back stacking animation for onboarding results.
/// 4-screen flow with optimized copy.
struct StackingResultsView: View {
    let results: MomentumGapResults
    var onComplete: () -> Void
    
    @State private var currentStep: Int = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    
    private let totalSteps = 4
    
    // MARK: - Computed Values
    
    /// Years lost = (days per year) * average lifespan remaining
    private var yearsLost: Int {
        // Assuming ~40 years of adult life remaining on average
        let yearsRemaining = 40
        return (results.displayYearlyBrokenCommitments * yearsRemaining) / 365
    }
    
    /// Years reclaimable (roughly 1/3 of lost time with a system)
    private var yearsBack: Int {
        max(1, yearsLost / 3)
    }
    
    var body: some View {
        GeometryReader { geometry in
            let centerY = geometry.size.height * 0.42
            let topPositions: [CGFloat] = [140, 110, 90, 70] // Stacking positions (closer to center)
            let accentGradient = LinearGradient(
                colors: [
                    Color(red: 0.35, green: 0.42, blue: 0.62),
                    Color(red: 0.26, green: 0.28, blue: 0.4)
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
            
            ZStack {
                // Screen 1: Days lost this year
                resultCard(
                    title: "At this pace, you’ll lose",
                    number: "\(results.displayYearlyBrokenCommitments) days this year",
                    accentStyle: accentGradient,
                    applyWave: true
                )
                .scaleEffect(scaleFor(step: 0), anchor: .center)
                .opacity(opacityFor(step: 0))
                .blur(radius: blurFor(step: 0))
                .position(x: geometry.size.width / 2, y: positionFor(step: 0, centerY: centerY, topPositions: topPositions))
                
                // Screen 2: Years of life
                resultCard(
                    title: "That's \(results.displayMonthsMissed) months of",
                    number: "inconsistency",
                    accentStyle: accentGradient,
                    applyWave: true
                )
                .scaleEffect(scaleFor(step: 1), anchor: .center)
                .opacity(opacityFor(step: 1))
                .blur(radius: blurFor(step: 1))
                .position(x: geometry.size.width / 2, y: positionFor(step: 1, centerY: centerY, topPositions: topPositions))
                
                // Screen 3: Years back (the flip)
                resultCard(
                    title: "But here's what's possible",
                    number: "\(yearsBack)+ years back",
                    accentStyle: Color.white
                )
                .scaleEffect(scaleFor(step: 2), anchor: .center)
                .opacity(opacityFor(step: 2))
                .blur(radius: blurFor(step: 2))
                .position(x: geometry.size.width / 2, y: positionFor(step: 2, centerY: centerY, topPositions: topPositions))
                
                // Screen 4: The system
                systemCard
                    .scaleEffect(scaleFor(step: 3), anchor: .center)
                    .opacity(opacityFor(step: 3))
                    .blur(radius: blurFor(step: 3))
                    .position(x: geometry.size.width / 2, y: positionFor(step: 3, centerY: centerY, topPositions: topPositions))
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
        .animation(.easeInOut(duration: 0.8), value: currentStep)
    }
    
    // MARK: - Animation Helpers
    
    private func scaleFor(step: Int) -> CGFloat {
        if step > currentStep { return 0.9 }  // Not visible yet
        if step == currentStep { return 1.0 } // Current
        let depth = currentStep - step
        switch depth {
        case 1: return 0.4   // Previous
        case 2: return 0.3   // Second previous
        default: return 0.2  // Older
        }
    }
    
    private func opacityFor(step: Int) -> Double {
        if step > currentStep { return 0 }    // Not visible yet
        if step == currentStep { return 1.0 } // Current
        let depth = currentStep - step
        switch depth {
        case 1: return 0.4   // Previous
        case 2: return 0.3   // Second previous (more visible now)
        default: return 0.2  // Older
        }
    }
    
    private func blurFor(step: Int) -> CGFloat {
        if step > currentStep { return 0 }
        if step == currentStep { return 0 }
        let depth = currentStep - step
        return CGFloat(depth) * 2
    }
    
    private func positionFor(step: Int, centerY: CGFloat, topPositions: [CGFloat]) -> CGFloat {
        if step >= currentStep { return centerY }
        let depth = currentStep - step - 1
        let index = min(depth, topPositions.count - 1)
        return topPositions[index]
    }
    
    // MARK: - Result Card
    
    private func resultCard<S: ShapeStyle>(title: String, number: String, accentStyle: S, applyWave: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .font(.body.weight(.medium))
                .foregroundStyle(.gray)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
            
            Text(number)
                .font(.system(size: 36, weight: .bold))
                .foregroundStyle(accentStyle)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .if(applyWave) { view in
                    view.wave(length: 12, amplitude: 3, speed: 1.4)
                }
        }
        .padding(.horizontal, 24)
    }
    
    // MARK: - System Card (Screen 4)
    
    private var systemCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("We built an environment for focus")
                .font(.body.weight(.medium))
                .foregroundStyle(.gray)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
            
            Text("No willpower required, no forcing yourself, just a system that works.")
                .font(.title3.weight(.bold))
                .foregroundStyle(.white)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 24)
    }
    
    // MARK: - CTA Section
    
    @ViewBuilder
    private var ctaSection: some View {
        if currentStep < totalSteps - 1 {
            ctaButton(title: "Continue") {
                withAnimation {
                    currentStep += 1
                }
            }
        } else {
            ctaButton(title: "Continue", action: onComplete)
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

// MARK: - Conditional modifier helper
private extension View {
    @ViewBuilder
    func `if`<Content: View>(_ condition: Bool, transform: (Self) -> Content) -> some View {
        if condition {
            transform(self)
        } else {
            self
        }
    }
}

// MARK: - High Performer View (No stacking needed)

struct HighPerformerResultView: View {
    var onComplete: () -> Void
    
    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            Spacer()
            
            VStack(alignment: .leading, spacing: 12) {
                Text("You're crushing it.")
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(.gray)
                
                Text("7")
                    .font(.system(size: 64, weight: .heavy))
                    .foregroundStyle(.green)
                
                Text("days a week you're showing up for yourself.")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.white)
                    .fixedSize(horizontal: false, vertical: true)
                
                Text("TunnelVision will help you protect that momentum.")
                    .font(.body)
                    .foregroundStyle(.gray)
            }
            
            Spacer()
            
            ctaButton
        }
        .padding(.horizontal, 4)
    }
    
    @ViewBuilder
    private var ctaButton: some View {
        if #available(iOS 26.0, *) {
            Button(action: onComplete) {
                Text("Let's go")
                    .font(.headline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
            }
            .buttonStyle(.glassProminent)
            .tint(.white)
        } else {
            Button(action: onComplete) {
                Text("Let's go")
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

// MARK: - Previews

#Preview("Stacking Results") {
    ZStack {
        Color.black.ignoresSafeArea()
        StackingResultsView(
            results: .init(daysFollowed: .twoToThree, blocker: .distracted)
        ) {}
    }
    .preferredColorScheme(.dark)
}

#Preview("High Performer") {
    ZStack {
        Color.black.ignoresSafeArea()
        HighPerformerResultView {}
            .padding()
    }
    .preferredColorScheme(.dark)
}

