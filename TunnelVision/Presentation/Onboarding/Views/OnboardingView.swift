import SwiftUI

/// Primary onboarding hero screen inspired by the latest figma reference.
struct OnboardingView: View {
    private let factory: PresentationDependencyFactory
    var onboardingCompleted: () -> Void
    
    enum OnboardingModalPage {
        case questions
        case loginOptions
    }
    
    @State private var onboardingModalPage: OnboardingModalPage?
    @State private var showLoginSheet = false
    @State private var authViewModel: AuthViewModel
    @State private var questionStep: OnboardingFlowStep = .dayStart
    @State private var questionAnswers = OnboardingFlowAnswers()
    @State private var didMarkOnboardingCompleted = false
    @State private var primaryTapFeedbackTrigger = false
    @State private var secondaryTapFeedbackTrigger = false
    @State private var didAttemptInitialNotificationPrompt = false
    
    private let headingGray = Color.gray

    init(factory: PresentationDependencyFactory, onboardingCompleted: @escaping () -> Void) {
        self.factory = factory
        self.onboardingCompleted = onboardingCompleted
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
                    
                    Text("Build habits, compete with friends, and block distractions. All in one place.")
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
        .task {
            await requestInitialNotificationPermissionIfNeeded()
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
                                markOnboardingCompletedIfNeeded()
                                onboardingModalPage = .loginOptions
                            },
                            onExit: {
                                onboardingModalPage = nil
                            }
                        )
                    case .loginOptions:
                        AuthSignupOptionsView(
                            viewModel: authViewModel,
                            progress: UnifiedOnboardingProgress.signup,
                            onBack: {
                                onboardingModalPage = .questions
                            }
                        )
                    }
                }
            }
        }
        .sheet(isPresented: $showLoginSheet) {
            AuthLoginView(viewModel: authViewModel, onSwitchToSignUp: {
                showLoginSheet = false
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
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
        .sensoryFeedback(.impact(weight: .medium), trigger: primaryTapFeedbackTrigger)
        .accessibilityLabel("Get started with Tunnelvision")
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

    private func markOnboardingCompletedIfNeeded() {
        guard !didMarkOnboardingCompleted else { return }
        didMarkOnboardingCompleted = true
        onboardingCompleted()
    }

    private func requestInitialNotificationPermissionIfNeeded() async {
        guard !didAttemptInitialNotificationPrompt else { return }
        didAttemptInitialNotificationPrompt = true

        let status = await factory.system.notificationAuthorizationService.authorizationStatus()
        guard status == .notDetermined else { return }

        try? await Task.sleep(for: .milliseconds(700))

        let granted = await factory.system.notificationAuthorizationService.requestAuthorization(
            options: [.alert, .sound, .badge]
        )
        if granted {
            factory.system.remoteNotificationRegistrar.registerForRemoteNotifications()
        }
    }
}

#Preview {
    let factory = MockAppContainer()
    OnboardingView(factory: factory, onboardingCompleted: {})
        .withAppContainer(factory)
}
