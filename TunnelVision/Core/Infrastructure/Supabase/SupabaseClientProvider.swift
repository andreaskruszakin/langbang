import Foundation
import Supabase

/// Owns the SupabaseClient instance.
/// This is a simple container that can be shared across the app.
/// Created once at app launch (via AppContainer) and injected where needed.
@MainActor
public final class SupabaseClientProvider {

    // MARK: - Public Properties
    
    public let client: SupabaseClient

    // MARK: - Init
    
    public init(
        supabaseURL: URL,
        supabaseKey: String
    ) {
        let options = SupabaseClientOptions(
            auth: .init(emitLocalSessionAsInitialSession: true)
        )
        self.client = SupabaseClient(
            supabaseURL: supabaseURL,
            supabaseKey: supabaseKey,
            options: options
        )
    }
}