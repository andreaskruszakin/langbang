import Foundation

@MainActor
public protocol AuthSignOutProviding {
    /// Performs sign out operation.
    func signOut() async throws
}
