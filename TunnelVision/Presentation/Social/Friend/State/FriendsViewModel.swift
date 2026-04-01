import SwiftUI
import Observation

/// FriendsViewModel: drives Friends screen data and actions (requests, friends, contacts)
@MainActor
@Observable
final class FriendsViewModel {
    // Dependencies
    private let friendsService: FriendsServiceProtocol
    private let avatarStore: AvatarStoreProtocol
    private let contactsService: ContactsServiceProtocol
    private let authStore: AuthStoreProtocol

    // Data
    var pendingRequests: [(Friend, UserSearchResult)] = []
    var pendingBuddyInvites: [HabitBuddyInvite] = []
    var friends: [UserSearchResult] = []
    var contacts: [ContactItem] = []

    // UI State
    var isLoadingRequests: Bool = false
    var isLoadingBuddyRequests: Bool = false
    var isLoadingFriends: Bool = false
    var isLoadingContacts: Bool = false
    var alertMessage: String? = nil
    var contactsPermissionDenied: Bool = false

    // Navigation intents
    var selectedProfileId: UUID? = nil
    
    var currentUsername: String? {
        authStore.userProfile?.username
    }

    init(
        friendsService: FriendsServiceProtocol,
        avatarStore: AvatarStoreProtocol,
        contactsService: ContactsServiceProtocol,
        authStore: AuthStoreProtocol
    ) {
        self.friendsService = friendsService
        self.avatarStore = avatarStore
        self.contactsService = contactsService
        self.authStore = authStore
    }

    // MARK: - Public API
    func onAppear() {
        loadRequests()
        loadBuddyInvites()
        loadFriends()
        syncContactsIfAuthorized()
    }

    func syncContacts() {
        guard !isLoadingContacts else { return }
        loadContacts()
    }

    enum SyncContactsTapAction: Sendable {
        case showPermissionPrimer
        case openSettings
        case sync
    }

    func syncContactsTapAction() -> SyncContactsTapAction {
        switch contactsService.authorizationStatus() {
        case .notDetermined:
            return .showPermissionPrimer
        case .denied, .restricted:
            contactsPermissionDenied = true
            return .openSettings
        case .authorized, .limited:
            contactsPermissionDenied = false
            return .sync
        }
    }

    var shouldShowSyncContactsCard: Bool {
        switch contactsService.authorizationStatus() {
        case .authorized, .limited:
            return false
        case .notDetermined, .denied, .restricted:
            return true
        }
    }

    func onAppDidBecomeActive() {
        syncContactsIfAuthorized()
    }

    func refresh() {
        loadRequests()
        loadBuddyInvites()
        loadFriends()
        syncContactsIfAuthorized()
    }

    func accept(request: Friend) {
        let id = request.id
        Task {
            do {
                try await friendsService.accept(requestId: id)
                pendingRequests.removeAll { $0.0.id == id }
                loadFriends()
            } catch {
                alertMessage = error.localizedDescription
            }
        }
    }

    func decline(request: Friend) {
        let id = request.id
        Task {
            do {
                try await friendsService.decline(requestId: id)
                pendingRequests.removeAll { $0.0.id == id }
            } catch {
                alertMessage = error.localizedDescription
            }
        }
    }

    func acceptBuddyInvite(inviteId: UUID) {
        Task {
            do {
                try await friendsService.acceptBuddyInvite(inviteId: inviteId)
                pendingBuddyInvites.removeAll { $0.id == inviteId }
            } catch {
                alertMessage = error.localizedDescription
            }
        }
    }

    func declineBuddyInvite(inviteId: UUID) {
        Task {
            do {
                try await friendsService.declineBuddyInvite(inviteId: inviteId)
                pendingBuddyInvites.removeAll { $0.id == inviteId }
            } catch {
                alertMessage = error.localizedDescription
            }
        }
    }

    func openProfile(userIdString: String) {
        if let uid = UUID(uuidString: userIdString) { selectedProfileId = uid }
    }

    func invite(contact: ContactItem) {
        // No-op: the view triggers ShareLink; keep for symmetry/testing hooks
    }

    func sendFriendRequest(to userId: UUID) async throws {
        try await friendsService.sendFriendRequest(to: userId)
    }

    func sendFriendRequest(referralCode: String) async throws {
        try await friendsService.sendFriendRequest(referralCode: referralCode)
    }

    func searchUsers(query: String) async throws -> [UserSearchResult] {
        try await friendsService.searchUsers(query: query)
    }

    // MARK: - Loads
    private func loadRequests() {
        isLoadingRequests = true
        Task {
            do {
                let pairs = try await friendsService.fetchPendingRequestsWithDetails()
                pendingRequests = pairs
                avatarStore.upsert(records: pairs.map { _, user in
                    AvatarRecord(
                        userId: user.id,
                        profileImageURL: user.profileImageUrl,
                        username: user.username,
                        displayName: user.displayName
                    )
                })
            } catch {
                alertMessage = error.localizedDescription
            }
            isLoadingRequests = false
        }
    }

    private func loadBuddyInvites() {
        isLoadingBuddyRequests = true
        Task {
            do {
                let invites = try await friendsService.fetchPendingBuddyInvites()
                pendingBuddyInvites = invites
                avatarStore.upsert(records: invites.map { invite in
                    AvatarRecord(
                        userId: invite.inviterUserId.uuidString.lowercased(),
                        profileImageURL: invite.inviterAvatarURL?.absoluteString,
                        username: invite.inviterUsername,
                        displayName: invite.inviterDisplayName
                    )
                })
            } catch {
                alertMessage = error.localizedDescription
            }
            isLoadingBuddyRequests = false
        }
    }

    private func loadFriends() {
        isLoadingFriends = true
        Task {
            do {
                var list = try await friendsService.fetchFriends()
                list.sort { a, b in
                    let lhs = a.displayName.isEmpty ? a.username : a.displayName
                    let rhs = b.displayName.isEmpty ? b.username : b.displayName
                    return lhs.localizedCaseInsensitiveCompare(rhs) == .orderedAscending
                }
                friends = list
                avatarStore.upsert(records: list.map { friend in
                    AvatarRecord(
                        userId: friend.id,
                        profileImageURL: friend.profileImageUrl,
                        username: friend.username,
                        displayName: friend.displayName
                    )
                })
            } catch {
                alertMessage = error.localizedDescription
            }
            isLoadingFriends = false
        }
    }

    private func loadContacts() {
        isLoadingContacts = true
        contactsPermissionDenied = false

        // Avoid permission prompts and Contacts access in Xcode previews
        if ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1" {
            Task { @MainActor in
                self.isLoadingContacts = false
                self.contacts = []
            }
            return
        }
        Task { [weak self] in
            guard let self else { return }
            do {
                let granted = try await contactsService.requestAccess()
                guard granted else {
                    self.contactsPermissionDenied = true
                    self.isLoadingContacts = false
                    return
                }
                let items = await contactsService.fetchContacts()
                self.contacts = Array(items.prefix(8))
                self.isLoadingContacts = false
            } catch {
                self.contactsPermissionDenied = true
                self.isLoadingContacts = false
            }
        }
    }

    private func syncContactsIfAuthorized() {
        guard !isLoadingContacts, contacts.isEmpty else { return }
        switch contactsService.authorizationStatus() {
        case .authorized, .limited:
            loadContacts()
        case .notDetermined, .denied, .restricted:
            break
        }
    }
}
