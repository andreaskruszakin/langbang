import SwiftUI
@preconcurrency import Contacts

/// FriendsViewModel: drives Friends screen data and actions (requests, friends, contacts)
@MainActor
final class FriendsViewModel: ObservableObject {
    // Dependencies
    private let supabase: SupabaseManager

    // Data
    @Published var pendingRequests: [(SupabaseManager.FriendRequest, SupabaseManager.UserSearchResult)] = []
    @Published var friends: [SupabaseManager.UserSearchResult] = []
    @Published var contacts: [ContactItem] = []

    // UI State
    @Published var isLoadingRequests: Bool = false
    @Published var isLoadingFriends: Bool = false
    @Published var isLoadingContacts: Bool = false
    @Published var alertMessage: String? = nil

    // Navigation intents
    @Published var selectedProfileId: UUID? = nil

    init(supabase: SupabaseManager = .shared) {
        self.supabase = supabase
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

    func accept(request: SupabaseManager.FriendRequest) {
        guard let id = request.id else { return }
        supabase.acceptFriendRequest(requestId: id) { [weak self] success, error in
            DispatchQueue.main.async {
                if success {
                    self?.pendingRequests.removeAll { $0.0.id == id }
                    self?.loadFriends()
                } else {
                    self?.alertMessage = error ?? "Failed to accept request"
                }
            }
        }
    }

    func decline(request: SupabaseManager.FriendRequest) {
        guard let id = request.id else { return }
        supabase.declineFriendRequest(requestId: id) { [weak self] success, error in
            DispatchQueue.main.async {
                if success {
                    self?.pendingRequests.removeAll { $0.0.id == id }
                } else {
                    self?.alertMessage = error ?? "Failed to decline request"
                }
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
        supabase.fetchPendingFriendRequestsWithDetails { [weak self] pairs, error in
            DispatchQueue.main.async {
                self?.isLoadingRequests = false
                if let pairs = pairs {
                    self?.pendingRequests = pairs
                    pairs.forEach { _, user in
                        AvatarStore.shared.upsert(
                            userId: user.id,
                            url: user.profile_image_url,
                            username: user.username,
                            displayName: user.displayName
                        )
                    }
                } else if let error = error {
                    self?.alertMessage = error
                }
            }
        }
    }

    private func loadFriends() {
        isLoadingFriends = true
        supabase.fetchFriends { [weak self] list, error in
            DispatchQueue.main.async {
                self?.isLoadingFriends = false
                if var list = list {
                    // Sort alphabetically by displayName, fallback to username
                    list.sort { a, b in
                        let lhs = a.displayName.isEmpty ? a.username : a.displayName
                        let rhs = b.displayName.isEmpty ? b.username : b.displayName
                        return lhs.localizedCaseInsensitiveCompare(rhs) == .orderedAscending
                    }
                    self?.friends = list
                    list.forEach { friend in
                        AvatarStore.shared.upsert(
                            userId: friend.id,
                            url: friend.profile_image_url,
                            username: friend.username,
                            displayName: friend.displayName
                        )
                    }
                } else if let error = error {
                    self?.alertMessage = error
                }
            }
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


