import SwiftUI

// MARK: - Processing View

struct MomentumProcessingView: View {
    var progress: Double
    
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Spacer()
            
            Text("Processing...")
                .font(.headline.weight(.semibold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, alignment: .center)
            
            let clamped = min(max(progress, 0), 1)
            
            ProgressView(value: clamped)
                .progressViewStyle(.linear)
                .tint(.white)
                .padding(.horizontal)
                .frame(maxWidth: .infinity, alignment: .leading)
                .scaleEffect(x: 1, y: 1.2, anchor: .center)
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: clamped)
            
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.horizontal, 20)
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Bad News View

struct MomentumBadNewsView: View {
    let results: MomentumGapResults
    var onContinue: () -> Void
    
    private var weeklyContext: String {
        let weekly = results.weeklyBrokenCommitments
        if weekly >= 6 {
            return "Almost every day, you're not showing up for yourself."
        } else if weekly >= 4 {
            return "More days than not, you're breaking promises to yourself."
        } else if weekly >= 2 {
            return "A few days each week, momentum slips away."
        } else {
            return "Even small gaps add up over time."
        }
    }
    
    var body: some View {
        MomentumResultShell(
            accent: .pink,
            title: "The truth:",
            number: results.formattedYearlyLoss,
            subtitle: "days this year you're on track to break commitments to yourself.",
            footnote: weeklyContext,
            buttonTitle: "Continue",
            onButton: onContinue
        )
    }
}

// MARK: - Good News View (Personalized by Blocker)

struct MomentumGoodNewsView: View {
    let results: MomentumGapResults
    var onContinue: () -> Void
    
    var body: some View {
        if results.isHighPerformer {
            // Celebratory flow for 6-7 day performers
            MomentumResultShell(
                accent: .green,
                title: "You're crushing it.",
                number: "7",
                subtitle: "days a week you're showing up for yourself.",
                footnote: "TunnelVision will help you protect that momentum.",
                buttonTitle: "Let's go",
                onButton: onContinue
            )
        } else {
            // Standard reclaim flow
            MomentumResultShell(
                accent: .green,
                title: "The good news:",
                number: results.formattedReclaimable,
                subtitle: "days you can reclaim this year.",
                footnote: results.primaryBlocker.solutionMessage,
                buttonTitle: "I'm ready",
                onButton: onContinue
            )
        }
    }
}

// MARK: - Result Shell (Shared Layout)

private struct MomentumResultShell: View {
    let accent: Color
    let title: String
    let number: String
    let subtitle: String
    let footnote: String
    let buttonTitle: String
    var onButton: () -> Void
    
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    
    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            VStack(alignment: .leading, spacing: 12) {
                Text(title)
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(.gray)
                
                Text(number)
                    .font(.system(size: 58, weight: .heavy))
                    .foregroundStyle(accent)
                
                Text(subtitle)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.white)
                    .fixedSize(horizontal: false, vertical: true)
                
                Text(footnote)
                    .font(.body)
                    .foregroundStyle(.gray)
            }
            
            Spacer()
            
            ctaButton
        }
        .padding(.horizontal, 4)
        .foregroundStyle(.white)
    }
    
    @ViewBuilder
    private var ctaButton: some View {
        if #available(iOS 26.0, *), !reduceTransparency {
            Button(action: onButton) {
                Text(buttonTitle)
                    .font(.headline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
            }
            .buttonStyle(.glassProminent)
            .tint(.white)
        } else {
            Button(action: onButton) {
                Text(buttonTitle)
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

#Preview("Processing") {
    ZStack {
        Color.black.ignoresSafeArea()
        MomentumProcessingView(progress: 0.65)
    }
    .preferredColorScheme(.dark)
}

#Preview("Bad News - Low Follow Through") {
    ZStack {
        Color.black.ignoresSafeArea()
        MomentumBadNewsView(
            results: .init(daysFollowed: .zeroToOne, blocker: .distracted)
        ) {}
            .padding()
    }
    .preferredColorScheme(.dark)
}

#Preview("Good News - Distracted") {
    ZStack {
        Color.black.ignoresSafeArea()
        MomentumGoodNewsView(
            results: .init(daysFollowed: .twoToThree, blocker: .distracted)
        ) {}
            .padding()
    }
    .preferredColorScheme(.dark)
}

#Preview("Good News - No System") {
    ZStack {
        Color.black.ignoresSafeArea()
        MomentumGoodNewsView(
            results: .init(daysFollowed: .twoToThree, blocker: .noSystem)
        ) {}
            .padding()
    }
    .preferredColorScheme(.dark)
}

#Preview("Good News - Forgets") {
    ZStack {
        Color.black.ignoresSafeArea()
        MomentumGoodNewsView(
            results: .init(daysFollowed: .fourToFive, blocker: .forgets)
        ) {}
            .padding()
    }
    .preferredColorScheme(.dark)
}
