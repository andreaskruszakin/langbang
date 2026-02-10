import Foundation

// MARK: - Sub-Facades

public protocol UserDataFacade: Sendable {
    var profileRepository: ProfileRepositoryProtocol { get }
}

public protocol UserProfileFacade: Sendable {
    var service: ProfileServiceProtocol { get }
    var manager: ProfileManagerProtocol { get }
    var dashboardService: ProfileDashboardServiceProtocol { get }
}

public protocol UserSocialFacade: Sendable {
    var friends: FriendsServiceProtocol { get }
    var leaderboard: LeaderboardServiceProtocol { get }
    var avatarStore: AvatarStoreProtocol { get }
    var referral: ReferralServiceProtocol { get }
}

// MARK: - User Facade

public protocol UserFacadeProtocol: AnyObject {
    var data: UserDataFacade { get }
    var profile: UserProfileFacade { get }
    var social: UserSocialFacade { get }
    
    var loginStreak: AuthLoginStreakServiceProtocol { get }
    var habitStats: HabitStatsServiceProtocol { get }
}
