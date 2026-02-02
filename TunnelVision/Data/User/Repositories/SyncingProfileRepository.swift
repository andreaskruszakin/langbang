import Foundation

final class SyncingProfileRepository: ProfileRepositoryProtocol {
    private let local: LocalProfileRepository
    private let remote: ProfileRepositoryProtocol
    private let syncTracker: SyncTracker

    init(local: LocalProfileRepository, remote: ProfileRepositoryProtocol, syncTracker: SyncTracker) {
        self.local = local
        self.remote = remote
        self.syncTracker = syncTracker
    }

    func fetchProfile(id: UUID) async throws -> AppUser {
        if let cached = await local.fetchProfile(id: id) {
            let syncKey = "profile_\(id.uuidString.lowercased())"
            if await syncTracker.startSync(key: syncKey) {
                Task {
                    do {
                        let fresh = try await remote.fetchProfile(id: id)
                        await local.upsertProfile(fresh)
                        await syncTracker.endSync(key: syncKey, success: true)
                    } catch {
                        await syncTracker.endSync(key: syncKey, success: false)
                    }
                }
            }
            return cached
        }
        
        let profile = try await remote.fetchProfile(id: id)
        await local.upsertProfile(profile)
        return profile
    }

    func fetchProfiles(ids: [UUID]) async throws -> [AppUser] {
        // Batch fetches aren't typically cached locally in this app
        try await remote.fetchProfiles(ids: ids)
    }

    func fetchProfiles(query: String, limit: Int) async throws -> [AppUser] {
        try await remote.fetchProfiles(query: query, limit: limit)
    }

    func fetchCurrentProfile() async throws -> AppUser? {
        // Current profile logic usually depends on auth session
        try await remote.fetchCurrentProfile()
    }

    func createProfile(_ user: AppUser) async throws -> AppUser {
        let profile = try await remote.createProfile(user)
        await local.upsertProfile(profile)
        return profile
    }

    func updateProfile(_ user: AppUser) async throws -> AppUser {
        let profile = try await remote.updateProfile(user)
        await local.upsertProfile(profile)
        return profile
    }

    func updateProfileFields(id: UUID, username: String?, displayName: String?, profileImageUrl: String?, showHabitsOnPublicProfile: Bool?) async throws -> AppUser {
        let profile = try await remote.updateProfileFields(id: id, username: username, displayName: displayName, profileImageUrl: profileImageUrl, showHabitsOnPublicProfile: showHabitsOnPublicProfile)
        await local.upsertProfile(profile)
        return profile
    }

    func deleteProfile(id: UUID) async throws {
        try await remote.deleteProfile(id: id)
    }

    func createUserReport(_ report: UserReport) async throws -> UserReport {
        try await remote.createUserReport(report)
    }

    func fetchUsernameAvailability(username: String) async throws -> Bool {
        try await remote.fetchUsernameAvailability(username: username)
    }

    func createProfileImage(path: String, data: Data, contentType: String, cacheControl: String) async throws {
        try await remote.createProfileImage(path: path, data: data, contentType: contentType, cacheControl: cacheControl)
    }

    func fetchProfileImageURL(path: String) async throws -> URL {
        try await remote.fetchProfileImageURL(path: path)
    }
}
