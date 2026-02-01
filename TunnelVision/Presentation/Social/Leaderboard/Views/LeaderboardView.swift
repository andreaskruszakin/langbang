import SwiftUI

struct LeaderboardView: View {
    private let dependencies: AppContainer
    @State private var vm: LeaderboardViewModel
    @State private var showFriends: Bool = false
    @Environment(ProfileRoutingManager.self) private var profileRouter
    @Environment(AuthStore.self) private var authStore

    @MainActor
    init(dependencies: AppContainer) {
        self.dependencies = dependencies
        _vm = State(initialValue: LeaderboardViewModel(
            service: dependencies.leaderboardService,
            authStore: dependencies.authStore,
            avatarStore: dependencies.avatarStore
        ))
    }

    // Testability/DI initializer for previews and unit tests
    @MainActor
    init(service: LeaderboardServiceProtocol, dependencies: AppContainer) {
        self.dependencies = dependencies
        _vm = State(initialValue: LeaderboardViewModel(
            service: service,
            authStore: dependencies.authStore,
            avatarStore: dependencies.avatarStore
        ))
    }

    /// Current user's avatar for the center of the orbit
    private var currentUserAvatar: OrbitHeaderView.OrbitAvatar? {
        guard let currentUserId = authStore.currentUser?.id else { return nil }
        
        // Try to find current user in entries
        if let entry = vm.entries.first(where: { $0.id == currentUserId }) {
            return OrbitHeaderView.OrbitAvatar(
                userId: entry.id.uuidString,
                fallbackURL: entry.avatarURL?.absoluteString
            )
        }
        
        // Fallback to profile data if not in entries
        if let profile = authStore.userProfile {
            return OrbitHeaderView.OrbitAvatar(
                userId: currentUserId.uuidString,
                fallbackURL: profile.profileImageUrl
            )
        }
        
        return nil
    }
    
    /// Friends (excluding current user) for orbiting avatars
    private var orbitingAvatars: [OrbitHeaderView.OrbitAvatar] {
        let currentUserId = authStore.currentUser?.id
        return vm.entries
            .filter { $0.id != currentUserId }
            .prefix(5)
            .map { entry in
                OrbitHeaderView.OrbitAvatar(
                    userId: entry.id.uuidString,
                    fallbackURL: entry.avatarURL?.absoluteString
                )
            }
    }
    
    /// Dynamic subtitle based on selected metric
    private var headerSubtitle: String {
        switch vm.metric {
        case .streaks:
            return "See your friends' streaks"
        case .habitsDone:
            let totalHabits = vm.entries.reduce(0) { $0 + $1.habitsDone }
            return "\(totalHabits) habits this week. Resets \(nextMondayString)"
        }
    }
    
    /// Formatted string for next Monday reset (e.g., "Mon at midnight")
    private var nextMondayString: String {
        var cal = Calendar(identifier: .iso8601)
        cal.firstWeekday = 2 // Monday
        
        let today = Date()
        guard let weekInterval = cal.dateInterval(of: .weekOfYear, for: today),
              let nextMonday = cal.date(byAdding: .day, value: 7, to: weekInterval.start) else {
            return "Monday"
        }
        
        // Check if next Monday is tomorrow
        if cal.isDateInTomorrow(nextMonday) {
            return "tomorrow"
        }
        
        return nextMonday.toWeekdayString()
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                ScrollView {
                    VStack(spacing: 16) {
                        OrbitHeaderView(
                            centerAvatar: currentUserAvatar,
                            orbiting: orbitingAvatars,
                            friendsCount: max(0, vm.entries.count - 1),
                            title: "The Tight Crew",
                            subtitle: headerSubtitle,
                            animationTrigger: vm.metric.hashValue, // Pass the state that changes
                            onAvatarTap: { avatar in
                                if let entry = vm.entries.first(where: { $0.id.uuidString.lowercased() == avatar.userId.lowercased() }) {
                                    profileRouter.presentProfile(
                                        userId: entry.id,
                                        prefill: PublicProfilePrefill(
                                            username: entry.username,
                                            displayName: entry.username,
                                            avatarURL: entry.avatarURL?.absoluteString ?? avatar.fallbackURL
                                        )
                                    )
                                } else {
                                    profileRouter.presentProfile(
                                        userIdString: avatar.userId,
                                        prefill: PublicProfilePrefill(username: nil, displayName: nil, avatarURL: avatar.fallbackURL)
                                    )
                                }
                            }
                        )

                        Picker("Metric", selection: $vm.metric) {
                            ForEach(LeaderboardMetric.allCases, id: \.self) { metric in
                                Text(metric.title)
                                    .tag(metric)
                            }
                        }
                        .labelsHidden()
                        .pickerStyle(.segmented)

                        if vm.isStale {
                            HStack(spacing: 6) {
                                Image(systemName: "clock.arrow.circlepath")
                                Text("Stale data")
                            }
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .overlay(
                                Capsule()
                                    .stroke(Color.white.opacity(0.2), lineWidth: 1)
                            )
                        }

                        if vm.isLoading {
                            LoadingView()
                                .padding(.top, 24)
                        } else if vm.entries.isEmpty {
                            VStack(spacing: 12) {
                                EmptyStateView.friends()
                                navigationCTA
                            }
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
                    Button {
                        showFriends = true
                    } label: {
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
        .sheet(isPresented: $showFriends) {
            FriendsView(dependencies: dependencies)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
        .task(id: vm.metric) { await vm.load() }
    }

    @ViewBuilder
    private var navigationCTA: some View {
        ActionButton(
            title: "See New Friends",
            icon: "person.crop.circle.badge.plus",
            style: .primary
        ) {
            showFriends = true
        }
    }

    // MARK: - Helpers
    private func isCurrentUser(_ entry: LeaderboardEntry) -> Bool {
        if let me = authStore.userProfile?.username {
            return entry.username.lowercased() == me.lowercased()
        }
        return false
    }
}

@MainActor
private func makeLeaderboardPreviewDependencies() -> AppContainer {
    AppContainer()
}

#Preview {
    let deps = makeLeaderboardPreviewDependencies()
    return LeaderboardView(dependencies: deps)
        .environment(ProfileRoutingManager())
        .preferredColorScheme(.dark)
        .withAppContainer(deps)
}
