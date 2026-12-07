import SwiftUI

struct LeaderboardView: View {
    private let factory: PresentationDependencyFactory
    @State private var vm: LeaderboardViewModel
    @State private var showFriends: Bool = false
    @State private var showFriendInviteSheet: Bool = false
    @State private var hasEvaluatedFriendInviteForCurrentAppearance = false
    @State private var prefilledReferralCode: String?
    @Environment(ProfileRoutingManager.self) private var profileRouter
    @Environment(DeepLinkManager.self) private var deepLinkManager

    @MainActor
    init(factory: PresentationDependencyFactory) {
        self.factory = factory
        _vm = State(initialValue: factory.profile.makeLeaderboardViewModel())
    }

    /// Current user's avatar for the center of the orbit
    private var currentUserAvatar: OrbitHeaderView.OrbitAvatar? {
        guard let info = vm.currentUserAvatar else { return nil }
        return OrbitHeaderView.OrbitAvatar(
            userId: info.id,
            fallbackURL: info.url,
            name: username(for: info.id)
        )
    }
    
    /// Friends (excluding current user) for orbiting avatars
    private var orbitingAvatars: [OrbitHeaderView.OrbitAvatar] {
        vm.orbitingAvatars.map { info in
            OrbitHeaderView.OrbitAvatar(
                userId: info.id,
                fallbackURL: info.url,
                name: username(for: info.id)
            )
        }
    }

    private func username(for userId: String) -> String? {
        vm.entries.first { $0.id.uuidString.lowercased() == userId.lowercased() }?.username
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
        
        let today = Date.now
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
                        .animation(.snappy, value: vm.metric)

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
                            // A new metric reorders the same friends; they slide to their ranks.
                            .animation(.smooth, value: vm.entries.map(\.id))
                            .padding(.bottom, 8)

                            navigationCTA
                                .padding(.horizontal, 16)
                                .padding(.top, 16)
                        }
                    }
                    .padding(.horizontal, 16)
                }
                .refreshable {
                    await vm.load()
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
        .sheet(isPresented: $showFriends, onDismiss: {
            prefilledReferralCode = nil
            deepLinkManager.clearFriendInviteRoute()
        }) {
            FriendsView(factory: factory, initialReferralCode: prefilledReferralCode)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showFriendInviteSheet) {
            AuthFriendInviteView(factory: factory)
            .presentationDetents([.fraction(0.8)])
            .presentationDragIndicator(.visible)
        }
        .onAppear {
            hasEvaluatedFriendInviteForCurrentAppearance = false
        }
        .onDisappear {
            hasEvaluatedFriendInviteForCurrentAppearance = false
        }
        .onChange(of: deepLinkManager.activeFriendInviteRoute, initial: true) { _, route in
            guard let route else { return }
            prefilledReferralCode = route.referralCode
            showFriends = true
        }
        .task(id: vm.metric) {
            await vm.load()
            presentFriendInviteIfNeeded()
        }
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
        vm.isCurrentUser(entry)
    }

    private func presentFriendInviteIfNeeded() {
        guard !hasEvaluatedFriendInviteForCurrentAppearance else { return }
        hasEvaluatedFriendInviteForCurrentAppearance = true

        guard vm.errorMessage == nil else { return }
        guard deepLinkManager.activeFriendInviteRoute == nil else { return }
        guard !showFriends else { return }
        guard vm.orbitingAvatars.isEmpty else { return }

        showFriendInviteSheet = true
    }
}

@MainActor
private func makeLeaderboardPreviewDependencies() -> AppContainerProtocol {
    MockAppContainer()
}

#Preview {
    let deps = makeLeaderboardPreviewDependencies()
    LeaderboardView(factory: deps)
        .environment(ProfileRoutingManager())
        .preferredColorScheme(.dark)
        .withAppContainer(deps)
}
