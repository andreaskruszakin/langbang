import Foundation
import Supabase

/// A registry responsible for providing instances of all repositories.
///
/// This class acts as the single source of truth for repository instances.
/// It uses lazy initialization to ensure repositories are only created when needed.
public final class RepositoryRegistry {
    private let client: SupabaseClient
    
    // MARK: - Repositories
    
    public lazy var repository: RepositoryProtocol = Repository(client: client)
    public lazy var secondaryRepository: SecondaryRepositoryProtocol = SecondaryRepository(client: client)
    
    // MARK: - Init
    
    public init(client: SupabaseClient) {
        self.client = client
    }
}
