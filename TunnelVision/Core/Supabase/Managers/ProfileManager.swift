import Foundation
import SwiftUI
import UIKit

/// Encapsulates profile fetch/update flows while coordinating with SupabaseManager state.
final class ProfileManager {
    private unowned let owner: SupabaseManager

    init(owner: SupabaseManager) {
        self.owner = owner
    }

    // MARK: - Public API

    func fetchUserProfile() {
        guard let uid = owner.currentUser?.id else { return }
        Task { @MainActor [weak owner] in owner?.isLoading = true }
        Task { [weak owner] in
            guard let owner else { return }
            do {
                let profile = try await owner.profileService.fetchProfile(id: uid)
                await MainActor.run { [weak owner] in
                    guard let owner else { return }
                    if let profile {
                        owner.userProfile = profile
                        if let url = profile.profileImageUrl, !url.isEmpty {
                            UserDefaults.standard.setValue(url, forKey: SupabaseManager.profileImageCacheKey)
                        }
                        AvatarStore.shared.upsert(
                            userId: profile.id,
                            url: profile.profileImageUrl,
                            username: profile.username,
                            displayName: profile.displayName
                        )
                    }
                    owner.isLoading = false
                }
            } catch {
                await MainActor.run { [weak owner] in
                    owner?.isLoading = false
                    owner?.error = error.localizedDescription
                }
            }
        }
    }

    func updateDisplayName(_ newDisplayName: String, completion: @escaping (Bool, String?) -> Void) {
        guard !newDisplayName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            completion(false, "Display name cannot be empty"); return
        }
        owner.isLoading = true
        Task { [weak owner] in
            guard let owner else { return }
            do {
                try await owner.profileService.updateDisplayName(newDisplayName)
                await MainActor.run { [weak owner] in
                    guard let owner, let profile = owner.userProfile else { return }
                    let updated = UserProfile(
                        id: profile.id,
                        username: profile.username,
                        profileImageUrl: profile.profileImageUrl,
                        createdAt: profile.createdAt,
                        stats: profile.stats,
                        showHabitsOnPublicProfile: profile.showHabitsOnPublicProfile,
                        isPremium: profile.isPremium
                    )
                    owner.userProfile = updated
                    AvatarStore.shared.upsert(
                        userId: updated.id,
                        url: updated.profileImageUrl,
                        username: updated.username,
                        displayName: updated.displayName
                    )
                    owner.isLoading = false
                    completion(true, nil)
                }
            } catch {
                await MainActor.run { [weak owner] in
                    owner?.isLoading = false
                    completion(false, error.localizedDescription)
                }
            }
        }
    }

    func updateUsername(_ newUsername: String, completion: @escaping (Bool, String?) -> Void) {
        guard !newUsername.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            completion(false, "Username cannot be empty")
            return
        }

        if let currentProfile = owner.userProfile, currentProfile.username == newUsername {
            completion(true, nil)
            return
        }
        owner.isLoading = true
        checkUsernameAvailability(newUsername) { [weak self] isAvailable, error in
            guard let self else { return }
            if let error = error {
                self.owner.isLoading = false
                completion(false, error)
                return
            }
            if !isAvailable {
                self.owner.isLoading = false
                completion(false, "Username already taken")
                return
            }
            self.performUsernameUpdate(newUsername, completion: completion)
        }
    }

    func updateProfile(username: String, displayName: String, completion: @escaping (Bool, String?) -> Void) {
        guard !username.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !displayName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            completion(false, "Username and display name cannot be empty"); return
        }
        let needsUsernameCheck = owner.userProfile?.username != username
        if needsUsernameCheck {
            checkUsernameAvailability(username) { [weak self] isAvailable, error in
                guard let self else { return }
                if let error = error {
                    completion(false, error)
                    return
                }
                if !isAvailable {
                    completion(false, "Username already taken")
                    return
                }
                self.performProfileUpdate(username: username, displayName: displayName, completion: completion)
            }
        } else {
            performProfileUpdate(username: username, displayName: displayName, completion: completion)
        }
    }

    func uploadProfileImage(_ image: UIImage, completion: @escaping (Bool, String?) -> Void) {
        guard let uid = owner.currentUser?.id else {
            #if DEBUG
            print("❌ [ProfileManager] uploadProfileImage: User not authenticated")
            #endif
            completion(false, "User not authenticated")
            return
        }
        guard let imageData = image.compressedForProfile() else {
            #if DEBUG
            print("❌ [ProfileManager] uploadProfileImage: Failed to compress image")
            #endif
            completion(false, "Failed to process image")
            return
        }
        #if DEBUG
        print("📸 [ProfileManager] uploadProfileImage: Starting upload for user \(uid.uuidString.lowercased()), imageData size=\(imageData.count) bytes")
        #endif
        Task { @MainActor [weak owner] in owner?.isLoading = true }
        let userFolder = uid.uuidString.lowercased()
        let fileName = "profile_\(userFolder)_\(Int(Date().timeIntervalSince1970)).jpg"
        let filePath = "\(userFolder)/\(fileName)"
        Task { [weak owner] in
            guard let owner else { return }
            do {
                #if DEBUG
                print("📸 [ProfileManager] uploadProfileImage: Uploading to storage...")
                #endif
                let url = try await owner.profileService.uploadAvatar(imageData, filePath: filePath)
                let absolute = url.absoluteString
                #if DEBUG
                print("📸 [ProfileManager] uploadProfileImage: Storage upload success, URL=\(absolute)")
                print("📸 [ProfileManager] uploadProfileImage: Updating profile_image_url in database...")
                #endif
                try await owner.profileService.updateProfileImageURL(absolute)
                #if DEBUG
                print("✅ [ProfileManager] uploadProfileImage: Database update success")
                #endif
                await MainActor.run { [weak owner] in
                    guard let owner else { return }
                    self.applyProfileImage(on: owner, url: absolute, fallbackUserId: uid.uuidString)
                    owner.isLoading = false
                    // Clear image cache for this URL to force reload
                    ImageCache.shared.removeImage(for: "avatar_v2::" + absolute)
                    completion(true, absolute)
                }
            } catch {
                #if DEBUG
                print("❌ [ProfileManager] uploadProfileImage: Error - \(error.localizedDescription)")
                #endif
                await MainActor.run { [weak owner] in
                    owner?.isLoading = false
                    completion(false, error.localizedDescription)
                }
            }
        }
    }

    func updateShowHabitsOnPublicProfile(_ show: Bool, completion: @escaping (Bool, String?) -> Void) {
        owner.isLoading = true
        Task { [weak owner] in
            guard let owner else { return }
            do {
                try await owner.profileService.updateShowHabitsOnPublicProfile(show)
                await MainActor.run { [weak owner] in
                    guard let owner, let profile = owner.userProfile else {
                        owner?.isLoading = false
                        completion(false, "Profile not loaded")
                        return
                    }
                    let updated = UserProfile(
                        id: profile.id,
                        username: profile.username,
                        profileImageUrl: profile.profileImageUrl,
                        createdAt: profile.createdAt,
                        stats: profile.stats,
                        showHabitsOnPublicProfile: show,
                        isPremium: profile.isPremium
                    )
                    owner.userProfile = updated
                    owner.isLoading = false
                    completion(true, nil)
                }
            } catch {
                await MainActor.run { [weak owner] in
                    owner?.isLoading = false
                    completion(false, error.localizedDescription)
                }
            }
        }
    }
    
    func updateProfileImageUrl(_ imageUrl: String, completion: @escaping (Bool, String?) -> Void) {
        guard let uid = owner.currentUser?.id else {
            completion(false, "User not authenticated")
            return
        }
        owner.isLoading = true
        Task { [weak owner] in
            guard let owner else { return }
            do {
                try await owner.profileService.updateProfileImageURL(imageUrl)
                await MainActor.run { [weak owner] in
                    guard let owner else { return }
                    self.applyProfileImage(on: owner, url: imageUrl, fallbackUserId: uid.uuidString)
                    owner.isLoading = false
                    completion(true, nil)
                }
            } catch {
                await MainActor.run { [weak owner] in
                    owner?.isLoading = false
                    completion(false, error.localizedDescription)
                }
            }
        }
    }

    // MARK: - Helpers

    func checkUsernameAvailability(_ username: String, completion: @escaping (Bool, String?) -> Void) {
        Task { [weak owner] in
            guard let owner else { return }
            do {
                let ok = try await owner.profileService.isUsernameAvailable(username)
                await MainActor.run { completion(ok, nil) }
            } catch {
                await MainActor.run { completion(false, error.localizedDescription) }
            }
        }
    }

    private func performUsernameUpdate(_ newUsername: String, completion: @escaping (Bool, String?) -> Void) {
        Task { [weak owner] in
            guard let owner else { return }
            do {
                try await owner.profileService.updateUsername(newUsername)
                await MainActor.run { [weak owner] in
                    guard let owner, let profile = owner.userProfile else { return }
                    let updated = UserProfile(
                        id: profile.id,
                        username: newUsername,
                        profileImageUrl: profile.profileImageUrl,
                        createdAt: profile.createdAt,
                        stats: profile.stats,
                        showHabitsOnPublicProfile: profile.showHabitsOnPublicProfile,
                        isPremium: profile.isPremium
                    )
                    owner.userProfile = updated
                    AvatarStore.shared.upsert(
                        userId: updated.id,
                        url: updated.profileImageUrl,
                        username: updated.username,
                        displayName: updated.displayName
                    )
                    owner.isLoading = false
                    completion(true, nil)
                }
            } catch {
                await MainActor.run { [weak owner] in
                    owner?.isLoading = false
                    completion(false, error.localizedDescription)
                }
            }
        }
    }

    private func performProfileUpdate(username: String, displayName: String, completion: @escaping (Bool, String?) -> Void) {
        owner.isLoading = true
        Task { [weak owner] in
            guard let owner else { return }
            do {
                try await owner.profileService.updateProfile(username: username, displayName: displayName)
                await MainActor.run { [weak owner] in
                    guard let owner, let profile = owner.userProfile else { return }
                    let updated = UserProfile(
                        id: profile.id,
                        username: username,
                        profileImageUrl: profile.profileImageUrl,
                        createdAt: profile.createdAt,
                        stats: profile.stats,
                        showHabitsOnPublicProfile: profile.showHabitsOnPublicProfile,
                        isPremium: profile.isPremium
                    )
                    owner.userProfile = updated
                    AvatarStore.shared.upsert(
                        userId: updated.id,
                        url: updated.profileImageUrl,
                        username: updated.username,
                        displayName: updated.displayName
                    )
                    owner.isLoading = false
                    completion(true, nil)
                }
            } catch {
                await MainActor.run { [weak owner] in
                    owner?.isLoading = false
                    completion(false, error.localizedDescription)
                }
            }
        }
    }

    @MainActor
    private func applyProfileImage(on owner: SupabaseManager, url: String, fallbackUserId: String) {
        if let profile = owner.userProfile {
            let updated = UserProfile(
                id: profile.id,
                username: profile.username,
                profileImageUrl: url,
                createdAt: profile.createdAt,
                stats: profile.stats,
                showHabitsOnPublicProfile: profile.showHabitsOnPublicProfile,
                isPremium: profile.isPremium
            )
            owner.userProfile = updated
            AvatarStore.shared.upsert(
                userId: updated.id,
                url: updated.profileImageUrl,
                username: updated.username,
                displayName: updated.displayName
            )
        } else {
            let fallback = UserProfile(
                id: fallbackUserId,
                username: "",
                profileImageUrl: url,
                createdAt: Date(),
                stats: UserStats(activeVisions: 0, identities: 0),
                showHabitsOnPublicProfile: true,
                isPremium: false
            )
            owner.userProfile = fallback
            AvatarStore.shared.upsert(
                userId: fallback.id,
                url: fallback.profileImageUrl,
                username: fallback.username,
                displayName: fallback.displayName
            )
        }
        UserDefaults.standard.setValue(url, forKey: SupabaseManager.profileImageCacheKey)
    }
}

