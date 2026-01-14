import Foundation
import Supabase

/// A registry responsible for providing instances of all repositories.
///
/// This class acts as the single source of truth for repository instances.
/// It uses lazy initialization to ensure repositories are only created when needed.
public final class RepositoryRegistry {
    private let client: SupabaseClient
    
    // MARK: - Legacy Repositories (return Row types)
    public lazy var habitRepository: HabitRepositoryProtocol = HabitRepository(client: client)
    public lazy var socialRepository: SocialRepositoryProtocol = SocialRepository(client: client)
    public lazy var profileRepository: ProfileRepositoryProtocol = ProfileRepository(client: client)
    public lazy var visionRepository: VisionRepositoryProtocol = VisionRepository(client: client)
    public lazy var edgeRepository: EdgeRepositoryProtocol = EdgeRepository(client: client)

    // MARK: - Clean Architecture Repositories (return Domain Models)
    lazy var userRepository: UserRepositoryProtocol = SupabaseUserRepository(client: client)
    lazy var friendRepository: FriendRepositoryProtocol = SupabaseFriendRepository(client: client)
    lazy var visionGroupRepository: VisionGroupRepositoryProtocol = SupabaseVisionGroupRepository(client: client)
    lazy var habitOccurrenceRepository: HabitOccurrenceRepositoryProtocol = SupabaseHabitOccurrenceRepository(client: client)

    // MARK: - Init
    
    public init(client: SupabaseClient) {
        self.client = client
    }
}
