import Foundation

public protocol ProfileServiceProtocol: ProfileStatusProviding, Sendable {
    func fetchProfile(id: UUID) async throws -> AppUser?
    func fetchProfiles(ids: [UUID]) async throws -> [AppUser]
    func updateDisplayName(_ newDisplayName: String) async throws
    func updateUsername(_ newUsername: String) async throws
    func updateProfile(username: String, displayName: String) async throws
    func updateShowHabitsOnPublicProfile(_ show: Bool) async throws
    func upsertProfile(username: String, displayName: String) async throws -> AppUser
    func uploadAvatar(_ imageData: Data, filePath: String) async throws -> URL
    func updateProfileImageURL(_ url: String) async throws
    func isUsernameAvailable(_ username: String) async throws -> Bool
    func fetchHabitCompletionCount(userId: UUID) async throws -> Int
}
