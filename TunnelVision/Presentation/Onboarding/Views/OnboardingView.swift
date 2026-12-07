import SwiftUI

/// Primary onboarding hero screen inspired by the latest figma reference.
struct OnboardingView: View {
    private let factory: PresentationDependencyFactory
    
    enum OnboardingModalPage {
        case questions
        case notifications
        case screenTime
        case loginOptions
    }
    
    @State private var onboardingModalPage: OnboardingModalPage?
    @State private var showLoginSheet = false
    @State private var authViewModel: AuthViewModel
    @State private var questionStep: OnboardingFlowStep = .age
    @State private var questionAnswers = OnboardingFlowAnswers()
    @State private var primaryTapFeedbackTrigger = false
    @State private var secondaryTapFeedbackTrigger = false
    
    private let headingGray = Color.gray

    init(factory: PresentationDependencyFactory) {
        self.factory = factory
        _authViewModel = State(initialValue: factory.auth.makeAuthViewModel())
    }
    
    var body: some View {
        ZStack {
            FluidAuroraBackground()
            
            VStack(spacing: 0) {
                // Scrolling habit pills visual
                ScrollingHabitPillsView()
                    .containerRelativeFrame(.vertical) { length, _ in
                        length * 0.45
                    }
                
                VStack(alignment: .leading, spacing: 12) {
                    Text("Where flow meets focus")
                        .font(.title.weight(.semibold))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.leading)
                    
                    Text("Build daily habits, block distracting apps, and let friends hold you accountable.")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(headingGray)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 20)
                .padding(.bottom, 16)
            }
            
            // Title overlay that does NOT affect layout
            VStack {
                Text("TUNNELVISION")
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.top, 8)
                Spacer()
            }
            .padding(.horizontal, 16)
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 10) {
                primaryCTA
                secondaryCTA
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
            .background(BackgroundTokens.touchTarget)
        }
        .fullScreenCover(isPresented: Binding(
            get: { onboardingModalPage != nil },
            set: { if !$0 { onboardingModalPage = nil } }
        )) {
            ZStack {
                AppBackground()
                
                if let page = onboardingModalPage {
                    switch page {
                    case .questions:
                        OnboardingFlowView(
                            step: $questionStep,
                            answers: $questionAnswers,
                            onComplete: { answerProfile in
                                authViewModel.captureOnboardingAnswerProfile(answerProfile)
                                onboardingModalPage = .notifications
                            },
                            onExit: {
                                onboardingModalPage = nil
                            }
                        )
                    case .notifications:
                        AuthNotificationView(
                            factory: factory,
                            viewModel: authViewModel,
                            onContinue: {
                                onboardingModalPage = .screenTime
                            }
                        )
                    case .screenTime:
                        ScreenTimePermissionView(
                            onComplete: {
                                onboardingModalPage = .loginOptions
                            },
                            requestAuthorization: {
                                await authViewModel.requestScreenTimePermission()
                            }
                        )
                    case .loginOptions:
                        AuthSignupOptionsView(
                            viewModel: authViewModel,
                            progress: UnifiedOnboardingProgress.signup,
                            onBack: {
                                onboardingModalPage = .screenTime
                            }
                        )
                    }
                }
            }
        }
        .sheet(isPresented: $showLoginSheet) {
            AuthLoginView(viewModel: authViewModel, onSwitchToSignUp: {
                showLoginSheet = false
                Task { @MainActor in
                    try? await Task.sleep(for: .seconds(0.3))
                    onboardingModalPage = .loginOptions
                }
            })
            .presentationDetents([.medium])
        }
    }
    
    // MARK: - Private Views
    
    private var primaryCTA: some View {
        let label = Text("Get Started")
            .font(.headline.weight(.semibold))
            .foregroundStyle(.black)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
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
        .sensoryFeedback(.impact(weight: .medium), trigger: primaryTapFeedbackTrigger)
        .accessibilityLabel("Get started with Tunnelvision")
        .accessibilityIdentifier("onboarding-start")
    }
    
    private var secondaryCTA: some View {
        Button(action: openLoginSheet) {
            Text("Already have an account?")
                .font(.body.weight(.medium))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.impact(weight: .medium), trigger: secondaryTapFeedbackTrigger)
        .accessibilityLabel("Sign in with an existing account")
    }
    
    // MARK: - Actions

    private func openLoginSheet() {
        secondaryTapFeedbackTrigger.toggle()
        // Keep onboarding active while user signs in from the login sheet.
        // Completing onboarding here causes root routing to jump to sign-up.
        onboardingModalPage = nil
        showLoginSheet = true
    }
    
    private func openQuestionFlow() {
        primaryTapFeedbackTrigger.toggle()
        onboardingModalPage = .questions
    }
}

#Preview {
    let factory = MockAppContainer()
    OnboardingView(factory: factory)
        .withAppContainer(factory)
}
