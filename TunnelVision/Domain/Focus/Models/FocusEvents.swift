import Foundation

/// Events that can trigger a state change in the FocusEngine.
public enum FocusEvent: Sendable {
    case start(FocusSession)
    case stop(id: UUID)
    case syncSchedules([FocusSession])
    case syncLimits([FocusSession])
    /// Temporarily exempts specific tokens from shields until the session expires.
    case grantAccess(FocusSession)
    case pause
    case resume
    case tick(now: Date)
    case rehydrate(FocusState)
}

/// Side effects produced by the FocusEngine that must be handled by Effectors.
public enum FocusEffect: Equatable, Sendable {
    case applyShields(sessions: [FocusSession])
    case clearShields
    case saveState(FocusState)
    case scheduleNotification(FocusSession)
    case cancelNotification(id: UUID)
}
