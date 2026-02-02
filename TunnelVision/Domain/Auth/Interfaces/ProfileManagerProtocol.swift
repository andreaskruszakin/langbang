import Foundation

@MainActor
public protocol ProfileManagerProtocol: AnyObject, Sendable {
    func fetchUserProfile()
    func updateProfile(username: String, displayName: String) async throws
    func createUserProfile(username: String, displayName: String) async throws -> AppUser?
    func updateShowHabitsOnPublicProfile(_ show: Bool) async throws
    func checkUsernameAvailability(_ username: String) async throws -> Bool
    func uploadProfileImage(data: Data) async throws -> String
}
