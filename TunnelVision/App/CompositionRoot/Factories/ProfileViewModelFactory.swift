import Foundation

@MainActor
protocol ProfileViewModelFactory {
    var profileManager: ProfileManager { get }
    var friendsService: FriendsService { get }
    var avatarStore: AvatarStore { get }
    func makeProfileViewModel() -> ProfileViewModel
    func makeFriendsViewModel() -> FriendsViewModel
    func makeLeaderboardViewModel() -> LeaderboardViewModel
    func makePublicProfileViewModel(userId: UUID, prefill: PublicProfilePrefill?) -> PublicProfileViewModel
    func makeStreakDetailViewModel(streakCount: Int) -> StreakDetailViewModel
}
