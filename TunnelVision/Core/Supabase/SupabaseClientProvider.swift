import Foundation
import Supabase

/// Owns the SupabaseClient and RealtimeHub instances.
/// This is a simple container that can be shared across the app.
/// Created once at app launch and injected where needed.
@MainActor
final class SupabaseClientProvider {

    static let shared = SupabaseClientProvider()
    
    // MARK: - Public Properties
    
    let client: SupabaseClient

    // MARK: - Init
    
    init(
        supabaseURL: URL? = nil,
        supabaseKey: String? = nil
    ) {
        let url = supabaseURL ?? SupabaseConfig.url
        let key = supabaseKey ?? SupabaseConfig.anonKey
        let options = SupabaseClientOptions(
            auth: .init(emitLocalSessionAsInitialSession: true)
        )
        self.client = SupabaseClient(
            supabaseURL: url,
            supabaseKey: key,
            options: options
        )
    }
}
