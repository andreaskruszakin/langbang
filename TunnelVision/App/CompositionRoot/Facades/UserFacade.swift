import Foundation

public final class UserFacade: UserFacadeProtocol {
    
    private struct DataFacade: UserDataFacade {
        let profileRepository: ProfileRepositoryProtocol
    }
    
    private struct ProfileFacade: UserProfileFacade {
        let service: ProfileServiceProtocol
        let manager: ProfileManagerProtocol
        let dashboardService: ProfileDashboardServiceProtocol
    }
    
    private struct SocialFacade: UserSocialFacade {
        let friends: FriendsServiceProtocol
        let leaderboard: LeaderboardServiceProtocol
        let avatarStore: AvatarStoreProtocol
        let referral: ReferralServiceProtocol
    }
    
    public let data: UserDataFacade
    public let profile: UserProfileFacade
    public let social: UserSocialFacade
    
    public let loginStreak: AuthLoginStreakServiceProtocol
    public let habitStats: HabitStatsServiceProtocol
    
    public init(
        profileRepository: ProfileRepositoryProtocol,
        profileService: ProfileServiceProtocol,
        profileManager: ProfileManagerProtocol,
        profileDashboardService: ProfileDashboardServiceProtocol,
        friendsService: FriendsServiceProtocol,
        leaderboardService: LeaderboardServiceProtocol,
        avatarStore: AvatarStoreProtocol,
        referralService: ReferralServiceProtocol,
        loginStreakService: AuthLoginStreakServiceProtocol,
        habitStatsService: HabitStatsServiceProtocol
    ) {
        self.data = DataFacade(profileRepository: profileRepository)
        self.profile = ProfileFacade(
            service: profileService,
            manager: profileManager,
            dashboardService: profileDashboardService
        )
        self.social = SocialFacade(
            friends: friendsService,
            leaderboard: leaderboardService,
            avatarStore: avatarStore,
            referral: referralService
        )
        self.loginStreak = loginStreakService
        self.habitStats = habitStatsService
    }
}
