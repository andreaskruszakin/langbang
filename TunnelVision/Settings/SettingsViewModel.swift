import Foundation
import SwiftUI
import PhotosUI
import UserNotifications
import Combine

// MARK: - ViewModel for SettingsView
@MainActor
final class SettingsViewModel: ObservableObject {
    // Inputs
    private let supabase: SupabaseManager

    // Published UI state
    @Published var displayName: String = ""
    @Published var username: String = ""
    @Published var email: String = ""
    @Published var profileImageURL: String?
    @Published var userId: String = ""
    @Published var notificationsEnabled: Bool = false
    @Published var showHabitsOnPublicProfile: Bool = true
    @Published var isUploadingPhoto: Bool = false
    @Published var activeEdit: EditKind? = nil
    @Published var editDraft: String = ""
    @Published var isPhotosPickerPresented: Bool = false
    @Published var errorMessage: String?

    enum EditKind: Identifiable { case name, username
        var id: Int { self == .name ? 0 : 1 }
        var title: String { self == .name ? "Edit Name" : "Edit Username" }
        var placeholder: String { self == .name ? "Name" : "Username" }
    }

    private var cancellables: Set<AnyCancellable> = []

    init(supabase: SupabaseManager = .shared) {
        self.supabase = supabase
        bindProfile()
    }

    // MARK: - Lifecycle
    func onAppear() {
        syncNotificationState()
    }

    // MARK: - Profile Binding
    private func bindProfile() {
        // Seed immediately
        updateFromProfile(supabase.userProfile)
        email = supabase.currentUser?.email ?? ""

        supabase.$userProfile
            .compactMap { $0 }
            .receive(on: DispatchQueue.main)
            .sink { [weak self] profile in
                self?.updateFromProfile(profile)
            }
            .store(in: &cancellables)

        supabase.$currentUser
            .receive(on: DispatchQueue.main)
            .sink { [weak self] user in
                self?.email = user?.email ?? ""
            }
            .store(in: &cancellables)
    }

    private func updateFromProfile(_ profile: UserProfile?) {
        userId = profile?.id ?? (supabase.currentUser?.id.uuidString ?? "")
        displayName = profile?.displayName ?? ""
        username = profile?.username ?? ""
        profileImageURL = profile?.profileImageUrl
        showHabitsOnPublicProfile = profile?.showHabitsOnPublicProfile ?? true
        #if DEBUG
        print("[SettingsViewModel] profileImageURL=\(profile?.profileImageUrl ?? "nil") showHabitsOnPublicProfile=\(showHabitsOnPublicProfile)")
        #endif
    }

    // MARK: - Edit name/username
    func beginEdit(_ kind: EditKind) {
        activeEdit = kind
        editDraft = (kind == .name ? displayName : username)
    }

    func commitEdit() {
        guard let kind = activeEdit else { return }
        let trimmed = editDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { activeEdit = nil; return }
        if kind == .name {
            supabase.updateDisplayName(trimmed) { [weak self] success, errorMessage in
                DispatchQueue.main.async {
                    if success {
                        self?.displayName = trimmed
                        self?.errorMessage = nil
                    } else if let errorMessage {
                        self?.errorMessage = errorMessage
                    }
                    self?.activeEdit = nil
                }
            }
        } else {
            supabase.updateProfile(username: trimmed, displayName: displayName) { [weak self] _, _ in
                DispatchQueue.main.async {
                    self?.username = trimmed
                    self?.errorMessage = nil
                    self?.activeEdit = nil
                }
            }
        }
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
                    supabase.uploadProfileImage(image) { [weak self] success, url in
                        DispatchQueue.main.async {
                            guard let self else { return }
                            self.isUploadingPhoto = false
                            #if DEBUG
                            print("[SettingsViewModel] handlePhotoPicked: Upload completed, success=\(success), url=\(url ?? "nil")")
                            #endif
                            if success, let newURL = url {
                                // Clear old cached image if we had one
                                if let oldURL = self.profileImageURL {
                                    ImageCache.shared.removeImage(for: oldURL)
                                }
                                self.profileImageURL = newURL
                                #if DEBUG
                                print("[SettingsViewModel] handlePhotoPicked: Updated profileImageURL to \(newURL)")
                                #endif
                            }
                        }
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
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            DispatchQueue.main.async { [weak self] in
                self?.notificationsEnabled = settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional
            }
        }
    }

    func toggleNotifications(_ isOn: Bool, onDenied: @escaping () -> Void) {
        if isOn {
            UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound]) { granted, _ in
                DispatchQueue.main.async { [weak self] in
                    self?.notificationsEnabled = granted
                    if !granted { onDenied() }
                }
            }
        } else {
            // Can't revoke via API; instruct user
            onDenied()
        }
    }

    func openSystemSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
    }
    
    // MARK: - Privacy Settings
    func updateShowHabitsOnPublicProfile(_ show: Bool) {
        showHabitsOnPublicProfile = show
        supabase.updateShowHabitsOnPublicProfile(show) { [weak self] success, errorMessage in
            DispatchQueue.main.async {
                if !success {
                    // Revert on failure
                    self?.showHabitsOnPublicProfile = !show
                    self?.errorMessage = errorMessage
                } else {
                    self?.errorMessage = nil
                }
            }
        }
    }

    // MARK: - Sign Out
    func signOut(completion: @escaping () -> Void) {
        supabase.signOut { _, _ in completion() }
    }
}


