import Foundation

@MainActor
final class ProfileFactory: ProfileViewModelFactory {
    var profileManager: ProfileManager {
        _profileManager
    }
    
    var friendsService: FriendsService {
        _friendsService
    }
    
    var avatarStore: AvatarStore {
        _avatarStore
    }
    
    private let _profileManager: ProfileManager
    private let _friendsService: FriendsService
    private let _avatarStore: AvatarStore
    private let authStore: AuthStore
    private let profileService: ProfileService
    private let dashboardService: ProfileDashboardService
    private let loginStreakService: AuthLoginStreakService
    private let contactsService: ContactsServiceProtocol
    private let leaderboardService: LeaderboardServiceProtocol
    private let habitStatsService: HabitStatsServiceProtocol
    private let habitQueryService: HabitQueryServiceType
    
    init(
        authStore: AuthStore,
        profileService: ProfileService,
        dashboardService: ProfileDashboardService,
        loginStreakService: AuthLoginStreakService,
        friendsService: FriendsService,
        avatarStore: AvatarStore,
        contactsService: ContactsServiceProtocol,
        leaderboardService: LeaderboardServiceProtocol,
        habitStatsService: HabitStatsServiceProtocol,
        habitQueryService: HabitQueryServiceType,
        profileManager: ProfileManager
    ) {
        self.authStore = authStore
        self.profileService = profileService
        self.dashboardService = dashboardService
        self.loginStreakService = loginStreakService
        self._friendsService = friendsService
        self._avatarStore = avatarStore
        self.contactsService = contactsService
        self.leaderboardService = leaderboardService
        self.habitStatsService = habitStatsService
        self.habitQueryService = habitQueryService
        self._profileManager = profileManager
    }
    
    func makeProfileViewModel() -> ProfileViewModel {
        ProfileViewModel(
            authStore: authStore,
            profileService: profileService,
            dashboardService: dashboardService,
            loginStreakService: loginStreakService
        )
    }
    
    func makeFriendsViewModel() -> FriendsViewModel {
        FriendsViewModel(
            friendsService: friendsService,
            avatarStore: avatarStore,
            contactsService: contactsService
        )
    }
    
    func makeLeaderboardViewModel() -> LeaderboardViewModel {
        LeaderboardViewModel(
            service: leaderboardService,
            authStore: authStore,
            avatarStore: avatarStore
        )
    }
    
    func makePublicProfileViewModel(userId: UUID, prefill: PublicProfilePrefill?) -> PublicProfileViewModel {
        PublicProfileViewModel(
            userId: userId,
            authStore: authStore,
            profileService: profileService,
            friendsService: friendsService,
            habitStats: habitStatsService,
            avatarStore: avatarStore,
            dashboardService: dashboardService,
            prefill: prefill
        )
    }
    
    func makeStreakDetailViewModel(streakCount: Int) -> StreakDetailViewModel {
        StreakDetailViewModel(
            streakCount: streakCount,
            queryService: habitQueryService,
            loginStreakService: loginStreakService
        )
    }
}
