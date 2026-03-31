import Foundation
import SwiftUI
import PhotosUI
import Observation

// MARK: - ViewModel for SettingsView
@MainActor
@Observable
final class SettingsViewModel {
    enum SupportDestination {
        case rateApp
        case suggestImprovements
        case contactUs
        case termsOfService
        case privacyPolicy
    }

    // Inputs
    private let authStore: any AuthStoreProtocol
    private let profileManager: any ProfileManagerProtocol
    private let authSignOutProvider: any AuthManagerProtocol
    private let notificationAuthorizationService: NotificationAuthorizationProviding
    private let urlOpener: URLOpeningProtocol
    private let imageCache: ImageCaching
    private let soundPreferences: SoundPreferencesProtocol
    private let subscriptionManager: SubscriptionManagerProtocol
    private let subscriptionStatusProvider: SubscriptionStatusProviding
    private let subscriptionStorefront: SubscriptionStorefrontProtocol
    private let authResetSignal: AuthResetSignaling
    @ObservationIgnored private var photoUploadTask: Task<Void, Never>?
    @ObservationIgnored private var activePhotoUploadID: UUID?

    // Published UI state
    var username: String = ""
    var email: String = ""
    var profileImageURL: String?
    var userId: String = ""
    var notificationsEnabled: Bool = false
    var soundEffectsEnabled: Bool = true
    var showHabitsOnPublicProfile: Bool = true
    var isUploadingPhoto: Bool = false
    var isPhotosPickerPresented: Bool = false
    var isDeletingAccount: Bool = false
    var errorMessage: String?
    var isPremium: Bool { subscriptionManager.isPremium }
    var premiumStatusStorefront: SubscriptionStorefrontProtocol { subscriptionStorefront }
    var notificationSettingsService: NotificationAuthorizationProviding { notificationAuthorizationService }

    init(
        authStore: any AuthStoreProtocol,
        profileManager: any ProfileManagerProtocol,
        authSignOutProvider: any AuthManagerProtocol,
        notificationAuthorizationService: NotificationAuthorizationProviding,
        urlOpener: URLOpeningProtocol,
        imageCache: ImageCaching,
        soundPreferences: SoundPreferencesProtocol,
        subscriptionManager: SubscriptionManagerProtocol,
        subscriptionStatusProvider: SubscriptionStatusProviding,
        subscriptionStorefront: SubscriptionStorefrontProtocol,
        authResetSignal: AuthResetSignaling
    ) {
        self.authStore = authStore
        self.profileManager = profileManager
        self.authSignOutProvider = authSignOutProvider
        self.notificationAuthorizationService = notificationAuthorizationService
        self.urlOpener = urlOpener
        self.imageCache = imageCache
        self.soundPreferences = soundPreferences
        self.subscriptionManager = subscriptionManager
        self.subscriptionStatusProvider = subscriptionStatusProvider
        self.subscriptionStorefront = subscriptionStorefront
        self.authResetSignal = authResetSignal
        self.soundEffectsEnabled = soundPreferences.isSoundEffectsEnabled()
        bindProfile()
    }

    // MARK: - Lifecycle
    func onAppear() {
        syncNotificationState()
        syncSoundEffectsState()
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
        email = authStore.session?.email ?? ""
    }

    private func updateFromProfile(_ profile: AppUser?) {
        userId = profile?.id.uuidString ?? (authStore.session?.userId.uuidString ?? "")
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
        photoUploadTask?.cancel()
        let uploadID = UUID()
        activePhotoUploadID = uploadID
        isUploadingPhoto = true
        errorMessage = nil
        #if DEBUG
        print("[SettingsViewModel] handlePhotoPicked: Starting photo upload...")
        #endif

        photoUploadTask = Task { [weak self] in
            guard let self else { return }
            do {
                guard let selectedData = try await item.loadTransferable(type: Data.self) else {
                    finishPhotoUpload(error: "Could not load the selected image.", uploadID: uploadID)
                    return
                }
                try Task.checkCancellation()

                guard let imageData = await Self.compressedJPEGData(from: selectedData) else {
                    finishPhotoUpload(error: "Could not process the selected image.", uploadID: uploadID)
                    return
                }
                try Task.checkCancellation()

                let oldURL = profileImageURL
                let newURL = try await profileManager.uploadProfileImage(data: imageData)
                try Task.checkCancellation()
                guard activePhotoUploadID == uploadID else { return }

                if let oldURL, oldURL != newURL {
                    imageCache.removeImage(for: oldURL)
                }

                #if DEBUG
                print("[SettingsViewModel] handlePhotoPicked: Upload completed, url=\(newURL)")
                #endif
                profileImageURL = newURL
                finishPhotoUpload(error: nil, uploadID: uploadID)
            } catch is CancellationError {
                finishPhotoUpload(error: nil, uploadID: uploadID)
            } catch {
                #if DEBUG
                print("[SettingsViewModel] handlePhotoPicked: Upload error - \(error.localizedDescription)")
                #endif
                finishPhotoUpload(error: error.localizedDescription, uploadID: uploadID)
            }
        }
    }

    private func finishPhotoUpload(error: String?, uploadID: UUID) {
        guard activePhotoUploadID == uploadID else { return }
        isUploadingPhoto = false
        errorMessage = error
        activePhotoUploadID = nil
        photoUploadTask = nil
    }

    private static func compressedJPEGData(from data: Data) async -> Data? {
        await Task.detached(priority: .userInitiated) {
            guard let image = UIImage(data: data) else {
                #if DEBUG
                print("[SettingsViewModel] handlePhotoPicked: Failed to decode image data")
                #endif
                return nil
            }
            #if DEBUG
            print("[SettingsViewModel] handlePhotoPicked: Image decoded, size=\(image.size)")
            #endif
            return image.jpegData(compressionQuality: 0.8)
        }.value
    }

    deinit {
        photoUploadTask?.cancel()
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

    func open(_ destination: SupportDestination) {
        let urlString: String
        switch destination {
        case .rateApp:
            urlString = AppShareHelper.appStoreOpenURL
        case .suggestImprovements:
            urlString = "https://tunnelvision.userjot.com"
        case .contactUs:
            urlString = "mailto:wwwwedddd@icloud.com"
        case .termsOfService:
            urlString = "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/"
        case .privacyPolicy:
            urlString = "https://tunnelvision-one.notion.site/privacy"
        }

        guard let url = URL(string: urlString) else { return }
        urlOpener.open(url)
    }

    // MARK: - Sound Effects
    func syncSoundEffectsState() {
        soundEffectsEnabled = soundPreferences.isSoundEffectsEnabled()
    }

    func updateSoundEffectsEnabled(_ isEnabled: Bool) {
        soundEffectsEnabled = isEnabled
        soundPreferences.setSoundEffectsEnabled(isEnabled)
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
    func signOut(completion: @escaping (Bool) -> Void) {
        Task {
            do {
                try await authSignOutProvider.signOut()
                authResetSignal.requestReset()
                completion(true)
            } catch {
                self.errorMessage = error.localizedDescription
                completion(false)
            }
        }
    }
    
    // MARK: - Delete Account
    func deleteAccount(completion: @escaping (Bool) -> Void) {
        guard !isDeletingAccount else { return }
        isDeletingAccount = true
        errorMessage = nil
        
        Task {
            do {
                try await authSignOutProvider.deleteAccount()
                self.isDeletingAccount = false
                self.authResetSignal.requestReset()
                completion(true)
            } catch {
                self.isDeletingAccount = false
                self.errorMessage = error.localizedDescription
                completion(false)
            }
        }
    }

    func syncSubscriptionStateAfterPaywall() {
        Task { @MainActor in
            do {
                let customerState = try await subscriptionStorefront.refreshCustomerState()
                if let entitlementID = customerState.activeEntitlementID {
                    subscriptionStatusProvider.setActive(entitlementId: entitlementID)
                } else {
                    subscriptionStatusProvider.setInactive()
                }

                await subscriptionManager.syncPremiumStatusToDatabase()
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}
