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
        let user = try await self.profileRepository.fetchProfile(id: id)
        return mapToUserProfile(user)
    }

    func fetchProfiles(ids: [UUID]) async throws -> [UserProfile] {
        let users = try await self.profileRepository.fetchProfiles(ids: ids)
        return users.map { mapToUserProfile($0) }
    }

    func updateDisplayName(_ newDisplayName: String) async throws {
        guard let id = sessionProvider.getCurrentSession()?.userId else { throw ServiceError.notAuthenticated }
        let current = try await self.profileRepository.fetchProfile(id: id)
        let updated = AppUser(
            id: current.id,
            username: current.username,
            displayName: newDisplayName,
            email: current.email,
            phoneNumber: current.phoneNumber,
            profileImageUrl: current.profileImageUrl,
            createdAt: current.createdAt,
            updatedAt: Date(),
            isPremium: current.isPremium,
            showHabitsOnPublicProfile: current.showHabitsOnPublicProfile,
            stats: current.stats
        )
        _ = try await self.profileRepository.updateProfile(updated)
    }

    func updateUsername(_ newUsername: String) async throws {
        guard let id = sessionProvider.getCurrentSession()?.userId else { throw ServiceError.notAuthenticated }
        let current = try await self.profileRepository.fetchProfile(id: id)
        let updated = AppUser(
            id: current.id,
            username: newUsername,
            displayName: current.displayName,
            email: current.email,
            phoneNumber: current.phoneNumber,
            profileImageUrl: current.profileImageUrl,
            createdAt: current.createdAt,
            updatedAt: Date(),
            isPremium: current.isPremium,
            showHabitsOnPublicProfile: current.showHabitsOnPublicProfile,
            stats: current.stats
        )
        _ = try await self.profileRepository.updateProfile(updated)
    }

    func updateProfile(username: String, displayName: String) async throws {
        guard let id = sessionProvider.getCurrentSession()?.userId else { throw ServiceError.notAuthenticated }
        let current = try await self.profileRepository.fetchProfile(id: id)
        let updated = AppUser(
            id: current.id,
            username: username,
            displayName: displayName,
            email: current.email,
            phoneNumber: current.phoneNumber,
            profileImageUrl: current.profileImageUrl,
            createdAt: current.createdAt,
            updatedAt: Date(),
            isPremium: current.isPremium,
            showHabitsOnPublicProfile: current.showHabitsOnPublicProfile,
            stats: current.stats
        )
        _ = try await self.profileRepository.updateProfile(updated)
    }
    
    func updateShowHabitsOnPublicProfile(_ show: Bool) async throws {
        guard let id = sessionProvider.getCurrentSession()?.userId else { throw ServiceError.notAuthenticated }
        let current = try await self.profileRepository.fetchProfile(id: id)
        let updated = AppUser(
            id: current.id,
            username: current.username,
            displayName: current.displayName,
            email: current.email,
            phoneNumber: current.phoneNumber,
            profileImageUrl: current.profileImageUrl,
            createdAt: current.createdAt,
            updatedAt: Date(),
            isPremium: current.isPremium,
            showHabitsOnPublicProfile: show,
            stats: current.stats
        )
        _ = try await self.profileRepository.updateProfile(updated)
    }

    func upsertProfile(username: String, displayName: String) async throws -> UserProfile {
        guard let uid = sessionProvider.getCurrentSession()?.userId else {
            throw ServiceError.notAuthenticated
        }

        let user: AppUser
        do {
            let existing = try await self.profileRepository.fetchProfile(id: uid)
            let updated = AppUser(
                id: existing.id,
                username: username,
                displayName: displayName,
                email: existing.email,
                phoneNumber: existing.phoneNumber,
                profileImageUrl: existing.profileImageUrl,
                createdAt: existing.createdAt,
                updatedAt: Date(),
                isPremium: existing.isPremium,
                showHabitsOnPublicProfile: existing.showHabitsOnPublicProfile,
                stats: existing.stats
            )
            user = try await self.profileRepository.updateProfile(updated)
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
        let current = try await self.profileRepository.fetchProfile(id: id)
        let updated = AppUser(
            id: current.id,
            username: current.username,
            displayName: current.displayName,
            email: current.email,
            phoneNumber: current.phoneNumber,
            profileImageUrl: url,
            createdAt: current.createdAt,
            updatedAt: Date(),
            isPremium: current.isPremium,
            showHabitsOnPublicProfile: current.showHabitsOnPublicProfile,
            stats: current.stats
        )
        _ = try await self.profileRepository.updateProfile(updated)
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
