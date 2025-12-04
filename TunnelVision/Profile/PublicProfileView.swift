import SwiftUI

/// Public profile screen (read-only) that mirrors `ProfileView` layout/components
struct PublicProfileView: View {
    let userId: UUID
    @StateObject private var vm: PublicProfileViewModel
    // TEMPORARILY DISABLED: Post-related navigation
    // @State private var selectedTab: Segment = .posts
    // @State private var activeCommentsRoute: CommentsSheetRoute?

    init(userId: UUID, prefill: PublicProfilePrefill? = nil) {
        self.userId = userId
        _vm = StateObject(wrappedValue: PublicProfileViewModel(userId: userId, prefill: prefill))
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        ProfileHeaderView(
                            userId: userId.uuidString,
                            displayName: vm.displayName.isEmpty ? vm.username : vm.displayName,
                            username: vm.username,
                            avatarURL: vm.avatarURL,
                            isNameLoaded: vm.isNameLoaded
                        )

                        ProfileStatsStrip(streakDays: vm.streakDays, habitsDone: vm.habitsDone)

                        // TEMPORARILY DISABLED: Posts/Setup picker and PostsGrid
                        // Picker("Section", selection: $selectedTab) {
                        //     Text("Posts").tag(Segment.posts)
                        //     Text("Setup").tag(Segment.setup)
                        // }
                        // .pickerStyle(.segmented)

                        // Group {
                        //     switch selectedTab {
                        //     case .posts:
                        //         PostsGrid(
                        //             posts: vm.posts,
                        //             isOwner: false, // PublicProfileView shows other users' posts
                        //             onTapPost: { post in
                        //                 let entry = vm.makeEntry(for: post)
                        //                 activeCommentsRoute = CommentsSheetRoute(entry: entry)
                        //             }
                        //         )
                        //         .padding(.top, 4)
                        //     case .setup:
                        //         setupContent
                        //             .padding(.top, 12)
                        //     }
                        // }
                        
                        // Show setup content or placeholder based on privacy setting
                        if vm.showHabitsOnPublicProfile {
                            setupContent
                                .padding(.top, 12)
                        } else {
                            habitPrivacyPlaceholder
                                .padding(.top, 12)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 24)
                }
            }
            .task(id: userId) { await vm.load(userId: userId, force: true) }
            .preferredColorScheme(.dark)
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            // TEMPORARILY DISABLED: Post comments navigation
            // .fullScreenCover(item: $activeCommentsRoute) { route in
            //     NavigationStack {
            //         PostCommentsView(
            //             source: .feedEntry(route.entry)
            //         )
            //         .environmentObject(SupabaseManager.shared)
            //         .navigationBarBackButtonHidden(true)
            //     }
            // }
        }
    }

    // TEMPORARILY DISABLED: Segment enum (kept for future re-enable)
    //     // TEMPORARILY DISABLED: Segment enum (kept for future re-enable)
    // private enum Segment { case posts, setup }

    @ViewBuilder
    private var habitPrivacyPlaceholder: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Habit stacks are private")
                .font(.system(size: 20, weight: .semibold))
                .foregroundColor(.white)
            Text("This user has chosen to keep their habit stacks private.")
                .font(.system(size: 15, weight: .regular))
                .foregroundColor(.gray)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var setupContent: some View {
        if vm.setupGroups.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text("No habit stacks shared yet")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundColor(.white)
                Text("This creator hasn’t published their daily systems.")
                    .font(.system(size: 15, weight: .regular))
                    .foregroundColor(.gray)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            VStack(alignment: .leading, spacing: 16) {
                ForEach(vm.setupGroups) { group in
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 8) {
                            if let emoji = group.emoji, !emoji.isEmpty {
                                Text(emoji)
                            }
                            Text(group.title)
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundColor(.white)
                        }

                        VStack(spacing: 12) {
                            ForEach(group.items) { item in
                                HabitSetupCard(
                                    emoji: item.emoji,
                                    title: item.title,
                                    subtitle: item.subtitle
                                )
                            }
                        }
                    }
                }
            }
        }
    }
}

#Preview {
    ZStack { Color.black.ignoresSafeArea(); PublicProfileView(userId: UUID()) }
        .preferredColorScheme(.dark)
}


