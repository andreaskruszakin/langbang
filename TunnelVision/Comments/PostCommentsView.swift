import SwiftUI

/// New comments screen (MVVM) with toolbar, post header, likes row, comments list and floating composer
struct PostCommentsView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var vm: CommentsViewModel
    @State private var composerText: String = ""
    @EnvironmentObject private var profileRouter: ProfileRoutingManager

    init(source: CommentsViewModel.Source) {
        _vm = StateObject(wrappedValue: CommentsViewModel(source: source))
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    PostHeaderHost(
                        entry: vm.postHeader,
                        onShare: share,
                        onProfileTap: { user in
                            profileRouter.presentProfile(
                                userId: user.id,
                                prefill: PublicProfilePrefill(
                                    username: user.username,
                                    displayName: user.displayName,
                                    avatarURL: user.avatarURL
                                )
                            )
                        }
                    )

                    divider

                    LikeRow(
                        users: vm.likes,
                        count: vm.likeCount,
                        onProfileTap: { profileRouter.presentProfile(userId: $0) }
                    )

                    divider

                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 6) {
                            Text("Comments").font(.system(.title2, weight: .semibold))
                            Text("\(vm.comments.count)").font(.system(.subheadline, weight: .semibold)).foregroundStyle(.secondary)
                        }
                        CommentsList(
                            comments: vm.comments,
                            currentUserId: SupabaseManager.shared.currentUser?.id,
                            onLoadMore: vm.loadMore,
                            onDelete: { id in vm.delete(commentId: id) },
                            onProfileTap: { profileRouter.presentProfile(userId: $0) }
                        )
                    }
                    .padding(.horizontal, 16)
                }
                .padding(.top, 8)
                .padding(.bottom, 120)
            }

            CommentComposer(
                text: $composerText,
                onSend: vm.send(text:),
                onMentionQuery: vm.searchMentions(query:),
                mentionResults: vm.mentionResults
            )
        }
        .background(Color.black.ignoresSafeArea())
        .toolbarTitleDisplayMode(.inline)
        .toolbar { toolbarContent }
        .onAppear { vm.onAppear() }
        .onDisappear { vm.onDisappear() }
        .navigationBarTitle("Comments")
        .navigationBarBackButtonHidden(true)
        .preferredColorScheme(.dark)
    }

    // MARK: - Divider
    private var divider: some View {
        ZStack {}
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: 1.0, alignment: .top)
            .background(.quaternary)
            .contentShape(Rectangle())
            .opacity(1.0)
            .clipShape(RoundedRectangle(cornerRadius: 0.0, style: .circular))
            .clipped()
            .scaleEffect(1.0)
            .padding(.top, 32.0)
    }

    @MainActor
    private func share() {
        guard let url = vm.minimalShareURLs.back else { return }
        let activity = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        guard let controller = KeyWindowProvider.keyWindow()?.rootViewController else { return }
        controller.present(activity, animated: true)
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button { dismiss() } label: { Image(systemName: "chevron.left") }
        }
        ToolbarItem(placement: .principal) { Text("Comments").font(.headline) }
        ToolbarItemGroup(placement: .topBarTrailing) {
            Button(action: share) { Image(systemName: "square.and.arrow.up") }
            Menu {
                Button(role: .destructive) { /* report */ } label: { Label("Report", systemImage: "flag") }
            } label: { Image(systemName: "ellipsis") }
        }
    }
}

#Preview {
    NavigationStack {
        PostCommentsView(source: .postId(UUID()))
            .environmentObject(ProfileRoutingManager())
    }
    .preferredColorScheme(.dark)
}
