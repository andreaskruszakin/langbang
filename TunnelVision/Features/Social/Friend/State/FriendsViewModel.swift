import SwiftUI
@preconcurrency import Contacts

/// FriendsViewModel: drives Friends screen data and actions (requests, friends, contacts)
@MainActor
final class FriendsViewModel: ObservableObject {
    // Dependencies
    private let friendsService: FriendsService
    private let avatarStore: AvatarStore

    // Data
    @Published var pendingRequests: [(FriendRequest, UserSearchResult)] = []
    @Published var friends: [UserSearchResult] = []
    @Published var contacts: [ContactItem] = []

    // UI State
    @Published var isLoadingRequests: Bool = false
    @Published var isLoadingFriends: Bool = false
    @Published var isLoadingContacts: Bool = false
    @Published var alertMessage: String? = nil

    // Navigation intents
    @Published var selectedProfileId: UUID? = nil

    init(dependencies: AppDependencies) {
        self.friendsService = dependencies.friendsService
        self.avatarStore = dependencies.avatarStore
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

    func accept(request: FriendRequest) {
        guard let id = request.id else { return }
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

    func decline(request: FriendRequest) {
        guard let id = request.id else { return }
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
                        url: user.profile_image_url,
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
                        url: friend.profile_image_url,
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
        let accessStore = CNContactStore()
        accessStore.requestAccess(for: .contacts) { [weak self] granted, _ in
            guard granted else {
                DispatchQueue.main.async { self?.isLoadingContacts = false }
                return
            }
            // Perform heavy enumeration work off the main thread to avoid UI stalls
            DispatchQueue.global(qos: .userInitiated).async {
                let fetchStore = CNContactStore()
                let keys: [CNKeyDescriptor] = [CNContactGivenNameKey as CNKeyDescriptor, CNContactFamilyNameKey as CNKeyDescriptor]
                let request = CNContactFetchRequest(keysToFetch: keys)
                var items: [ContactItem] = []
                do {
                    try fetchStore.enumerateContacts(with: request) { c, _ in
                        let name = [c.givenName, c.familyName].filter { !$0.isEmpty }.joined(separator: " ")
                        guard !name.isEmpty else { return }
                        let initials = String(c.givenName.prefix(1) + c.familyName.prefix(1))
                        items.append(ContactItem(id: UUID().uuidString, name: name, initials: initials))
                    }
                } catch {
                    // Ignore failures silently; invite section can be hidden
                }
                DispatchQueue.main.async {
                    self?.isLoadingContacts = false
                    self?.contacts = Array(items.prefix(8))
                }
            }
        }
    }
}

// MARK: - Models
struct ContactItem: Identifiable, Hashable {
    let id: String
    let name: String
    let initials: String
}
