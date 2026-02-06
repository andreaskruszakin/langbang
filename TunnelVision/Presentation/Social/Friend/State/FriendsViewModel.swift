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
    var friends: [UserSearchResult] = []
    var contacts: [ContactItem] = []

    // UI State
    var isLoadingRequests: Bool = false
    var isLoadingFriends: Bool = false
    var isLoadingContacts: Bool = false
    var alertMessage: String? = nil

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
        loadFriends()
        loadContacts()
    }

    func refresh() {
        loadRequests()
        loadFriends()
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
                pairs.forEach { _, user in
                    avatarStore.upsert(
                        userId: user.id,
                        url: user.profileImageUrl,
                        username: user.username,
                        displayName: user.displayName
                    )
                }
            } catch {
                alertMessage = error.localizedDescription
            }
            isLoadingRequests = false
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
                list.forEach { friend in
                    avatarStore.upsert(
                        userId: friend.id,
                        url: friend.profileImageUrl,
                        username: friend.username,
                        displayName: friend.displayName
                    )
                }
            } catch {
                alertMessage = error.localizedDescription
            }
            isLoadingFriends = false
        }
    }

    private func loadContacts() {
        isLoadingContacts = true
        // Avoid permission prompts and Contacts access in Xcode previews
        if ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1" {
            DispatchQueue.main.async {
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
                    self.isLoadingContacts = false
                    return
                }
                let items = await contactsService.fetchContacts()
                self.contacts = Array(items.prefix(8))
                self.isLoadingContacts = false
            } catch {
                self.isLoadingContacts = false
            }
        }
    }
}
