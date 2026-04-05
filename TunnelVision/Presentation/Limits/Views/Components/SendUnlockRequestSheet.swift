import SwiftUI

struct SendUnlockRequestSheet: View {
    let viewModel: LimitsViewModel
    let factory: PresentationDependencyFactory
    @Environment(\.dismiss) private var dismiss

    @State private var friends: [UserSearchResult] = []
    @State private var selectedFriend: UserSearchResult?
    @State private var timeMinutes: Int = 5
    @State private var plea: String = ""
    @State private var isLoadingFriends = true
    @State private var isSending = false

    private let timeOptions = [1, 5, 10, 15, 30, 45, 60]

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            Text("Request Time")
                .font(DSTypography.title3)
                .foregroundStyle(DSColors.textPrimary)

            friendSelector
            timeSelector
            pleaField

            Spacer()

            sendButton
        }
        .padding(.horizontal, DSSpacing.screenPadding)
        .padding(.top, 24)
        .padding(.bottom, 16)
        .task { await loadFriends() }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .preferredColorScheme(.dark)
    }

    // MARK: - Friend Selector

    private var friendSelector: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Ask")
                .font(DSTypography.body)
                .foregroundStyle(DSColors.textSecondary)

            if isLoadingFriends {
                HStack(spacing: 8) {
                    ProgressView()
                        .tint(.white)
                    Text("Loading friends...")
                        .font(DSTypography.bodySmall)
                        .foregroundStyle(DSColors.textSecondary)
                }
            } else if friends.isEmpty {
                Text("No friends yet. Add friends to send requests.")
                    .font(DSTypography.bodySmall)
                    .foregroundStyle(DSColors.textSecondary)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(friends, id: \.id) { friend in
                            FriendChip(
                                friend: friend,
                                isSelected: selectedFriend?.id == friend.id,
                                onTap: { selectedFriend = friend }
                            )
                        }
                    }
                }
            }
        }
    }

    // MARK: - Time Selector

    private var timeSelector: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("for")
                .font(DSTypography.body)
                .foregroundStyle(DSColors.textSecondary)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(timeOptions, id: \.self) { minutes in
                        Button {
                            timeMinutes = minutes
                        } label: {
                            Text("\(minutes) min")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(timeMinutes == minutes ? .black : .white)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 10)
                                .background(
                                    Capsule()
                                        .fill(timeMinutes == minutes ? Color.white : Color.white.opacity(0.1))
                                )
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(minutes) minutes")
                        .accessibilityAddTraits(timeMinutes == minutes ? .isSelected : [])
                    }
                }
            }
        }
    }

    // MARK: - Plea Field

    private var pleaField: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Your message")
                .font(DSTypography.body)
                .foregroundStyle(DSColors.textSecondary)

            TextField("Plssss allow me...", text: $plea, axis: .vertical)
                .font(DSTypography.body)
                .foregroundStyle(DSColors.textPrimary)
                .lineLimit(3...6)
                .textFieldStyle(.plain)
                .padding(CardTokens.padding)
                .glassCard()
        }
    }

    // MARK: - Send Button

    private var sendButton: some View {
        ActionButton(
            title: isSending ? "Sending..." : "Send Request",
            style: .primary,
            isLoading: isSending,
            isDisabled: selectedFriend == nil || plea.isEmpty
        ) {
            guard let friend = selectedFriend,
                  let friendId = UUID(uuidString: friend.id) else { return }
            isSending = true
            viewModel.sendUnlockRequest(to: friendId, timeMinutes: timeMinutes, plea: plea)
            dismiss()
        }
    }

    // MARK: - Data Loading

    private func loadFriends() async {
        isLoadingFriends = true
        do {
            friends = try await factory.profile.friendsServiceProtocol.fetchFriends()
        } catch {
            friends = []
        }
        isLoadingFriends = false
    }
}

// MARK: - Friend Chip

private struct FriendChip: View {
    let friend: UserSearchResult
    let isSelected: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 8) {
                Circle()
                    .fill(Color.blue.opacity(0.3))
                    .frame(width: 32, height: 32)
                    .overlay {
                        Text(String(displayName.prefix(1)).uppercased())
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.white)
                    }

                Text(displayName)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.white)
                    .lineLimit(1)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(
                Capsule()
                    .fill(isSelected ? Color.white.opacity(0.2) : Color.white.opacity(0.08))
            )
            .overlay {
                Capsule()
                    .stroke(isSelected ? Color.white.opacity(0.4) : Color.white.opacity(0.12), lineWidth: 1)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(displayName)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var displayName: String {
        let name = friend.displayName.isEmpty ? friend.username : friend.displayName
        return name.isEmpty ? "Unknown" : name
    }
}

// MARK: - Previews

#Preview("Send Unlock Request") {
    let factory = MockAppContainer()
    SendUnlockRequestSheet(viewModel: .preview(), factory: factory)
}
