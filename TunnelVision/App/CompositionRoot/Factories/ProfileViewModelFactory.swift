import Foundation

@MainActor
protocol ProfileViewModelFactory {
    var profileManagerService: ProfileManagerProtocol { get }
    var friendsServiceProtocol: FriendsServiceProtocol { get }
    var avatarStoreProtocol: AvatarStoreProtocol { get }
    func makeProfileViewModel() -> ProfileViewModel
    func makeFriendsViewModel() -> FriendsViewModel
    func makeLeaderboardViewModel() -> LeaderboardViewModel
    func makeReferralCodeViewModel() -> ReferralCodeViewModel
    func makePublicProfileViewModel(userId: UUID, prefill: PublicProfilePrefill?) -> PublicProfileViewModel
    func makeStreakDetailViewModel(streakCount: Int) -> StreakDetailViewModel
}
