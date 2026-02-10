import SwiftUI

struct HabitBuddyInviteSheet: View {
    @Environment(\.dismiss) private var dismiss

    let habitTitle: String
    let existingBuddy: HabitFriend?
    let friendsService: FriendsServiceProtocol
    let onInvited: (HabitFriend) -> Void

    @State private var friends: [UserSearchResult] = []
    @State private var isLoading: Bool = false
    @State private var errorMessage: String?
    @State private var pendingInvite: UserSearchResult?
    @State private var showInviteConfirmation: Bool = false
    @State private var invitedBuddy: HabitFriend?

    init(
        habitTitle: String,
        existingBuddy: HabitFriend?,
        friendsService: FriendsServiceProtocol,
        initialFriends: [UserSearchResult] = [],
        onInvited: @escaping (HabitFriend) -> Void
    ) {
        self.habitTitle = habitTitle
        self.existingBuddy = existingBuddy
        self.friendsService = friendsService
        self.onInvited = onInvited
        _friends = State(initialValue: initialFriends)
        _invitedBuddy = State(initialValue: existingBuddy)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Color(red: 0.1098, green: 0.1098, blue: 0.1192).ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        header

                        if let invitedBuddy {
                            linkedBuddyCard(invitedBuddy)
                        } else {
                            friendsSection
                        }

                        if let errorMessage {
                            Text(errorMessage)
                                .font(.footnote)
                                .foregroundStyle(DSColors.error)
                                .padding(.horizontal, 4)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 16)
                    .padding(.bottom, 24)
                }
            }
            .navigationTitle("Buddy up")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
            .task {
                await loadFriendsIfNeeded()
            }
            .alert("Invite this friend?", isPresented: $showInviteConfirmation) {
                Button("Invite") {
                    confirmInvite()
                }
                Button("Cancel", role: .cancel) {
                    pendingInvite = nil
                }
            } message: {
                Text(inviteConfirmationText)
            }
        }
        .preferredColorScheme(.dark)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Invite one friend to \"\(habitTitle)\"")
                .font(.headline)
                .foregroundStyle(.white)

            Text("One buddy per habit.")
                .font(.footnote)
                .foregroundStyle(.white.opacity(0.55))
        }
        .padding(.horizontal, 4)
    }

    @ViewBuilder
    private var friendsSection: some View {
        if isLoading {
            ProgressView()
                .tint(.white)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.vertical, 24)
        } else if dedupedFriends.isEmpty {
            Text("No friends to invite yet.")
                .font(.footnote)
                .foregroundStyle(.white.opacity(0.55))
                .padding(.horizontal, 4)
                .padding(.top, 8)
        } else {
            VStack(spacing: 8) {
                ForEach(dedupedFriends, id: \.id) { friend in
                    UserRow(
                        userId: friend.id,
                        displayName: friendDisplayName(friend),
                        username: "In your contacts",
                        avatarURL: friend.profileImageUrl,
                        isPremium: friend.isPremium,
                        accessory: AnyView(inviteButton(for: friend)),
                        customLeading: nil
                    )
                }
            }
        }
    }

    private func linkedBuddyCard(_ buddy: HabitFriend) -> some View {
        UserRow(
            userId: buddy.id.uuidString,
            displayName: buddy.name,
            username: "Buddy linked",
            avatarURL: buddy.avatarURL?.absoluteString,
            accessory: AnyView(linkedPill),
            customLeading: nil
        )
    }

    private var linkedPill: some View {
        Text("Linked")
            .font(.footnote.weight(.semibold))
            .foregroundStyle(.white.opacity(0.8))
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Color.white.opacity(0.08), in: Capsule())
    }

    @ViewBuilder
    private func inviteButton(for friend: UserSearchResult) -> some View {
        if #available(iOS 26.0, *) {
            Button {
                pendingInvite = friend
                showInviteConfirmation = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "plus")
                        .font(.footnote.weight(.bold))
                    Text("Invite")
                        .font(.footnote.weight(.semibold))
                }
                .foregroundStyle(.white)
            }
            .buttonStyle(.glass)
        } else {
            Button {
                pendingInvite = friend
                showInviteConfirmation = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "plus")
                        .font(.system(size: 13, weight: .semibold))
                    Text("Invite")
                        .font(.system(size: 13, weight: .semibold))
                }
                    .foregroundStyle(.white)
                    .frame(width: 64, height: 28)
                    .background(.ultraThinMaterial, in: Capsule())
            }
        }
    }

    private var dedupedFriends: [UserSearchResult] {
        var seen = Set<String>()
        return friends.filter { seen.insert($0.id).inserted }
    }

    private var inviteConfirmationText: String {
        guard let pendingInvite else {
            return ""
        }
        return "Invite \(friendDisplayName(pendingInvite)) to join this habit with you?"
    }

    private func friendDisplayName(_ friend: UserSearchResult) -> String {
        let trimmed = friend.displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? friend.username : trimmed
    }

    private func confirmInvite() {
        defer {
            pendingInvite = nil
            showInviteConfirmation = false
        }

        guard invitedBuddy == nil else {
            return
        }
        guard let pendingInvite else {
            return
        }
        guard let friendId = UUID(uuidString: pendingInvite.id) else {
            errorMessage = "Couldn’t invite this friend right now."
            return
        }

        let friend = HabitFriend(
            id: friendId,
            name: friendDisplayName(pendingInvite),
            avatarURL: pendingInvite.profileImageUrl.flatMap(URL.init(string:))
        )

        invitedBuddy = friend
        onInvited(friend)
        dismiss()
    }

    @MainActor
    private func loadFriendsIfNeeded() async {
        guard invitedBuddy == nil, friends.isEmpty, !isLoading else { return }

        isLoading = true
        defer { isLoading = false }

        do {
            friends = try await friendsService.fetchFriends()
            errorMessage = nil
        } catch {
            errorMessage = "Couldn’t load friends. Please try again."
        }
    }
}

private struct HabitBuddyInvitePreviewFriendsService: FriendsServiceProtocol {
    let friends: [UserSearchResult]

    func searchUsers(query: String) async throws -> [UserSearchResult] { [] }
    func sendFriendRequest(to addresseeId: UUID) async throws {}
    func sendFriendRequest(referralCode: String) async throws {}
    func accept(requestId: UUID) async throws {}
    func decline(requestId: UUID) async throws {}
    func remove(friendUserId: UUID) async throws {}
    func blockUser(_ blockedUserId: UUID) async throws {}
    func reportUser(_ reportedUserId: UUID, reason: String, details: String?) async throws {}
    func getFriendshipStatus(with userId: UUID) async throws -> String? { nil }
    func fetchFriends() async throws -> [UserSearchResult] { friends }
    func fetchPendingRequestsWithDetails() async throws -> [(Friend, UserSearchResult)] { [] }
    func fetchPendingBuddyInvites() async throws -> [HabitBuddyInvite] { [] }
    func acceptBuddyInvite(inviteId: UUID) async throws {}
    func declineBuddyInvite(inviteId: UUID) async throws {}
}

private enum HabitBuddyInvitePreviewData {
    static let friends: [UserSearchResult] = [
        UserSearchResult(
            id: "1FBC419C-E7EE-4A04-B14E-6D8A9A7DF58C",
            username: "marco",
            displayName: "Marco",
            profileImageUrl: "https://i.pravatar.cc/150?img=12",
            isPremium: false
        ),
        UserSearchResult(
            id: "8D4A5AA0-22E2-45CF-9E9E-C16E3E4614A3",
            username: "anastasia",
            displayName: "Anastasia",
            profileImageUrl: "https://i.pravatar.cc/150?img=32",
            isPremium: true
        ),
        UserSearchResult(
            id: "1E818B9B-20AE-45D5-B632-5267A4CA3B85",
            username: "chicurumbik",
            displayName: "Chicurumbik",
            profileImageUrl: "https://i.pravatar.cc/150?img=5",
            isPremium: false
        ),
        UserSearchResult(
            id: "2AFB1525-8F3B-4FD2-B6D3-E7DE2B8D30F4",
            username: "ryan",
            displayName: "Ryan",
            profileImageUrl: "https://i.pravatar.cc/150?img=14",
            isPremium: false
        )
    ]
}

#Preview("Buddy Invite Sheet - Fake Data") {
    let factory = MockAppContainer()
    HabitBuddyInviteSheet(
        habitTitle: "Read before bed",
        existingBuddy: nil,
        friendsService: HabitBuddyInvitePreviewFriendsService(friends: HabitBuddyInvitePreviewData.friends),
        initialFriends: HabitBuddyInvitePreviewData.friends,
        onInvited: { _ in }
    )
    .environment(factory.avatarStore)
    .environment(ImageCache())
    .preferredColorScheme(.dark)
}
