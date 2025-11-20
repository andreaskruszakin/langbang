import SwiftUI

/// Public profile screen (read-only) that mirrors `ProfileView` layout/components
struct PublicProfileView: View {
    let userId: UUID
    @StateObject private var vm: PublicProfileViewModel
    @State private var selectedTab: Segment = .posts
    @State private var activeCommentsRoute: CommentsSheetRoute?

    init(userId: UUID) {
        self.userId = userId
        _vm = StateObject(wrappedValue: PublicProfileViewModel(userId: userId))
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

                        Picker("Section", selection: $selectedTab) {
                            Text("Posts").tag(Segment.posts)
                            Text("Setup").tag(Segment.setup)
                        }
                        .pickerStyle(.segmented)

                        Group {
                            switch selectedTab {
                            case .posts:
                                PostsGrid(posts: vm.posts) { post in
                                    let entry = vm.makeEntry(for: post)
                                    activeCommentsRoute = CommentsSheetRoute(entry: entry)
                                }
                                .padding(.top, 4)
                            case .setup:
                                VStack(alignment: .leading, spacing: 16) {
                                    ForEach(vm.setupGroups) { group in
                                        VStack(alignment: .leading, spacing: 12) {
                                            HStack(spacing: 8) {
                                                Text(group.title)
                                                    .font(.system(size: 18, weight: .semibold))
                                                    .foregroundStyle(.primary)
                                                if let e = group.emoji, !e.isEmpty { Text(e) }

                                            }
                                            ForEach(group.items) { item in
                                                HabitSetupCard(emoji: item.emoji, title: item.title, subtitle: item.subtitle) {
                                                    // TODO: hook into create-or-follow habit flow
                                                }
                                            }
                                        }
                                    }
                                }
                                .padding(.top, 8)
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 24)
                }
            }
            .onAppear { vm.onAppear() }
            .refreshable { vm.refresh() }
            .preferredColorScheme(.dark)
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .fullScreenCover(item: $activeCommentsRoute) { route in
                NavigationStack {
                    PostCommentsView(
                        source: .feedEntry(route.entry)
                    )
                    .environmentObject(SupabaseManager.shared)
                    .navigationBarBackButtonHidden(true)
                }
            }
        }
    }

    private enum Segment { case posts, setup }
}

#Preview {
    ZStack { Color.black.ignoresSafeArea(); PublicProfileView(userId: UUID()) }
        .preferredColorScheme(.dark)
}


