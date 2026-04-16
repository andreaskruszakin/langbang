import Foundation
import Observation
import FamilyControls

/// The central coordinator for the Focus system.
@MainActor
@Observable
public final class FocusOrchestrator: FocusServiceProtocol {
    
    // MARK: - State
    
    public private(set) var state: FocusState = .idle
    
    /// Current FamilyControls authorization status
    public var authorizationStatus: FocusAuthorizationStatus {
        switch AuthorizationCenter.shared.authorizationStatus {
        case .approved: return .approved
        case .approvedWithDataAccess: return .approved
        case .denied: return .denied
        case .notDetermined: return .notDetermined
        @unknown default: return .notDetermined
        }
    }
    
    public func requestAuthorization() async -> Bool {
        do {
            try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
            return authorizationStatus == .approved
        } catch {
            return false
        }
    }
    
    // MARK: - Effectors
    
    private let shieldEffector = ShieldEffector()
    private let persistenceEffector = PersistenceEffector()
    private var tickTask: Task<Void, Never>?
    private var effectsTask: Task<Void, Never>?
    
    public init() {
        // Try to rehydrate state on init
        if let savedState = persistenceEffector.load() {
            self.state = savedState
            // Avoid clearing extension-owned Screen Time shields on launch when the
            // persisted app state is idle or paused. App/extension state is fully
            // recomputed during startup refresh, but active app-managed sessions
            // should still be restored immediately.
            if case .active = savedState {
                execute(FocusEngine.reduce(state: .idle, event: .rehydrate(savedState)).1)
            }
        }
        setupTickTimer()
    }
    
    // MARK: - Timer
    
    private func setupTickTimer() {
        tickTask?.cancel()
        tickTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard let self = self else { break }
                self.send(.tick(now: Date.now))
            }
        }
    }
    
    // MARK: - Public API
    
    /// Sends an event to the FocusEngine to trigger a state change.
    public func send(_ event: FocusEvent) {
        let (newState, effects) = FocusEngine.reduce(state: state, event: event)
        
        self.state = newState
        
        // Execute effects
        execute(effects)
    }
    
    // MARK: - Private Helpers
    
    private func execute(_ effects: [FocusEffect]) {
        guard !effects.isEmpty else { return }

        let previousEffectsTask = effectsTask
        effectsTask = Task { [weak self, effects] in
            _ = await previousEffectsTask?.result
            guard let self else { return }
            await self.runEffects(effects)
        }
    }

    private func runEffects(_ effects: [FocusEffect]) async {
        for effect in effects {
            switch effect {
            case .applyShields(let sessions):
                await shieldEffector.applyShields(for: sessions)

            case .clearShields:
                await shieldEffector.clearShields()

            case .saveState(let state):
                persistenceEffector.save(state: state)

            case .scheduleNotification(let session):
                // TODO: Implement NotificationEffector
                #if DEBUG
                print("🔔 [FocusOrchestrator] Should schedule notification for \(session.name)")
                #endif

            case .cancelNotification(let id):
                // TODO: Implement NotificationEffector
                #if DEBUG
                print("🔔 [FocusOrchestrator] Should cancel notification for \(id)")
                #endif
            }
        }
    }
}
