import SwiftUI
import Observation

// MARK: - Dependencies

public enum ProfileStatus {
    case complete
    case needsInfo
}

public protocol ProfileStatusProviding {
    func profileStatus(for id: UUID) async throws -> ProfileStatus
}

@MainActor
public protocol OnboardingVisionProviding {
    func setOnboardingVision(name: String?, emoji: String?)
}

/// Manages authentication flow state and coordinates with auth/profile services.
@MainActor
@Observable
public final class AuthFlowManager: AuthFlowManagerProtocol {
    public var currentState: AuthState = .login {
        didSet {
            if currentState == .complete, let userId = authStore.session?.userId ?? lastUserId {
                persistence.setProfileComplete(true, userId: userId)
                persistence.clearPendingOnboardingStep(userId: userId)
                return
            }

            guard let userId = authStore.session?.userId ?? lastUserId else { return }

            if let step = persistedOnboardingStep(for: currentState) {
                persistence.setPendingOnboardingStep(step, userId: userId)
            }
        }
    }

    public var sessionData = OnboardingSessionData()

    public var isCheckingProfile: Bool {
        currentState == .checkingProfile
    }

    private let authStore: AuthStore
    private let persistence: AuthPersistenceProtocol
    private let profileStatusProvider: ProfileStatusProviding
    private let visionProvider: OnboardingVisionProviding
    private let onboardingConfiguration: AuthOnboardingFlowConfiguration
    private var lastUserId: UUID?
    
    private var wasProfileComplete: Bool {
        guard let userId = authStore.session?.userId ?? lastUserId else { return false }
        return persistence.isProfileComplete(userId: userId)
    }

    init(
        authStore: AuthStore,
        persistence: AuthPersistenceProtocol,
        profileStatusProvider: ProfileStatusProviding,
        visionProvider: OnboardingVisionProviding,
        onboardingConfiguration: AuthOnboardingFlowConfiguration = .default
    ) {
        self.authStore = authStore
        self.persistence = persistence
        self.profileStatusProvider = profileStatusProvider
        self.visionProvider = visionProvider
        self.onboardingConfiguration = onboardingConfiguration
        self.lastUserId = AuthSessionManager.lastAuthenticatedUserId()
        
        migrateLegacyProfileFlag()
        
        observeAuthState()
        handleAuthChange(isAuthenticated: authStore.isAuthenticated)
        handleProfileUpdate(isAuthenticated: authStore.isAuthenticated, profile: authStore.userProfile)
    }
    
    private func observeAuthState() {
        withObservationTracking { [weak self] in
            guard let self else { return }
            _ = authStore.isAuthenticated
            _ = authStore.userProfile
        } onChange: { [weak self] in
            Task { @MainActor in
                guard let self else { return }
                self.handleAuthChange(isAuthenticated: self.authStore.isAuthenticated)
                self.handleProfileUpdate(isAuthenticated: self.authStore.isAuthenticated, profile: self.authStore.userProfile)
                self.observeAuthState()
            }
        }
    }

    private func handleAuthChange(isAuthenticated: Bool) {
        if !isAuthenticated {
            if currentState != .login { reset() }
            return
        }
        
        if let userId = authStore.session?.userId {
            lastUserId = userId
        }

        // Avoid re-triggering check if we are already in the flow or complete
        guard currentState == .login else { return }

        currentState = .checkingProfile
        checkUserProfileStatus()
    }

    private func handleProfileUpdate(isAuthenticated: Bool, profile: AppUser?) {
        guard isAuthenticated else { return }
        if let profile {
            lastUserId = profile.id
        }
    }

    private func checkUserProfileStatus() {
        guard let userId = authStore.session?.userId else {
            currentState = .login
            return
        }

        Task {
            do {
                let status = try await profileStatusProvider.profileStatus(for: userId)
                switch status {
                case .needsInfo:
                    persistence.setProfileComplete(false, userId: userId)
                    if let resumedStep = persistence.pendingOnboardingStep(userId: userId) {
                        self.applyOnboardingTransition(normalizedOnboardingStep(resumedStep))
                    } else {
                        self.beginOnboardingFlow()
                    }
                case .complete:
                    self.currentState = .complete
                }
            } catch {
                // Offline fallback: use persisted state
                if wasProfileComplete {
                    self.currentState = .complete
                } else {
                    if let resumedStep = persistence.pendingOnboardingStep(userId: userId) {
                        self.applyOnboardingTransition(normalizedOnboardingStep(resumedStep))
                    } else {
                        self.beginOnboardingFlow()
                    }
                }
            }
        }
    }

    // MARK: - Flow Progression

    public var selectedVision: String {
        sessionData.selectedVision ?? ""
    }

    public func proceedToGravity() {
        proceed(to: .profileGravity)
    }

    public func proceedToPaywall() {
        proceed(to: .profileOfferPitch)
    }

    public func proceed(to nextState: AuthState) {
        self.currentState = nextState
    }

    public func continueOnboarding() {
        guard let step = currentState.onboardingStep else { return }
        let nextStep = resolvedNextStep(after: step)
        applyOnboardingTransition(nextStep)
    }

    public func skipOnboardingStep() {
        guard let step = currentState.onboardingStep else { return }
        let nextStep = onboardingConfiguration.skipStep(from: step)
        applyOnboardingTransition(nextStep)
    }

    public func goBackOnboarding() {
        guard let step = currentState.onboardingStep else { return }
        let previousStep = onboardingConfiguration.previousStep(before: step)
        guard let previousStep else { return }
        applyOnboardingTransition(previousStep)
    }

    public func proceedToStreakStart() {
        self.currentState = .profileStreak
    }

    func registerSelectedStarterHabit(title: String, emoji: String, focusArea: FocusArea? = nil) {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTitle.isEmpty else { return }

        let summary = OnboardingSelectedHabit(title: trimmedTitle, emoji: emoji, focusArea: focusArea)
        if let focusArea,
           let existingIndex = sessionData.selectedStarterHabits.firstIndex(where: { $0.focusArea == focusArea }) {
            sessionData.selectedStarterHabits[existingIndex] = summary
        } else if let existingIndex = sessionData.selectedStarterHabits.firstIndex(where: { $0.id == summary.id }) {
            sessionData.selectedStarterHabits[existingIndex] = summary
        } else {
            sessionData.selectedStarterHabits.append(summary)
        }
    }

    func removeSelectedStarterHabit(id: String) {
        sessionData.selectedStarterHabits.removeAll { $0.id == id }
    }

    func clearSelectedStarterHabits() {
        sessionData.selectedStarterHabits.removeAll()
    }

    func removeSelectedStarterHabit(for focusArea: FocusArea) {
        sessionData.selectedStarterHabits.removeAll { $0.focusArea == focusArea }
    }

    public func refreshIfAuthenticated() {
        guard authStore.isAuthenticated else { return }
        if currentState == .login || currentState == .checkingProfile {
            currentState = .checkingProfile
            checkUserProfileStatus()
        }
    }

    public func completeProfileCreation() {
        visionProvider.setOnboardingVision(
            name: sessionData.selectedVision,
            emoji: sessionData.selectedVisionEmoji
        )
        currentState = .complete
    }

    public func reset() {
        currentState = .login
        sessionData = OnboardingSessionData()
        lastUserId = nil
    }

    private func migrateLegacyProfileFlag() {
        guard persistence.wasLegacyProfileComplete() else { return }
        if let userId = lastUserId {
            persistence.setProfileComplete(true, userId: userId)
        }
        persistence.clearLegacyProfileComplete()
    }

    private func beginOnboardingFlow() {
        guard let firstStep = onboardingConfiguration.firstStep else {
            currentState = .complete
            return
        }
        currentState = AuthState(onboardingStep: firstStep)
    }

    private func applyOnboardingTransition(_ step: AuthOnboardingStep?) {
        guard let step = step.map(normalizedOnboardingStep) else {
            currentState = .complete
            return
        }
        currentState = AuthState(onboardingStep: step)
    }

    private func normalizedOnboardingStep(_ step: AuthOnboardingStep) -> AuthOnboardingStep {
        if step == .notifications {
            return .streak
        }
        return step
    }

    private func persistedOnboardingStep(for state: AuthState) -> AuthOnboardingStep? {
        guard let step = state.onboardingStep else { return nil }

        // Leaving the one-time offer paywall should expire that offer.
        // On cold launch resume, continue at streak instead of returning to paywall.
        if step == .paywall {
            return .streak
        }

        return step
    }

    private func resolvedNextStep(after step: AuthOnboardingStep) -> AuthOnboardingStep? {
        let nextStep = onboardingConfiguration.nextStep(after: step)

        if step == .goals,
           nextStep == .starterPlan,
           sessionData.selectedStarterHabits.isEmpty {
            return onboardingConfiguration.nextStep(after: .starterPlan)
        }

        return nextStep
    }
}
