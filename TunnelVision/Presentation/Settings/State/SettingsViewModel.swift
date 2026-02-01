import Foundation
import SwiftUI
import PhotosUI
import Observation

// MARK: - ViewModel for SettingsView
@MainActor
@Observable
final class SettingsViewModel {
    // Inputs
    private let authStore: any AuthStoreProtocol
    private let profileManager: any ProfileManagerProtocol
    private let authSignOutProvider: any AuthManagerProtocol
    private let notificationAuthorizationService: NotificationAuthorizationProviding
    private let urlOpener: URLOpening
    private let imageCache: ImageCaching

    // Published UI state
    var username: String = ""
    var email: String = ""
    var profileImageURL: String?
    var userId: String = ""
    var notificationsEnabled: Bool = false
    var showHabitsOnPublicProfile: Bool = true
    var isUploadingPhoto: Bool = false
    var isPhotosPickerPresented: Bool = false
    var errorMessage: String?

    init(
        authStore: any AuthStoreProtocol,
        profileManager: any ProfileManagerProtocol,
        authSignOutProvider: any AuthManagerProtocol,
        notificationAuthorizationService: NotificationAuthorizationProviding,
        urlOpener: URLOpening,
        imageCache: ImageCaching
    ) {
        self.authStore = authStore
        self.profileManager = profileManager
        self.authSignOutProvider = authSignOutProvider
        self.notificationAuthorizationService = notificationAuthorizationService
        self.urlOpener = urlOpener
        self.imageCache = imageCache
        bindProfile()
    }

    // MARK: - Lifecycle
    func onAppear() {
        syncNotificationState()
    }

    // MARK: - Profile Binding
    private func bindProfile() {
        // Seed immediately
        applyAuthStoreSnapshot()
        observeAuthStore()
    }

    private func observeAuthStore() {
        withObservationTracking { [weak self] in
            guard let self else { return }
            _ = authStore.userProfile
            _ = authStore.currentUser
        } onChange: { [weak self] in
            Task { @MainActor in
                guard let self else { return }
                self.applyAuthStoreSnapshot()
                self.observeAuthStore()
            }
        }
    }

    private func applyAuthStoreSnapshot() {
        updateFromProfile(authStore.userProfile)
        email = authStore.currentUser?.email ?? ""
    }

    private func updateFromProfile(_ profile: AppUser?) {
        userId = profile?.id.uuidString ?? (authStore.currentUser?.id.uuidString ?? "")
        username = profile?.username ?? ""
        profileImageURL = profile?.profileImageUrl
        showHabitsOnPublicProfile = profile?.showHabitsOnPublicProfile ?? true
        #if DEBUG
        print("[SettingsViewModel] profileImageURL=\(profile?.profileImageUrl ?? "nil") showHabitsOnPublicProfile=\(showHabitsOnPublicProfile)")
        #endif
    }

    // MARK: - Photo Upload
    func handlePhotoPicked(_ item: PhotosPickerItem?) {
        guard let item else { return }
        isUploadingPhoto = true
        #if DEBUG
        print("[SettingsViewModel] handlePhotoPicked: Starting photo upload...")
        #endif
        Task {
            do {
                if let data = try await item.loadTransferable(type: Data.self),
                   let image = UIImage(data: data) {
                    #if DEBUG
                    print("[SettingsViewModel] handlePhotoPicked: Image loaded, size=\(image.size)")
                    #endif
                    
                    // Convert to data for upload
                    guard let imageData = image.jpegData(compressionQuality: 0.8) else {
                        await MainActor.run { self.isUploadingPhoto = false }
                        return
                    }

                    do {
                        let newURL = try await profileManager.uploadProfileImage(data: imageData)
                        await MainActor.run {
                            self.isUploadingPhoto = false
                            #if DEBUG
                            print("[SettingsViewModel] handlePhotoPicked: Upload completed, url=\(newURL)")
                            #endif
                            // Clear old cached image if we had one
                            if let oldURL = self.profileImageURL {
                                self.imageCache.removeImage(for: oldURL)
                            }
                            self.profileImageURL = newURL
                        }
                    } catch {
                        #if DEBUG
                        print("[SettingsViewModel] handlePhotoPicked: Upload error - \(error.localizedDescription)")
                        #endif
                        await MainActor.run { self.isUploadingPhoto = false }
                    }
                } else {
                    #if DEBUG
                    print("[SettingsViewModel] handlePhotoPicked: Failed to load image data")
                    #endif
                    await MainActor.run { self.isUploadingPhoto = false }
                }
            } catch {
                #if DEBUG
                print("[SettingsViewModel] handlePhotoPicked: Error - \(error.localizedDescription)")
                #endif
                await MainActor.run { self.isUploadingPhoto = false }
            }
        }
    }

    // MARK: - Notifications
    func syncNotificationState() {
        Task { @MainActor [weak self] in
            guard let self else { return }
            let status = await notificationAuthorizationService.authorizationStatus()
            self.notificationsEnabled = status == .authorized || status == .provisional
        }
    }

    func toggleNotifications(_ isOn: Bool, onDenied: @escaping () -> Void) {
        if isOn {
            Task { @MainActor [weak self] in
                guard let self else { return }
                let granted = await notificationAuthorizationService.requestAuthorization(options: [.alert, .badge, .sound])
                self.notificationsEnabled = granted
                if !granted { onDenied() }
            }
        } else {
            // Can't revoke via API; instruct user
            onDenied()
        }
    }

    func openSystemSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            urlOpener.open(url)
        }
    }
    
    // MARK: - Privacy Settings
    func updateShowHabitsOnPublicProfile(_ show: Bool) {
        showHabitsOnPublicProfile = show
        Task {
            do {
                try await profileManager.updateShowHabitsOnPublicProfile(show)
                self.errorMessage = nil
            } catch {
                // Revert on failure
                self.showHabitsOnPublicProfile = !show
                self.errorMessage = error.localizedDescription
            }
        }
    }

    // MARK: - Sign Out
    func signOut(completion: @escaping () -> Void) {
        Task {
            do {
                try await authSignOutProvider.signOut()
                completion()
            } catch {
                self.errorMessage = error.localizedDescription
                completion()
            }
        }
    }
}
