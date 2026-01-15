import Foundation
import Auth

/// Read-only interface for authentication state.
/// ViewModels should depend on this protocol rather than the concrete store.
@MainActor
public protocol AuthStoreProtocol {
    /// True if the user has an active session.
    var isAuthenticated: Bool { get }
    
    /// The low-level Supabase User object.
    var currentUser: User? { get }
    
    /// The application-specific user profile.
    var userProfile: UserProfile? { get }
    
    /// True if an authentication or profile operation is in progress.
    var isLoading: Bool { get }
    
    /// The last error message, if any.
    var error: String? { get }
    
    /// True if the initial session check has completed.
    var isInitialized: Bool { get }
}
