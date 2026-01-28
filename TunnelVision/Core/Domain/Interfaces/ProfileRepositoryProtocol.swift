import Foundation

public protocol ProfileRepositoryProtocol: Sendable {
    // Standard CRUD
    func fetchProfile(id: UUID) async throws -> AppUser
    func fetchProfiles(ids: [UUID]) async throws -> [AppUser]
    func fetchProfiles(query: String, limit: Int) async throws -> [AppUser]
    func fetchCurrentProfile() async throws -> AppUser?
    func createProfile(_ user: AppUser) async throws -> AppUser
    func updateProfile(_ user: AppUser) async throws -> AppUser
    func updateProfileFields(
        id: UUID,
        username: String?,
        displayName: String?,
        profileImageUrl: String?,
        showHabitsOnPublicProfile: Bool?
    ) async throws -> AppUser
    func deleteProfile(id: UUID) async throws
    func createUserReport(_ report: UserReport) async throws -> UserReport

    // Utility
    func fetchUsernameAvailability(username: String) async throws -> Bool

    // Storage
    func createProfileImage(path: String, data: Data, contentType: String, cacheControl: String) async throws
    func fetchProfileImageURL(path: String) async throws -> URL
}
