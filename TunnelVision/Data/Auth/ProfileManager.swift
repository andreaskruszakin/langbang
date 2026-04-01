import Foundation

/// Encapsulates profile fetch/update flows while coordinating with AuthStore state.
@MainActor
final class ProfileManager: ProfileManagerProtocol {
    private let store: AuthStore
    private let service: any ProfileServiceProtocol
    private let imageCache: ImageCaching
    private let avatarStore: any AvatarStoreProtocol
    private static let profileImageCacheKey = "ProfileManager.profileImageURL"

    init(
        store: AuthStore,
        service: any ProfileServiceProtocol,
        imageCache: ImageCaching,
        avatarStore: any AvatarStoreProtocol
    ) {
        self.store = store
        self.service = service
        self.imageCache = imageCache
        self.avatarStore = avatarStore
    }

    // MARK: - Public API (Async)

    func fetchUserProfile() {
        guard let uid = store.session?.userId else { return }
        
        Task {
            await performWithLoading {
                do {
                    if let profile = try await service.fetchProfile(id: uid) {
                        updateLocalProfile(profile)
                    }
                } catch {
                    store.setError(error.localizedDescription)
                }
            }
        }
    }

    func updateProfile(username: String, displayName: String) async throws {
        guard !username.trimmed.isEmpty, !displayName.trimmed.isEmpty else {
            throw DomainError.unknown("Username and display name cannot be empty")
        }

        let needsUsernameCheck = store.userProfile?.username != username
        if needsUsernameCheck {
            let isAvailable = try await service.isUsernameAvailable(username)
            guard isAvailable else {
                throw DomainError.unknown("Username already taken")
            }
        }

        try await performWithLoading {
            try await service.updateProfile(username: username, displayName: displayName)
            if let profile = store.userProfile {
                let updated = profile.updated(username: username)
                updateLocalProfile(updated)
            }
        }
    }

    /// Creates or updates a user profile after registration.
    func createUserProfile(username: String, displayName: String) async throws -> AppUser? {
        let isAvailable = try await service.isUsernameAvailable(username)
        guard isAvailable else {
            throw DomainError.unknown("Username already taken")
        }

        return try await performWithLoading {
            let profile = try await service.upsertProfile(username: username, displayName: displayName)
            updateLocalProfile(profile)
            return profile
        }
    }

    func updateShowHabitsOnPublicProfile(_ show: Bool) async throws {
        try await performWithLoading {
            try await service.updateShowHabitsOnPublicProfile(show)
            if let profile = store.userProfile {
                let updated = profile.updated(showHabitsOnPublicProfile: show)
                updateLocalProfile(updated)
            }
        }
    }

    /// Checks if a username is available for use.
    func checkUsernameAvailability(_ username: String) async throws -> Bool {
        try await service.isUsernameAvailable(username)
    }

    // MARK: - Private Helpers

    /// Executes an async block while managing the global loading state.
    private func performWithLoading<T>(_ block: () async throws -> T) async rethrows -> T {
        store.startLoading()
        defer { store.stopLoading() }
        return try await block()
    }

    private func updateLocalProfile(_ profile: AppUser) {
        store.setProfile(profile)
        avatarStore.upsert(
            userId: profile.id.uuidString,
            url: profile.profileImageUrl,
            username: profile.username,
            displayName: profile.displayName
        )
        if let url = profile.profileImageUrl, !url.isEmpty {
            UserDefaults.standard.setValue(url, forKey: Self.profileImageCacheKey)
        }
    }

    // MARK: - Image Handling

    /// Uploads profile image data and updates the user profile.
    @discardableResult
    func uploadProfileImage(data: Data) async throws -> String {
        guard let uid = store.session?.userId else {
            throw DomainError.unknown("User not authenticated")
        }
        
        return try await performWithLoading {
            let url = try await service.uploadAvatar(data, filePath: "")
            let absolute = url.absoluteString
            try await service.updateProfileImageURL(absolute)
            
            applyProfileImage(url: absolute, fallbackUserId: uid.uuidString)
            imageCache.removeImage(for: "avatar_v2::" + absolute)
            return absolute
        }
    }

    @MainActor
    private func applyProfileImage(url: String, fallbackUserId: String) {
        let updatedProfile: AppUser
        if let profile = store.userProfile {
            updatedProfile = profile.updated(profileImageUrl: url)
        } else {
            // Updated fallback to use AppUser with full initialization
            updatedProfile = AppUser(
                id: UUID(uuidString: fallbackUserId) ?? UUID(),
                username: "",
                displayName: "",
                email: "",
                phoneNumber: nil,
                profileImageUrl: url,
                createdAt: Date.now,
                updatedAt: Date.now,
                isPremium: false,
                showHabitsOnPublicProfile: true,
                stats: UserStats(activeVisions: 0, identities: 0)
            )
        }
        updateLocalProfile(updatedProfile)
    }
}
