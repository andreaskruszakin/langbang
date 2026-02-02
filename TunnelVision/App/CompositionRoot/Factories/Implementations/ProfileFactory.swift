import Foundation

@MainActor
final class ProfileFactory: ProfileViewModelFactory {
    let authStore: AuthStoreProtocol
    let profileService: ProfileServiceProtocol
    let dashboardService: ProfileDashboardServiceProtocol
    let loginStreakService: AuthLoginStreakServiceProtocol
    let friendsService: FriendsServiceProtocol
    let avatarStore: AvatarStoreProtocol
    let contactsService: ContactsServiceProtocol
    let leaderboardService: LeaderboardServiceProtocol
    let habitStatsService: HabitStatsServiceProtocol
    let habitQueryService: HabitQueryServiceType
    let profileManager: ProfileManagerProtocol
    
    var profileManagerService: ProfileManagerProtocol { profileManager }
    var friendsServiceProtocol: FriendsServiceProtocol { friendsService }
    var avatarStoreProtocol: AvatarStoreProtocol { avatarStore }
    
    init(
        authStore: AuthStoreProtocol,
        profileService: ProfileServiceProtocol,
        dashboardService: ProfileDashboardServiceProtocol,
        loginStreakService: AuthLoginStreakServiceProtocol,
        friendsService: FriendsServiceProtocol,
        avatarStore: AvatarStoreProtocol,
        contactsService: ContactsServiceProtocol,
        leaderboardService: LeaderboardServiceProtocol,
        habitStatsService: HabitStatsServiceProtocol,
        habitQueryService: HabitQueryServiceType,
        profileManager: ProfileManagerProtocol
    ) {
        self.authStore = authStore
        self.profileService = profileService
        self.dashboardService = dashboardService
        self.loginStreakService = loginStreakService
        self.friendsService = friendsService
        self.avatarStore = avatarStore
        self.contactsService = contactsService
        self.leaderboardService = leaderboardService
        self.habitStatsService = habitStatsService
        self.habitQueryService = habitQueryService
        self.profileManager = profileManager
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
            contactsService: contactsService,
            authStore: authStore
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
