import Foundation
import SwiftUI
import UIKit
import Combine

/// Encapsulates profile fetch/update flows while coordinating with AuthStore state.
@MainActor
final class ProfileManager {
    private let store: AuthStore
    private let service: ProfileService
    private let authFlowManager: AuthFlowManager
    private let avatarStore: AvatarStore
    private var cancellables = Set<AnyCancellable>()
    private static let profileImageCacheKey = "ProfileManager.profileImageURL"

    init(
        store: AuthStore,
        service: ProfileService,
        authFlowManager: AuthFlowManager,
        avatarStore: AvatarStore
    ) {
        self.store = store
        self.service = service
        self.authFlowManager = authFlowManager
        self.avatarStore = avatarStore
        
        // Listen for session start to trigger fetch
        NotificationCenter.default.publisher(for: .userSessionStarted)
            .sink { [weak self] _ in
                self?.fetchUserProfile()
            }
            .store(in: &cancellables)
    }

    // MARK: - Public API

    func fetchUserProfile() {
        guard let uid = store.currentUser?.id else { return }
        store.update(isLoading: true)
        Task {
            do {
                let profile = try await self.service.fetchProfile(id: uid)
                await MainActor.run {
                    if let profile {
                        store.update(profile: profile)
                        if let url = profile.profileImageUrl, !url.isEmpty {
                            UserDefaults.standard.setValue(url, forKey: Self.profileImageCacheKey)
                        }
                        avatarStore.upsert(
                            userId: profile.id,
                            url: profile.profileImageUrl,
                            username: profile.username,
                            displayName: profile.displayName
                        )
                    }
                    store.update(isLoading: false)
                }
            } catch {
                await MainActor.run {
                    store.update(isLoading: false, error: error.localizedDescription)
                }
            }
        }
    }

    func updateDisplayName(_ newDisplayName: String, completion: @escaping (Bool, String?) -> Void) {
        guard !newDisplayName.trimmed.isEmpty else {
            completion(false, "Display name cannot be empty"); return
        }
        store.update(isLoading: true)
        Task {
            do {
                try await self.service.updateDisplayName(newDisplayName)
                await MainActor.run {
                    guard let profile = store.userProfile else { return }
                    let updated = UserProfile(
                        id: profile.id,
                        username: profile.username,
                        profileImageUrl: profile.profileImageUrl,
                        createdAt: profile.createdAt,
                        stats: profile.stats,
                        showHabitsOnPublicProfile: profile.showHabitsOnPublicProfile,
                        isPremium: profile.isPremium
                    )
                    store.update(profile: updated, isLoading: false)
                    avatarStore.upsert(
                        userId: updated.id,
                        url: updated.profileImageUrl,
                        username: updated.username,
                        displayName: updated.displayName
                    )
                    completion(true, nil)
                }
            } catch {
                await MainActor.run {
                    store.update(isLoading: false)
                    completion(false, error.localizedDescription)
                }
            }
        }
    }

    func updateUsername(_ newUsername: String, completion: @escaping (Bool, String?) -> Void) {
        guard !newUsername.trimmed.isEmpty else {
            completion(false, "Username cannot be empty")
            return
        }

        if let currentProfile = store.userProfile, currentProfile.username == newUsername {
            completion(true, nil)
            return
        }
        store.update(isLoading: true)
        checkUsernameAvailability(newUsername) { [weak self] isAvailable, error in
            guard let self else { return }
            if let error = error {
                self.store.update(isLoading: false)
                completion(false, error)
                return
            }
            if !isAvailable {
                self.store.update(isLoading: false)
                completion(false, "Username already taken")
                return
            }
            self.performUsernameUpdate(newUsername, completion: completion)
        }
    }

    func updateProfile(username: String, displayName: String, completion: @escaping (Bool, String?) -> Void) {
        guard !username.trimmed.isEmpty,
              !displayName.trimmed.isEmpty else {
            completion(false, "Username and display name cannot be empty"); return
        }
        let needsUsernameCheck = store.userProfile?.username != username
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

    /// Creates or updates a user profile after registration.
    func createUserProfile(username: String, displayName: String, completion: @escaping (Bool, String?) -> Void) {
        checkUsernameAvailability(username) { [weak self] isAvailable, error in
            if let error { completion(false, error); return }
            if !isAvailable { completion(false, "Username already taken"); return }

            self?.store.update(isLoading: true)
            Task { [weak self] in
                do {
                    let profile = try await self?.service.upsertProfile(username: username, displayName: displayName)
                    await MainActor.run { [weak self] in
                        if let profile {
                            self?.store.update(profile: profile)
                            self?.avatarStore.upsert(
                                userId: profile.id,
                                url: profile.profileImageUrl,
                                username: profile.username,
                                displayName: profile.displayName
                            )
                        }
                        self?.store.update(isLoading: false)
                        if let username = profile?.username {
                            self?.authFlowManager.proceedToNotificationPermission(username: username)
                        }
                        completion(true, nil)
                    }
                } catch {
                    await MainActor.run { [weak self] in
                        self?.store.update(isLoading: false, error: error.localizedDescription)
                        completion(false, error.localizedDescription)
                    }
                }
            }
        }
    }

    func uploadProfileImage(_ image: UIImage, completion: @escaping (Bool, String?) -> Void) {
        guard let uid = store.currentUser?.id else {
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
        print("📸 [ProfileManager] uploadProfileImage: Starting upload for user \(uid.supabaseString), imageData size=\(imageData.count) bytes")
        #endif
        //        let userFolder = uid.supabaseString
        store.update(isLoading: true)
        let userFolder = uid.uuidString.lowercased()
        let fileName = "profile_\(userFolder)_\(Int(Date().timeIntervalSince1970)).jpg"
        let filePath = "\(userFolder)/\(fileName)"
        Task {
            do {
                #if DEBUG
                print("📸 [ProfileManager] uploadProfileImage: Uploading to storage...")
                #endif
                let url = try await self.service.uploadAvatar(imageData, filePath: filePath)
                let absolute = url.absoluteString
                #if DEBUG
                print("📸 [ProfileManager] uploadProfileImage: Storage upload success, URL=\(absolute)")
                print("📸 [ProfileManager] uploadProfileImage: Updating profile_image_url in database...")
                #endif
                try await self.service.updateProfileImageURL(absolute)
                #if DEBUG
                print("✅ [ProfileManager] uploadProfileImage: Database update success")
                #endif
                await MainActor.run {
                    self.applyProfileImage(url: absolute, fallbackUserId: uid.uuidString)
                    store.update(isLoading: false)
                    // Clear image cache for this URL to force reload
                    ImageCache.shared.removeImage(for: "avatar_v2::" + absolute)
                    completion(true, absolute)
                }
            } catch {
                #if DEBUG
                print("❌ [ProfileManager] uploadProfileImage: Error - \(error.localizedDescription)")
                #endif
                await MainActor.run {
                    store.update(isLoading: false)
                    completion(false, error.localizedDescription)
                }
            }
        }
    }

    func updateShowHabitsOnPublicProfile(_ show: Bool, completion: @escaping (Bool, String?) -> Void) {
        store.update(isLoading: true)
        Task {
            do {
                try await self.service.updateShowHabitsOnPublicProfile(show)
                await MainActor.run {
                    guard let profile = store.userProfile else {
                        store.update(isLoading: false)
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
                    store.update(profile: updated, isLoading: false)
                    completion(true, nil)
                }
            } catch {
                await MainActor.run {
                    store.update(isLoading: false)
                    completion(false, error.localizedDescription)
                }
            }
        }
    }
    
    func updateProfileImageUrl(_ imageUrl: String, completion: @escaping (Bool, String?) -> Void) {
        guard let uid = store.currentUser?.id else {
            completion(false, "User not authenticated")
            return
        }
        store.update(isLoading: true)
        Task {
            do {
                try await self.service.updateProfileImageURL(imageUrl)
                await MainActor.run {
                    self.applyProfileImage(url: imageUrl, fallbackUserId: uid.uuidString)
                    store.update(isLoading: false)
                    completion(true, nil)
                }
            } catch {
                await MainActor.run {
                    store.update(isLoading: false)
                    completion(false, error.localizedDescription)
                }
            }
        }
    }

    // MARK: - Helpers

    func checkUsernameAvailability(_ username: String, completion: @escaping (Bool, String?) -> Void) {
        Task {
            do {
                let ok = try await self.service.isUsernameAvailable(username)
                await MainActor.run { completion(ok, nil) }
            } catch {
                await MainActor.run { completion(false, error.localizedDescription) }
            }
        }
    }

    private func performUsernameUpdate(_ newUsername: String, completion: @escaping (Bool, String?) -> Void) {
        Task {
            do {
                try await self.service.updateUsername(newUsername)
                await MainActor.run {
                    guard let profile = store.userProfile else { return }
                    let updated = UserProfile(
                        id: profile.id,
                        username: newUsername,
                        profileImageUrl: profile.profileImageUrl,
                        createdAt: profile.createdAt,
                        stats: profile.stats,
                        showHabitsOnPublicProfile: profile.showHabitsOnPublicProfile,
                        isPremium: profile.isPremium
                    )
                    store.update(profile: updated, isLoading: false)
                    avatarStore.upsert(
                        userId: updated.id,
                        url: updated.profileImageUrl,
                        username: updated.username,
                        displayName: updated.displayName
                    )
                    completion(true, nil)
                }
            } catch {
                await MainActor.run {
                    store.update(isLoading: false)
                    completion(false, error.localizedDescription)
                }
            }
        }
    }

    private func performProfileUpdate(username: String, displayName: String, completion: @escaping (Bool, String?) -> Void) {
        store.update(isLoading: true)
        Task {
            do {
                try await self.service.updateProfile(username: username, displayName: displayName)
                await MainActor.run {
                    guard let profile = store.userProfile else { return }
                    let updated = UserProfile(
                        id: profile.id,
                        username: username,
                        profileImageUrl: profile.profileImageUrl,
                        createdAt: profile.createdAt,
                        stats: profile.stats,
                        showHabitsOnPublicProfile: profile.showHabitsOnPublicProfile,
                        isPremium: profile.isPremium
                    )
                    store.update(profile: updated, isLoading: false)
                    avatarStore.upsert(
                        userId: updated.id,
                        url: updated.profileImageUrl,
                        username: updated.username,
                        displayName: updated.displayName
                    )
                    completion(true, nil)
                }
            } catch {
                await MainActor.run {
                    store.update(isLoading: false)
                    completion(false, error.localizedDescription)
                }
            }
        }
    }

    @MainActor
    private func applyProfileImage(url: String, fallbackUserId: String) {
        if let profile = store.userProfile {
            let updated = UserProfile(
                id: profile.id,
                username: profile.username,
                profileImageUrl: url,
                createdAt: profile.createdAt,
                stats: profile.stats,
                showHabitsOnPublicProfile: profile.showHabitsOnPublicProfile,
                isPremium: profile.isPremium
            )
            store.update(profile: updated)
            avatarStore.upsert(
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
            store.update(profile: fallback)
            avatarStore.upsert(
                userId: fallback.id,
                url: fallback.profileImageUrl,
                username: fallback.username,
                displayName: fallback.displayName
            )
        }
        UserDefaults.standard.setValue(url, forKey: Self.profileImageCacheKey)
    }
}
