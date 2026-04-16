import SwiftUI
import UIKit
import FamilyControls
import ManagedSettings

struct SendUnlockRequestSheet: View {
    let viewModel: LimitsViewModel
    let factory: PresentationDependencyFactory
    let route: DeepLinkManager.UnlockRequestComposerRoute?

    @Environment(\.dismiss) private var dismiss

    @State private var friends: [UserSearchResult] = []
    @State private var selectedFriend: UserSearchResult?
    @State private var timeMinutes: Int = 15
    @State private var plea: String = ""
    @State private var isLoadingFriends = true
    @State private var friendsLoadError: String?
    @State private var isSending = false
    @State private var sendError: String?

    private let timeOptions = Array(1...60)

    init(
        viewModel: LimitsViewModel,
        factory: PresentationDependencyFactory,
        route: DeepLinkManager.UnlockRequestComposerRoute? = nil,
        initialFriends: [UserSearchResult] = []
    ) {
        self.viewModel = viewModel
        self.factory = factory
        self.route = route
        _friends = State(initialValue: initialFriends)
        _selectedFriend = State(initialValue: initialFriends.first)
        _isLoadingFriends = State(initialValue: initialFriends.isEmpty)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                DSColors.background
                    .ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 28) {
                        messageSection

                        if let sendError {
                            Text(sendError)
                                .font(.footnote)
                                .foregroundStyle(.red)
                        }

                        Divider()
                            .overlay(DSColors.dividerSubtle)

                        approversSection

                        Divider()
                            .overlay(DSColors.dividerSubtle)

                        durationSection

                        if !hasRequestedTarget {
                            Text("Open this from a blocked app to request time for a specific app.")
                                .font(.footnote)
                                .foregroundStyle(DSColors.textSecondary)
                        }
                    }
                    .padding(.horizontal, DSSpacing.screenPadding)
                    .padding(.top, 20)
                    .padding(.bottom, 24)
                }
                .scrollIndicators(.hidden)
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbarContent }
            .safeAreaInset(edge: .bottom) {
                sendButtonBar
            }
        }
        .task {
            await viewModel.reassertBlockingState()
            guard friends.isEmpty else { return }
            await loadFriends()
        }
        .onDisappear {
            Task { @MainActor in
                await viewModel.reassertBlockingState()
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .preferredColorScheme(.dark)
    }

    private var approversSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Choose approvers")
                .font(.title2.weight(.bold))
                .foregroundStyle(DSColors.textPrimary)

            if isLoadingFriends {
                HStack(spacing: 10) {
                    ProgressView()
                        .tint(.white)

                    Text("Loading friends...")
                        .font(.body)
                        .foregroundStyle(DSColors.textSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(height: 96)
            } else if let friendsLoadError {
                VStack(spacing: 8) {
                    Text(friendsLoadError)
                        .font(.body)
                        .foregroundStyle(DSColors.textSecondary)
                    Button("Retry") {
                        Task { await loadFriends() }
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                }
            } else if friends.isEmpty {
                Text("No friends yet. Add friends to send requests.")
                    .font(.body)
                    .foregroundStyle(DSColors.textSecondary)
            } else {
                ScrollView(.horizontal) {
                    LazyHStack(alignment: .top, spacing: 20) {
                        ForEach(friends, id: \.id) { friend in
                            ApproverTile(
                                friend: friend,
                                isSelected: selectedFriend?.id == friend.id,
                                onTap: { selectedFriend = friend }
                            )
                        }
                    }
                    .padding(.horizontal, DSSpacing.screenPadding)
                }
                .scrollIndicators(.hidden)
                .frame(height: 108, alignment: .topLeading)
                .padding(.horizontal, -DSSpacing.screenPadding)
            }
        }
    }

    private var durationSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Request duration")
                .font(.title2.weight(.bold))
                .foregroundStyle(DSColors.textPrimary)

            Picker("Request duration", selection: $timeMinutes) {
                ForEach(timeOptions, id: \.self) { minutes in
                    Text("\(minutes) min")
                        .tag(minutes)
                }
            }
            .pickerStyle(.wheel)
            .labelsHidden()
            .frame(maxWidth: .infinity)
            .frame(height: 176)
            .clipped()
        }
    }

    private var messageSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Why do you need more time?")
                .font(.title2.weight(.bold))
                .foregroundStyle(DSColors.textPrimary)

            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(Color.white.opacity(0.05))
                    .overlay {
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .stroke(Color.white.opacity(0.08), lineWidth: 1)
                    }

                if plea.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Text("Add a short note for your friend...")
                        .font(.body)
                        .foregroundStyle(DSColors.textTertiary)
                        .padding(.horizontal, 18)
                        .padding(.top, 16)
                        .allowsHitTesting(false)
                }

                ReturnDismissTextView(text: $plea)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .frame(minHeight: 132)
            }
        }
    }

    private var sendButtonBar: some View {
        VStack(spacing: 0) {
            ActionButton(
                title: isSending ? "Sending..." : "Send Request",
                style: .primary,
                isLoading: isSending,
                isDisabled: selectedFriend == nil || !hasRequestedTarget
            ) {
                guard let friend = selectedFriend,
                      let friendId = UUID(uuidString: friend.id) else { return }
                Task { @MainActor in
                    isSending = true
                    sendError = nil
                    let didSend = await viewModel.sendUnlockRequest(
                        to: friendId,
                        requestedApplicationToken: route?.applicationTokenBase64,
                        requestedCategoryToken: route?.categoryTokenBase64,
                        timeMinutes: timeMinutes,
                        plea: resolvedPlea
                    )
                    await viewModel.reassertBlockingState()
                    isSending = false
                    if didSend {
                        dismiss()
                    } else {
                        sendError = viewModel.error ?? "Couldn't send the request right now."
                    }
                }
            }
            .padding(.horizontal, DSSpacing.screenPadding)
            .padding(.top, 12)
            .padding(.bottom, 12)
        }
        .background(DSColors.background)
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button("Cancel") {
                Task { @MainActor in
                    await viewModel.reassertBlockingState()
                    dismiss()
                }
            }
            .font(.body.weight(.medium))
            .foregroundStyle(DSColors.textPrimary)
        }

        ToolbarItem(placement: .principal) {
            HStack(spacing: 10) {
                Text(targetToolbarTitle)
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(DSColors.textPrimary)

                if let applicationToken {
                    Label(applicationToken)
                        .labelStyle(.iconOnly)
                        .frame(width: 28, height: 28)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                } else if let categoryToken {
                    Label(categoryToken)
                        .labelStyle(.iconOnly)
                        .frame(width: 28, height: 28)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
            }
        }
    }

    private var targetToolbarTitle: String {
        if applicationToken != nil || categoryToken != nil {
            return "Request time for"
        }
        return "Request Time"
    }

    private var hasRequestedTarget: Bool {
        applicationToken != nil || categoryToken != nil
    }

    private var applicationToken: ApplicationToken? {
        guard let base64 = route?.applicationTokenBase64 else { return nil }
        return FamilyActivityUtils.decodeAppTokens(from: [base64]).first
    }

    private var categoryToken: ActivityCategoryToken? {
        guard let base64 = route?.categoryTokenBase64 else { return nil }
        return FamilyActivityUtils.decodeCategoryTokens(from: [base64]).first
    }

    private var resolvedPlea: String {
        let trimmed = plea.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            return "Could you give me \(timeMinutes) more minutes?"
        }
        return trimmed
    }

    private func loadFriends() async {
        isLoadingFriends = true
        friendsLoadError = nil
        do {
            friends = try await factory.profile.friendsServiceProtocol.fetchFriends()
            if selectedFriend == nil {
                selectedFriend = friends.first
            }
        } catch {
            friends = []
            friendsLoadError = "Couldn't load friends. Check your connection."
        }
        isLoadingFriends = false
    }
}

private struct ApproverTile: View {
    let friend: UserSearchResult
    let isSelected: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 8) {
                avatar

                Text(displayName)
                    .font(.subheadline.weight(isSelected ? .semibold : .medium))
                    .foregroundStyle(isSelected ? DSColors.textPrimary : DSColors.textSecondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            .frame(width: 84)
            .padding(.vertical, 4)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(displayName)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    @ViewBuilder
    private var avatar: some View {
        if let avatarURL = friend.profileImageUrl, !avatarURL.isEmpty {
            AvatarView(
                userId: friend.id,
                fallbackURL: avatarURL,
                size: .l,
                border: .single(
                    color: isSelected ? .white : Color.white.opacity(0.16),
                    width: isSelected ? 3 : 1
                ),
                accessibilityLabel: displayName
            )
        } else {
            ZStack {
                Circle()
                    .fill(Color.white.opacity(0.12))

                Text(String(displayName.prefix(1)).uppercased())
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(DSColors.textPrimary)
            }
            .frame(width: AvatarSize.l.rawValue, height: AvatarSize.l.rawValue)
            .overlay {
                Circle()
                    .stroke(
                        isSelected ? Color.white : Color.white.opacity(0.16),
                        lineWidth: isSelected ? 3 : 1
                    )
            }
        }
    }

    private var displayName: String {
        let name = friend.displayName.isEmpty ? friend.username : friend.displayName
        return name.isEmpty ? "Unknown" : name
    }
}

#Preview("Send Unlock Request") {
    let factory = MockAppContainer()
    SendUnlockRequestSheet(
        viewModel: .preview(),
        factory: factory,
        initialFriends: SendUnlockRequestPreviewData.friends
    )
    .environment(DeepLinkManager())
    .environment(factory.avatarStore)
    .environment(factory.imageCache as? ImageCache ?? ImageCache())
    .preferredColorScheme(.dark)
}

private enum SendUnlockRequestPreviewData {
    static let friends: [UserSearchResult] = [
        UserSearchResult(
            id: "1FBC419C-E7EE-4A04-B14E-6D8A9A7DF58C",
            username: "marco",
            displayName: "Marco",
            profileImageUrl: nil,
            isPremium: false
        ),
        UserSearchResult(
            id: "8D4A5AA0-22E2-45CF-9E9E-C16E3E4614A3",
            username: "chicurumbik",
            displayName: "Chicurumbik",
            profileImageUrl: nil,
            isPremium: false
        ),
        UserSearchResult(
            id: "2AFB1525-8F3B-4FD2-B6D3-E7DE2B8D30F4",
            username: "ryan",
            displayName: "Ryan",
            profileImageUrl: nil,
            isPremium: false
        )
    ]
}

private struct ReturnDismissTextView: UIViewRepresentable {
    @Binding var text: String

    func makeCoordinator() -> Coordinator {
        Coordinator(text: $text)
    }

    func makeUIView(context: Context) -> UITextView {
        let textView = UITextView()
        textView.delegate = context.coordinator
        textView.backgroundColor = .clear
        textView.textColor = .white
        textView.font = UIFont.preferredFont(forTextStyle: .body)
        textView.returnKeyType = .done
        textView.enablesReturnKeyAutomatically = false
        textView.textContainerInset = .zero
        textView.textContainer.lineFragmentPadding = 0
        textView.keyboardDismissMode = .interactive
        textView.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return textView
    }

    func updateUIView(_ uiView: UITextView, context: Context) {
        if uiView.text != text {
            uiView.text = text
        }
    }

    final class Coordinator: NSObject, UITextViewDelegate {
        @Binding private var text: String

        init(text: Binding<String>) {
            _text = text
        }

        func textViewDidChange(_ textView: UITextView) {
            text = textView.text
        }

        func textView(
            _ textView: UITextView,
            shouldChangeTextIn range: NSRange,
            replacementText replacement: String
        ) -> Bool {
            if replacement == "\n" {
                textView.resignFirstResponder()
                return false
            }
            return true
        }
    }
}
