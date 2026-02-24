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
            // Persist completed state for cold launch
            if currentState == .complete, let userId = authStore.session?.userId ?? lastUserId {
                persistence.setProfileComplete(true, userId: userId)
            }
        }
    }

    public var sessionData = OnboardingSessionData()

    public var isCheckingProfile: Bool {
        currentState == .checkingProfile
    }

    public var isSavingStarterHabit = false
    public var starterHabitErrorMessage: String?

    private let authStore: AuthStore
    private let persistence: AuthPersistenceProtocol
    private let profileStatusProvider: ProfileStatusProviding
    private let visionProvider: OnboardingVisionProviding
    private let starterHabitMutationService: HabitMutationServiceProtocol?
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
        starterHabitMutationService: HabitMutationServiceProtocol? = nil,
        onboardingConfiguration: AuthOnboardingFlowConfiguration = .default
    ) {
        self.authStore = authStore
        self.persistence = persistence
        self.profileStatusProvider = profileStatusProvider
        self.visionProvider = visionProvider
        self.starterHabitMutationService = starterHabitMutationService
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
                    self.beginOnboardingFlow()
                case .complete:
                    self.currentState = .complete
                }
            } catch {
                // Offline fallback: use persisted state
                if wasProfileComplete {
                    self.currentState = .complete
                } else {
                    self.beginOnboardingFlow()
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
        let nextStep = onboardingConfiguration.nextStep(after: step)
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

    public func clearStarterHabitError() {
        starterHabitErrorMessage = nil
    }

    public func persistStarterHabitAndContinue() async {
        guard !isSavingStarterHabit else { return }

        let selectedStarterHabit = sessionData.selectedStarterHabit?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !selectedStarterHabit.isEmpty else {
            continueOnboarding()
            return
        }

        guard let starterHabitMutationService else {
            continueOnboarding()
            return
        }

        isSavingStarterHabit = true
        starterHabitErrorMessage = nil
        defer { isSavingStarterHabit = false }

        visionProvider.setOnboardingVision(
            name: sessionData.selectedVision,
            emoji: sessionData.selectedVisionEmoji
        )

        let draft = starterHabitDraft(
            title: selectedStarterHabit,
            emoji: sessionData.selectedStarterHabitEmoji
        )

        do {
            if let existingStarterHabitId = sessionData.createdStarterHabitId {
                _ = try await starterHabitMutationService.updateHabit(
                    id: existingStarterHabitId,
                    from: draft
                )
            } else {
                let created = try await starterHabitMutationService.createHabit(from: draft)
                sessionData.createdStarterHabitId = created.id
            }
            continueOnboarding()
        } catch {
            // Recovery path: if stored habit id is stale/deleted, try creating a fresh one once.
            if sessionData.createdStarterHabitId != nil {
                do {
                    let created = try await starterHabitMutationService.createHabit(from: draft)
                    sessionData.createdStarterHabitId = created.id
                    continueOnboarding()
                    return
                } catch {
                    starterHabitErrorMessage = error.asDomainError.localizedDescription
                    return
                }
            }
            starterHabitErrorMessage = error.asDomainError.localizedDescription
        }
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
        isSavingStarterHabit = false
        starterHabitErrorMessage = nil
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
        guard let step else {
            currentState = .complete
            return
        }
        currentState = AuthState(onboardingStep: step)
    }

    private func starterHabitDraft(title: String, emoji: String?) -> HabitDraft {
        HabitDraft(
            name: title,
            emoji: emoji,
            type: .track,
            selectedDays: Set(1...7),
            reminderOn: false,
            goalEnabled: false,
            goalValue: nil,
            goalUnit: nil
        )
    }
}
