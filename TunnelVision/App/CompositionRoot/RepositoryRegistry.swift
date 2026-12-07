import Foundation
import Supabase

/// A registry responsible for providing instances of all repositories.
///
/// This class acts as the single source of truth for repository instances.
/// It uses lazy initialization to ensure repositories are only created when needed.
public final class RepositoryRegistry {
    private let client: SupabaseClient
    private let offlineStore: OfflineStore
    private let syncTracker: SyncTracker
    private let offlineMutationManager: OfflineMutationManager
    
    /// The server side of habits. Demo mode sets this to an in-memory backend before
    /// `habitRepository` is first read; left nil, it is the Supabase repository.
    var habitRemote: HabitRepositoryProtocol?

    // MARK: - Clean Architecture Repositories (return Domain Models)
    public lazy var habitRepository: HabitRepositoryProtocol = {
        let remote = habitRemote ?? RemoteHabitRepository(client: client)
        let local = LocalHabitRepository(store: offlineStore)
        return SyncingHabitRepository(
            local: local,
            remote: remote,
            outbox: offlineMutationManager,
            syncTracker: syncTracker
        )
    }()
    public lazy var profileRepository: ProfileRepositoryProtocol = {
        let remote = RemoteProfileRepository(client: client)
        let local = LocalProfileRepository(store: offlineStore)
        return SyncingProfileRepository(local: local, remote: remote, syncTracker: syncTracker)
    }()
    public lazy var visionRepository: VisionRepositoryProtocol = {
        let remote = RemoteVisionRepository(client: client)
        let local = LocalVisionRepository(store: offlineStore)
        return SyncingVisionRepository(local: local, remote: remote, syncTracker: syncTracker)
    }()
    public lazy var edgeRepository: EdgeRepositoryProtocol = RemoteEdgeRepository(client: client)
    public lazy var friendRepository: FriendRepositoryProtocol = {
        let remote = RemoteFriendRepository(client: client)
        let local = LocalFriendRepository(store: offlineStore)
        return SyncingFriendRepository(local: local, remote: remote, syncTracker: syncTracker)
    }()
    public lazy var habitReflectionRepository: HabitReflectionRepositoryProtocol = {
        RemoteHabitReflectionRepository(client: client)
    }()
    public lazy var habitHealthLinkRepository: HabitHealthLinkRepositoryProtocol = {
        RemoteHabitHealthLinkRepository(client: client)
    }()
    public lazy var rewardCardRepository: RewardCardRepositoryProtocol = {
        let remote = RemoteRewardCardRepository(client: client)
        let local = LocalRewardCardRepository()
        return SyncingRewardCardRepository(local: local, remote: remote)
    }()
    public lazy var referralRepository: ReferralRepositoryProtocol = {
        RemoteReferralRepository(client: client)
    }()
    
    public lazy var habitDisableStateRepository: HabitDisableStateProtocol = LocalHabitDisableStateRepository(userDefaults: .standard)

    public lazy var limitsRepository: LimitsRepositoryProtocol = {
        RemoteLimitsRepository(client: client)
    }()
    public lazy var unlockRequestRepository: UnlockRequestRepositoryProtocol = {
        RemoteUnlockRequestRepository(client: client)
    }()

    // MARK: - Init
    
    public init(
        client: SupabaseClient,
        offlineStore: OfflineStore,
        syncTracker: SyncTracker,
        offlineMutationManager: OfflineMutationManager
    ) {
        self.client = client
        self.offlineStore = offlineStore
        self.syncTracker = syncTracker
        self.offlineMutationManager = offlineMutationManager
    }
}
