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
        let remote = RemoteHabitRepository(client: client)
        let local = LocalHabitRepository()
        return SyncingHabitRepository(local: local, remote: remote)
    }()
    public lazy var profileRepository: ProfileRepositoryProtocol = {
        let remote = RemoteProfileRepository(client: client)
        let local = LocalProfileRepository()
        return SyncingProfileRepository(local: local, remote: remote)
    }()
    public lazy var visionRepository: VisionRepositoryProtocol = {
        let remote = RemoteVisionRepository(client: client)
        let local = LocalVisionRepository()
        return SyncingVisionRepository(local: local, remote: remote)
    }()
    public lazy var edgeRepository: EdgeRepositoryProtocol = RemoteEdgeRepository(client: client)
    public lazy var friendRepository: FriendRepositoryProtocol = {
        let remote = RemoteFriendRepository(client: client)
        let local = LocalFriendRepository()
        return SyncingFriendRepository(local: local, remote: remote)
    }()
    
    public lazy var habitDisableStateRepository: HabitDisableStateProtocol = LocalHabitDisableStateRepository()
    

    // MARK: - Init
    
    public init(client: SupabaseClient) {
        self.client = client
    }
}