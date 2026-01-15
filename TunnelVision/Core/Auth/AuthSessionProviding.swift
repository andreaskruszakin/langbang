import Foundation

/// Protocol for objects that can provide the current user session.
/// Designed to be Sendable so it can be passed to background services.
public protocol AuthSessionProviding: Sendable {
    /// Returns the current user session, if one exists.
    func getCurrentSession() -> UserSession?
}
