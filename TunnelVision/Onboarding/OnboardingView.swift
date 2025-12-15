import SwiftUI
import UIKit

/// Primary onboarding hero screen inspired by the latest figma reference.
struct OnboardingView: View {
    @Environment(\.dismiss) private var dismiss
    var onboardingCompleted: () -> Void
    
    @State private var showQuestionFlow = false
    @State private var showSignUpSheet = false
    @State private var showLoginSheet = false
    
    private let headingGray = Color.gray
    
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            
            VStack(spacing: 32) {
                Spacer()
                
                VStack(alignment: .leading, spacing: 12) {
                    Text("Welcome! 👋")
                        .font(.largeTitle.weight(.semibold))
                        .tracking(0.4)
                        .foregroundStyle(headingGray)
                        .multilineTextAlignment(.leading)
                    
                    Text("From here on, you move with clarity.")
                        .font(.title.weight(.medium))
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
        .fullScreenCover(isPresented: $showQuestionFlow) {
            OnboardingFlowView(
                onComplete: {
                    showQuestionFlow = false
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                        openSignUpSheet()
                    }
                },
                onClose: {
                    showQuestionFlow = false
                }
            )
        }
        .sheet(isPresented: $showSignUpSheet) {
            AuthWelcomeView(onSwitchToLogin: {
                showSignUpSheet = false
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                    showLoginSheet = true
                }
            })
            .environmentObject(AuthFlowManager.shared)
            .presentationDetents([.medium])
        }
        .sheet(isPresented: $showLoginSheet) {
            AuthLoginView(onSwitchToSignUp: {
                showLoginSheet = false
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                    showSignUpSheet = true
                }
            })
            .environmentObject(AuthFlowManager.shared)
            .presentationDetents([.medium])
        }
    }
    
    // MARK: - Private Views
    
    private var primaryCTA: some View {
        let label = Text("Get Started")
            .font(.headline.weight(.semibold))
            .foregroundColor(.black)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .multilineTextAlignment(.center)
        
        return Group {
            if #available(iOS 26.0, *) {
                Button(action: openQuestionFlow) {
                    label
                }
                .buttonStyle(.glassProminent)
                .tint(.white)
            } else {
                Button(action: openQuestionFlow) {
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
        .accessibilityLabel("Get started with Tunnelvision")
    }
    
    private var secondaryCTA: some View {
        Button(action: openLoginSheet) {
            Text("Already have an account?")
                .font(.system(size: 17, weight: .medium))
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Sign in with an existing account")
    }
    
    // MARK: - Actions
    
    private func openSignUpSheet() {
        let generator = UIImpactFeedbackGenerator(style: .medium)
        generator.impactOccurred()
        showSignUpSheet = true
    }
    
    private func openLoginSheet() {
        let generator = UIImpactFeedbackGenerator(style: .medium)
        generator.impactOccurred()
        showLoginSheet = true
    }

    private func openQuestionFlow() {
        let generator = UIImpactFeedbackGenerator(style: .medium)
        generator.impactOccurred()
        showQuestionFlow = true
    }
}

#Preview {
    OnboardingView(onboardingCompleted: {})
}
