import Foundation
import Supabase
import UIKit
import CryptoKit

final class ProfileService {
    private let repository: RepositoryProtocol
    private let getCurrentUserId: () -> UUID?

    init(
        repository: RepositoryProtocol = SupabaseManager.shared.repositoryRegistry.repository,
        getCurrentUserId: @escaping () -> UUID?
    ) {
        self.repository = repository
        self.getCurrentUserId = getCurrentUserId
    }

    func fetchProfile(id: UUID) async throws -> UserProfile? {
        #if DEBUG
        print("📌 [ProfileService] fetchProfile requested for id=\(id.uuidString.lowercased())")
        #endif
        return try await fetchProfiles(ids: [id]).first
    }

    func fetchProfiles(ids: [UUID]) async throws -> [UserProfile] {
        let rows = try await repository.fetchProfilesExtended(ids: ids)
        return rows.map { row in
            UserProfile(
                id: row.id.uuidString.lowercased(),
                username: row.username.trimmingCharacters(in: .whitespacesAndNewlines),
                profileImageUrl: row.profile_image_url,
                createdAt: row.createdAt ?? Date(),
                stats: row.stats ?? UserStats(),
                showHabitsOnPublicProfile: row.show_habits_on_public_profile ?? true,
                isPremium: row.is_premium ?? false
            )
        }
    }

    func updateDisplayName(_ newDisplayName: String) async throws {
        guard let id = getCurrentUserId() else { throw ServiceError.notAuthenticated }
        try await repository.updateProfileDisplayName(userId: id, displayName: newDisplayName)
    }

    func updateUsername(_ newUsername: String) async throws {
        guard let id = getCurrentUserId() else { throw ServiceError.notAuthenticated }
        try await repository.updateProfileUsername(userId: id, username: newUsername)
    }

    func updateProfile(username: String, displayName: String) async throws {
        guard let id = getCurrentUserId() else { throw ServiceError.notAuthenticated }
        try await repository.updateProfileInfo(userId: id, username: username, displayName: displayName)
    }
    
    func updateShowHabitsOnPublicProfile(_ show: Bool) async throws {
        guard let id = getCurrentUserId() else { throw ServiceError.notAuthenticated }
        try await repository.updateProfileShowHabits(userId: id, show: show)
    }

    func upsertProfile(username: String, displayName: String) async throws -> UserProfile {
        guard let uid = getCurrentUserId() else {
            throw ServiceError.notAuthenticated
        }

        let exists = try await repository.checkProfileExists(userId: uid)

        if exists {
            try await repository.updateProfileInfo(userId: uid, username: username, displayName: displayName)
        } else {
            try await repository.insertProfile(userId: uid, username: username, displayName: displayName)
        }

        return UserProfile(
            id: uid.uuidString.lowercased(),
            username: username,
            profileImageUrl: nil,
            createdAt: Date(),
            stats: UserStats(activeVisions: 0, identities: 0),
            showHabitsOnPublicProfile: true,
            isPremium: false
        )
    }

    func uploadAvatar(_ imageData: Data, filePath: String) async throws -> URL {
        // Compute short content hash to version the filename (immutable-by-path)
        let hash = Insecure.SHA1.hash(data: imageData).prefix(5).map { String(format: "%02x", $0) }.joined()
        // Prefer JPEG for compatibility; WebP is handled by render at read time
        let versionedPath: String
        if let uid = getCurrentUserId()?.uuidString.lowercased() {
            versionedPath = "\(uid)/avatars/avatar_\(hash).jpg"
        } else {
            versionedPath = filePath
        }
        let cacheControl = "public, max-age=31536000, s-maxage=31536000, immutable"
        try await repository.uploadProfileImage(
            path: versionedPath,
            data: imageData,
            contentType: "image/jpeg",
            cacheControl: cacheControl
        )
        return try await repository.getProfileImageURL(path: versionedPath)
    }

    func updateProfileImageURL(_ url: String) async throws {
        guard let id = getCurrentUserId() else { throw ServiceError.notAuthenticated }
        #if DEBUG
        print("[ProfileService] updateProfileImageURL id=\(id.uuidString.lowercased()) url=\(url)")
        #endif
        try await repository.updateProfileImageURL(userId: id, url: url)
    }

    // MARK: Username availability
    func isUsernameAvailable(_ username: String) async throws -> Bool {
        try await repository.checkUsernameAvailable(username: username)
    }

    // MARK: - Metrics
    func fetchHabitCompletionCount(userId: UUID) async throws -> Int {
        let rows = try await repository.fetchHabitCompletionDays(userId: userId)
        return rows.count
    }

    func fetchUserStats(userId: UUID) async throws -> UserStats? {
        let row = try await repository.fetchUserStats(userId: userId)
        return row?.stats
    }

    // MARK: Profile status
    enum ProfileStatus { case complete, needsInfo }

    func profileStatus(for id: UUID) async throws -> ProfileStatus {
        let rows = try await repository.fetchProfilesExtended(ids: [id])
        guard let row = rows.first else {
            return .needsInfo
        }
        let username = row.username.trimmingCharacters(in: .whitespacesAndNewlines)
        let displayName = row.displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        let isDefaultUsername = (username.lowercased().hasPrefix("user_"))
        let isDefaultDisplay: Bool = {
            let lowered = displayName.lowercased()
            return lowered.isEmpty || lowered == "new user"
        }()
        let isComplete = (!username.isEmpty) && (!displayName.isEmpty) && !isDefaultUsername && !isDefaultDisplay
        return isComplete ? .complete : .needsInfo
    }
}

private extension ProfileService {
    // Removed ProfileRow as we use UserProfileRow from repository
}


