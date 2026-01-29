import Foundation
import Supabase

/// A registry responsible for providing instances of all repositories.
///
/// This class acts as the single source of truth for repository instances.
/// It uses lazy initialization to ensure repositories are only created when needed.
public final class RepositoryRegistry {
    private let client: SupabaseClient
    
    // MARK: - Clean Architecture Repositories (return Domain Models)
    public lazy var habitRepository: HabitRepositoryProtocol = {
        let remote = HabitRepository(client: client)
        let cached = CachedHabitRepository(remote: remote)
        return SyncingHabitRepository(remote: cached)
    }()
    public lazy var habitSummaryRepository: HabitSummaryRepositoryProtocol = HabitSummaryRepository(client: client)
    public lazy var profileRepository: ProfileRepositoryProtocol = ProfileRepository(client: client)
    public lazy var visionRepository: VisionRepositoryProtocol = VisionRepository(client: client)
    public lazy var edgeRepository: EdgeRepositoryProtocol = EdgeRepository(client: client)
    lazy var friendRepository: FriendRepositoryProtocol = SupabaseFriendRepository(client: client)
    

    // MARK: - Init
    
    public init(client: SupabaseClient) {
        self.client = client
    }
}
