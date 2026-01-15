import Foundation
import Supabase
import UIKit
import CryptoKit

@MainActor
final class ProfileService {
    private let profileRepository: ProfileRepositoryProtocol
    private let habitRepository: HabitRepositoryProtocol
    private let sessionProvider: AuthSessionProviding

    init(
        profileRepository: ProfileRepositoryProtocol? = nil,
        habitRepository: HabitRepositoryProtocol? = nil,
        sessionProvider: AuthSessionProviding? = nil
    ) {
        let supabase = SupabaseManager.shared
        
        if let profileRepository {
            self.profileRepository = profileRepository
        } else {
            self.profileRepository = supabase.repositoryRegistry.profileRepository
        }
        
        if let habitRepository {
            self.habitRepository = habitRepository
        } else {
            self.habitRepository = supabase.repositoryRegistry.habitRepository
        }
        
        if let sessionProvider {
            self.sessionProvider = sessionProvider
        } else {
            self.sessionProvider = supabase.authStore
        }
    }

    func fetchProfile(id: UUID) async throws -> UserProfile? {
        #if DEBUG
        print("📌 [ProfileService] fetchProfile requested for id=\(id.supabaseString)")
        #endif
        return try await fetchProfiles(ids: [id]).first
    }

    func fetchProfiles(ids: [UUID]) async throws -> [UserProfile] {
        let rows = try await self.profileRepository.fetchProfilesExtended(ids: ids)
        return rows.map { row in
            UserProfile(
                id: row.id.supabaseString,
                username: row.username.trimmed,
                profileImageUrl: row.profile_image_url,
                createdAt: row.createdAt ?? Date(),
                stats: row.stats ?? UserStats(),
                showHabitsOnPublicProfile: row.show_habits_on_public_profile ?? true,
                isPremium: row.is_premium ?? false
            )
        }
    }

    func updateDisplayName(_ newDisplayName: String) async throws {
        guard let id = sessionProvider.getCurrentSession()?.userId else { throw ServiceError.notAuthenticated }
        try await self.profileRepository.updateProfileDisplayName(userId: id, displayName: newDisplayName)
    }

    func updateUsername(_ newUsername: String) async throws {
        guard let id = sessionProvider.getCurrentSession()?.userId else { throw ServiceError.notAuthenticated }
        try await self.profileRepository.updateProfileUsername(userId: id, username: newUsername)
    }

    func updateProfile(username: String, displayName: String) async throws {
        guard let id = sessionProvider.getCurrentSession()?.userId else { throw ServiceError.notAuthenticated }
        try await self.profileRepository.updateProfileInfo(userId: id, username: username, displayName: displayName)
    }
    
    func updateShowHabitsOnPublicProfile(_ show: Bool) async throws {
        guard let id = sessionProvider.getCurrentSession()?.userId else { throw ServiceError.notAuthenticated }
        try await self.profileRepository.updateProfileShowHabits(userId: id, show: show)
    }

    func upsertProfile(username: String, displayName: String) async throws -> UserProfile {
        guard let uid = sessionProvider.getCurrentSession()?.userId else {
            throw ServiceError.notAuthenticated
        }

        let exists = try await self.profileRepository.checkProfileExists(userId: uid)

        if exists {
            try await self.profileRepository.updateProfileInfo(userId: uid, username: username, displayName: displayName)
        } else {
            try await self.profileRepository.insertProfile(userId: uid, username: username, displayName: displayName)
        }

        return UserProfile(
            id: uid.supabaseString,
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
        
        if let uid = sessionProvider.getCurrentSession()?.userId.uuidString.lowercased() {
            versionedPath = "\(uid)/avatars/avatar_\(hash).jpg"
        } else {
            versionedPath = filePath
        }
        let cacheControl = "public, max-age=31536000, s-maxage=31536000, immutable"
        try await self.profileRepository.uploadProfileImage(
            path: versionedPath,
            data: imageData,
            contentType: "image/jpeg",
            cacheControl: cacheControl
        )
        return try await self.profileRepository.getProfileImageURL(path: versionedPath)
    }

    func updateProfileImageURL(_ url: String) async throws {
        guard let id = sessionProvider.getCurrentSession()?.userId else { throw ServiceError.notAuthenticated }
        #if DEBUG
        print("[ProfileService] updateProfileImageURL id=\(id.supabaseString) url=\(url)")
        #endif
        try await self.profileRepository.updateProfileImageUrl(userId: id, url: url)
    }

    // MARK: Username availability
    func isUsernameAvailable(_ username: String) async throws -> Bool {
        try await self.profileRepository.checkUsernameAvailable(username: username)
    }

    // MARK: - Metrics
    func fetchHabitCompletionCount(userId: UUID) async throws -> Int {
        let rows = try await self.habitRepository.fetchAllCompletedHabits(userId: userId)
        return rows.count
    }
    
    // MARK: Profile status
    enum ProfileStatus { case complete, needsInfo }

    func profileStatus(for id: UUID) async throws -> ProfileStatus {
        let rows = try await self.profileRepository.fetchProfilesExtended(ids: [id])
        guard let row = rows.first else {
            return .needsInfo
        }
        let username = row.username.trimmed
        let displayName = row.displayName.trimmed
        let isDefaultUsername = (username.lowercased().hasPrefix("user_"))
        let isDefaultDisplay: Bool = {
            let lowered = displayName.lowercased()
            return lowered.isEmpty || lowered == "new user"
        }()
        let isComplete = (!username.isEmpty) && (!displayName.isEmpty) && !isDefaultUsername && !isDefaultDisplay
        return isComplete ? .complete : .needsInfo
    }
}
