import SwiftUI

struct AddByVisionnameView: View {
    @State private var vm: FriendsViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var input: String = ""
    @State private var isSubmitting: Bool = false
    @State private var isSearching: Bool = false
    @State private var searchResults: [UserSearchResult] = []
    @State private var message: String? = nil
    @State private var showNoUserOverlay: Bool = false

    init(factory: PresentationDependencyFactory, prefilledText: String? = nil) {
        _vm = State(initialValue: factory.profile.makeFriendsViewModel())
        _input = State(initialValue: prefilledText ?? "")
    }

    var body: some View {
        ZStack {
            DSColors.surfaceElevated.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 20) {
                StyledTextField(
                    placeholder: "Enter Visionname or Referral Code",
                    text: $input
                )
                .submitLabel(.send)
                .onSubmit { send() }
                .onChange(of: input) { _, _ in
                    // hide overlay while typing again
                    withAnimation(.easeOut(duration: 0.2)) {
                        showNoUserOverlay = false
                    }
                    message = nil
                    searchResults = []
                }

                if let username = vm.currentUsername, !username.isEmpty {
                    (
                        Text("By the way, your Vision Name is ")
                            .foregroundStyle(.gray)
                        + Text(username)
                            .foregroundStyle(.white)
                            .fontWeight(.semibold)
                    )
                    .font(.footnote)
                }

                if let message = message {
                    Text(message)
                        .font(.footnote)
                        .foregroundStyle(.gray)
                }

                if isSearching {
                    HStack(spacing: 8) {
                        ProgressView()
                        Text("Searching...")
                            .font(.footnote)
                            .foregroundStyle(.gray)
                    }
                }

                if !searchResults.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Select a user")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.gray)

                        ForEach(searchResults, id: \.id) { user in
                            Button {
                                sendRequest(to: user)
                            } label: {
                                UserRow(
                                    userId: user.id,
                                    displayName: user.displayName.isEmpty ? user.username : user.displayName,
                                    username: user.username,
                                    avatarURL: user.profileImageUrl,
                                    isPremium: user.isPremium,
                                    accessory: AnyView(
                                        Image(systemName: "paperplane.fill")
                                            .font(.system(size: 14, weight: .semibold))
                                            .foregroundStyle(.white)
                                    )
                                )
                            }
                            .accessibilityLabel("Send friend request")
                            .buttonStyle(.plain)
                            .disabled(isSubmitting)
                        }
                    }
                }

                Spacer()
            }
            .padding(16)
        }
        .overlay(alignment: .center) {
            if showNoUserOverlay {
                noUserFoundOverlay
                    .transition(.scale.combined(with: .opacity))
            }
        }
        .safeAreaInset(edge: .bottom) {
            ActionButton(
                title: "Send request",
                style: .primary,
                isLoading: isSubmitting,
                isDisabled: !canSend
            ) {
                send()
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 12)
        }
        .navigationBarBackButtonHidden(false)
        .toolbarTitleDisplayMode(.inline)
        .navigationTitle("Visionname or Referral Code")
    }

    private var canSend: Bool { !input.trimmed.isEmpty }

    private func send() {
        let query = input.trimmed
        guard !query.isEmpty, !isSubmitting else { return }
        isSubmitting = true
        isSearching = false
        message = nil
        searchResults = []
        showNoUserOverlay = false

        Task { await handleSend(query: query) }
    }

    @MainActor
    private func handleSend(query: String) async {
        // 1) Direct UUID path
        if let uid = UUID(uuidString: query) {
            sendRequest(to: uid, username: nil)
            return
        }

        // 2) Referral code path (if it looks like a code)
        if isPotentialReferralCode(query) {
            isSearching = true
            do {
                try await vm.sendFriendRequest(referralCode: query)
                isSubmitting = false
                isSearching = false
                message = "Request sent"
                input = ""
                return
            } catch {
                let errorMessage = error.localizedDescription
                if errorMessage.localizedCaseInsensitiveContains("referral code") {
                    // Fall back to username search if code not found
                    await searchByUsername(query: query)
                } else {
                    isSubmitting = false
                    isSearching = false
                    message = errorMessage
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) {
                        showNoUserOverlay = true
                    }
                }
                return
            }
        }

        // 3) Username lookup
        await searchByUsername(query: query)
    }

    @MainActor
    private func searchByUsername(query: String) async {
        isSearching = true
        do {
            let users = try await vm.searchUsers(query: query)
            if let exact = users.first(where: { $0.username.lowercased() == query.lowercased() }) {
                isSearching = false
                sendRequest(to: exact)
            } else if users.isEmpty {
                isSubmitting = false
                isSearching = false
                message = "User not found"
                withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) {
                    showNoUserOverlay = true
                }
            } else {
                isSubmitting = false
                isSearching = false
                searchResults = users
                message = "Select a user to send a request."
            }
        } catch {
            isSubmitting = false
            isSearching = false
            message = error.localizedDescription
            withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) {
                showNoUserOverlay = true
            }
        }
    }

    private func isPotentialReferralCode(_ query: String) -> Bool {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count == 6 else { return false }
        return trimmed.allSatisfy { $0.isLetter || $0.isNumber }
    }

    private func sendRequest(to user: UserSearchResult) {
        guard let userId = UUID(uuidString: user.id) else {
            isSubmitting = false
            isSearching = false
            message = "Invalid user id"
            return
        }
        sendRequest(to: userId, username: user.username)
    }

    private func sendRequest(to userId: UUID, username: String?) {
        isSubmitting = true
        isSearching = false
        message = nil

        Task {
            do {
                try await vm.sendFriendRequest(to: userId)
                isSubmitting = false
                searchResults = []
                if let username {
                    message = "Request sent to @\(username)"
                } else {
                    message = "Request sent"
                }
                input = ""
            } catch {
                isSubmitting = false
                message = error.localizedDescription
            }
        }
    }


    // MARK: - Views
    private var noUserFoundOverlay: some View {
        InlineStatusOverlay(
            icon: "person.crop.circle.fill.badge.xmark",
            message: "No user found to add",
            tint: Color(red: 1, green: 0.25, blue: 0.45),
            gradient: [
                Color(red: 0.35, green: 0, blue: 0.05).opacity(0.9),
                Color(red: 0.15, green: 0, blue: 0.05).opacity(0.9)
            ]
        )
        .padding(.top, 24)
    }
}

#Preview {
    let factory = MockAppContainer()
    NavigationStack { AddByVisionnameView(factory: factory) }
        .preferredColorScheme(.dark)
        .withAppContainer(factory)
}
