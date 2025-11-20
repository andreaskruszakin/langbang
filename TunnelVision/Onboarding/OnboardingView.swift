import SwiftUI
import UIKit

/// Primary onboarding hero screen inspired by the latest figma reference.
struct OnboardingView: View {
    @Environment(\.dismiss) private var dismiss
    var onboardingCompleted: () -> Void
    
    private let headingGray = Color.gray
    
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            
            VStack(spacing: 32) {
                Spacer()
                
                VStack(alignment: .leading, spacing: 12) {
                    Text("Welcome abroad! 👋")
                        .font(.largeTitle.weight(.semibold))
                        .tracking(0.4)
                        .foregroundStyle(headingGray)
                        .multilineTextAlignment(.leading)
                    
                    Text("From here on, you move with clarity.")
                        .font(.title.weight(.medium)) // Title 1
                        .tracking(0.38)
                        .foregroundColor(.white)
                        .multilineTextAlignment(.leading)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16)
                
                Spacer()
            }
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 10) {
                primaryCTA
                secondaryCTA
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
            .background(Color.black.opacity(0.001))
        }
    }
    
    // MARK: - Private Views
    
    private var primaryCTA: some View {
        let label = Text("Get Started")
            .font(.headline.weight(.semibold))
            .foregroundColor(.black) // ensure black text
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .multilineTextAlignment(.center)
        
        return Group {
            if #available(iOS 26.0, *) {
                Button(action: completeOnboarding) {
                    label
                }
                .buttonStyle(.glassProminent)
                .tint(.white)
            } else {
                Button(action: completeOnboarding) {
                    label
                        .background(
                            RoundedRectangle(cornerRadius: 1000, style: .continuous)
                                .fill(Color.white)
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .accessibilityLabel("Get started with TunnelVision")
    }
    
    private var secondaryCTA: some View {
        Button(action: completeOnboarding) {
            Text("Already have an account?")
                .font(.system(size: 17, weight: .medium))
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Sign in with an existing account")
    }
    
    // MARK: - Helpers
    
    /// Completes onboarding with light haptics then dismisses the view.
    private func completeOnboarding() {
        let generator = UIImpactFeedbackGenerator(style: .medium)
        generator.impactOccurred()
        onboardingCompleted()
        dismiss()
    }
}

#Preview {
    OnboardingView(onboardingCompleted: {})
}
