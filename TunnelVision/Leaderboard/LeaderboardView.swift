import SwiftUI

struct LeaderboardView: View {
    @StateObject private var vm: LeaderboardViewModel

    // Default initializer uses Supabase-backed service
    init() {
        let supa = SupabaseManager.shared
        let svc = SupabaseLeaderboardService(client: supa.client) { supa.currentUser?.id }
        _vm = StateObject(wrappedValue: LeaderboardViewModel(service: svc))
    }

    // Testability/DI initializer for previews and unit tests
    init(service: LeaderboardServiceProtocol) {
        _vm = StateObject(wrappedValue: LeaderboardViewModel(service: service))
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                ScrollView {
                    VStack(spacing: 16) {
                        OrbitHeaderView(
                            centerAvatar: vm.entries.first?.avatarURL,
                            orbiting: Array(vm.entries.dropFirst().prefix(5)).map { .init(url: $0.avatarURL) },
                            friendsCount: vm.entries.count,
                            title: "The Tight Crew",
                            subtitle: "See your friends' results"
                        )

                        LeaderboardSegmentControl(metric: vm.metric) { vm.metric = $0 }

                        if vm.isLoading {
                            ProgressView().padding(.top, 24)
                        } else if vm.entries.isEmpty {
                            VStack(spacing: 12) {
                                Text("No friends yet").foregroundStyle(.secondary)
                                navigationCTA
                            }
                            .padding(.vertical, 40)
                        } else {
                            LazyVStack(spacing: 0) {
                                ForEach(vm.entries) { entry in
                                    LeaderboardRowView(
                                        entry: entry,
                                        metric: vm.metric,
                                        isCurrentUser: isCurrentUser(entry)
                                    )
                                    .padding(.horizontal, 16)
                                }
                            }
                            .padding(.bottom, 8)

                            // CTA at the very bottom of the scrollable content (not pinned)
                            navigationCTA
                                .padding(.horizontal, 16)
                                .padding(.top, 16)
                        }
                    }
                    .padding(.horizontal, 16)
                }
            }
            .navigationTitle("Leaderboard")
            .toolbarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink(destination: AddFriendsView()) {
                        HStack(spacing: 6) {
                            Image(systemName: "plus")
                            Text("Add Friends   ")
                        }
                        .font(.footnote)
                        .fontWeight(.medium)
                    }
                }
            }
        }
        .task { await vm.load() }
    }

    @ViewBuilder
    private var navigationCTA: some View {
        LeaderboardCTAButton(title: "See New Friends") {}
    }

    // MARK: - Helpers
    private func isCurrentUser(_ entry: LeaderboardEntry) -> Bool {
        if let me = SupabaseManager.shared.userProfile?.username {
            return entry.username.lowercased() == me.lowercased()
        }
        return false
    }
}

#Preview { LeaderboardView().preferredColorScheme(.dark) }


