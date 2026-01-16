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
        self.profileRepository = profileRepository ?? supabase.repositoryRegistry.profileRepository
        self.habitRepository = habitRepository ?? supabase.repositoryRegistry.habitRepository
        self.sessionProvider = sessionProvider ?? supabase.authStore
    }

    func fetchProfile(id: UUID) async throws -> UserProfile? {
        #if DEBUG
        print("📌 [ProfileService] fetchProfile requested for id=\(id.supabaseString)")
        #endif
        let user = try await self.profileRepository.fetchProfile(id: id)
        return mapToUserProfile(user)
    }

    func fetchProfiles(ids: [UUID]) async throws -> [UserProfile] {
        let users = try await self.profileRepository.fetchProfiles(ids: ids)
        return users.map { mapToUserProfile($0) }
    }

    func updateDisplayName(_ newDisplayName: String) async throws {
        guard let id = sessionProvider.getCurrentSession()?.userId else { throw ServiceError.notAuthenticated }
        _ = try await self.profileRepository.updateProfileFields(
            id: id,
            username: nil,
            displayName: newDisplayName,
            profileImageUrl: nil,
            showHabitsOnPublicProfile: nil
        )
    }

    func updateUsername(_ newUsername: String) async throws {
        guard let id = sessionProvider.getCurrentSession()?.userId else { throw ServiceError.notAuthenticated }
        _ = try await self.profileRepository.updateProfileFields(
            id: id,
            username: newUsername,
            displayName: nil,
            profileImageUrl: nil,
            showHabitsOnPublicProfile: nil
        )
    }

    func updateProfile(username: String, displayName: String) async throws {
        guard let id = sessionProvider.getCurrentSession()?.userId else { throw ServiceError.notAuthenticated }
        _ = try await self.profileRepository.updateProfileFields(
            id: id,
            username: username,
            displayName: displayName,
            profileImageUrl: nil,
            showHabitsOnPublicProfile: nil
        )
    }
    
    func updateShowHabitsOnPublicProfile(_ show: Bool) async throws {
        guard let id = sessionProvider.getCurrentSession()?.userId else { throw ServiceError.notAuthenticated }
        _ = try await self.profileRepository.updateProfileFields(
            id: id,
            username: nil,
            displayName: nil,
            profileImageUrl: nil,
            showHabitsOnPublicProfile: show
        )
    }

    func upsertProfile(username: String, displayName: String) async throws -> UserProfile {
        guard let uid = sessionProvider.getCurrentSession()?.userId else {
            throw ServiceError.notAuthenticated
        }

        let user: AppUser
        do {
            _ = try await self.profileRepository.fetchProfile(id: uid)
            user = try await self.profileRepository.updateProfileFields(
                id: uid,
                username: username,
                displayName: displayName,
                profileImageUrl: nil,
                showHabitsOnPublicProfile: nil
            )
        } catch {
            let email = sessionProvider.getCurrentSession()?.email ?? ""
            let newUser = AppUser(
                id: uid,
                username: username,
                displayName: displayName,
                email: email,
                phoneNumber: nil,
                profileImageUrl: nil,
                createdAt: Date(),
                updatedAt: Date(),
                isPremium: false,
                showHabitsOnPublicProfile: true,
                stats: UserStats()
            )
            user = try await self.profileRepository.createProfile(newUser)
        }

        return mapToUserProfile(user)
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
        try await self.profileRepository.createProfileImage(
            path: versionedPath,
            data: imageData,
            contentType: "image/jpeg",
            cacheControl: cacheControl
        )
        return try await self.profileRepository.fetchProfileImageURL(path: versionedPath)
    }

    func updateProfileImageURL(_ url: String) async throws {
        guard let id = sessionProvider.getCurrentSession()?.userId else { throw ServiceError.notAuthenticated }
        #if DEBUG
        print("[ProfileService] updateProfileImageURL id=\(id.supabaseString) url=\(url)")
        #endif
        _ = try await self.profileRepository.updateProfileFields(
            id: id,
            username: nil,
            displayName: nil,
            profileImageUrl: url,
            showHabitsOnPublicProfile: nil
        )
    }

    // MARK: Username availability
    func isUsernameAvailable(_ username: String) async throws -> Bool {
        try await self.profileRepository.fetchUsernameAvailability(username: username)
    }

    // MARK: - Metrics
    func fetchHabitCompletionCount(userId: UUID) async throws -> Int {
        let keys = try await self.habitRepository.fetchHabitCompletions(userId: userId, upToDayKey: nil).map(\.dayKey)
        return keys.count
    }
    
    // MARK: Profile status
    enum ProfileStatus { case complete, needsInfo }

    func profileStatus(for id: UUID) async throws -> ProfileStatus {
        let user = try await self.profileRepository.fetchProfile(id: id)
        
        let username = user.username.trimmed
        let displayName = user.displayName.trimmed
        let isDefaultUsername = (username.lowercased().hasPrefix("user_"))
        let isDefaultDisplay: Bool = {
            let lowered = displayName.lowercased()
            return lowered.isEmpty || lowered == "new user"
        }()
        let isComplete = (!username.isEmpty) && (!displayName.isEmpty) && !isDefaultUsername && !isDefaultDisplay
        return isComplete ? .complete : .needsInfo
    }

    // MARK: - Private Helpers

    private func mapToUserProfile(_ user: AppUser) -> UserProfile {
        UserProfile(
            id: user.id.supabaseString,
            username: user.username,
            profileImageUrl: user.profileImageUrl,
            createdAt: user.createdAt,
            stats: user.stats,
            showHabitsOnPublicProfile: user.showHabitsOnPublicProfile,
            isPremium: user.isPremium
        )
    }
}
