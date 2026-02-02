import Foundation

/// Represents the global state of the application's focus system.
/// This follows the Unidirectional Data Flow (UDF) pattern.
public enum FocusState: Codable, Equatable, Sendable {
    /// No focus sessions are active.
    case idle
    
    /// One or more focus sessions are currently active.
    /// The system should be applying shields for the union of all session tokens.
    case active(sessions: [FocusSession])
    
    /// The focus system is paused.
    /// In this state, shields are typically lifted, but the session context is preserved.
    case paused(sessions: [FocusSession], resumeAt: Date?)
    
    /// Returns the active sessions if any, otherwise an empty array.
    public var activeSessions: [FocusSession] {
        switch self {
        case .idle:
            return []
        case .active(let sessions), .paused(let sessions, _):
            return sessions
        }
    }
    
    /// Returns true if there is at least one active session.
    public var isFocusing: Bool {
        if case .active = self { return true }
        return false
    }
}
