import Foundation

public protocol ProfileRepositoryProtocol {

    func fetchUserProfile(id: UUID) async throws -> UserProfileRow
    func fetchUserProfiles(ids: [UUID]) async throws -> [UserProfileRow]
    func fetchFullProfiles(ids: [UUID]) async throws -> [UserProfileRow]

    func updateProfileDisplayName(userId: UUID, displayName: String) async throws
    func updateProfileUsername(userId: UUID, username: String) async throws
    func updateProfile(userId: UUID, username: String, displayName: String) async throws
    
    func insertProfile(userId: UUID, username: String, displayName: String) async throws
    func updateProfileImageUrl(userId: UUID, url: String) async throws
    func checkProfileExists(userId: UUID) async throws -> Bool
    func checkUsernameAvailable(username: String) async throws -> Bool

    func uploadProfileImage(path: String, data: Data, contentType: String, cacheControl: String) async throws
    func getProfileImageURL(path: String) async throws -> URL

    func fetchProfileLite(userId: UUID) async throws -> UserProfileRow?
    func fetchProfilesExtended(ids: [UUID]) async throws -> [UserProfileRow]

    func updateProfileInfo(userId: UUID, username: String, displayName: String) async throws

    func updatePremiumStatus(userId: UUID, isPremium: Bool) async throws
    func searchProfiles(query: String, limit: Int) async throws -> [UserProfileRow]   

    func fetchUserStats(userId: UUID) async throws -> UserStats?
    func updateUserStats(userId: UUID, stats: UserStats) async throws

    func createReport(reporterId: UUID, reportedUserId: UUID, reason: String, details: String?) async throws
    func fetchLeaderboardProfiles(userIds: [UUID]) async throws -> [LeaderboardProfileRow]
    func updateProfileShowHabits(userId: UUID, show: Bool) async throws
}