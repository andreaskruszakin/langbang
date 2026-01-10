import SwiftUI

struct LeaderboardView: View {
    @StateObject private var vm: LeaderboardViewModel
    @State private var showFriends: Bool = false
    @EnvironmentObject private var profileRouter: ProfileRoutingManager

    // Default initializer uses Supabase-backed service
    init() {
        let svc = SupabaseLeaderboardService(
            socialRepository: SupabaseManager.shared.repositoryRegistry.socialRepository,
            profileRepository: SupabaseManager.shared.repositoryRegistry.profileRepository,
            habitRepository: SupabaseManager.shared.repositoryRegistry.habitRepository,
            getCurrentUserId: { SupabaseManager.shared.currentUser?.id }
        )
        _vm = StateObject(wrappedValue: LeaderboardViewModel(service: svc))
    }

    // Testability/DI initializer for previews and unit tests
    init(service: LeaderboardServiceProtocol) {
        _vm = StateObject(wrappedValue: LeaderboardViewModel(service: service))
    }

    /// Current user's avatar for the center of the orbit
    private var currentUserAvatar: OrbitHeaderView.OrbitAvatar? {
        guard let currentUserId = SupabaseManager.shared.currentUser?.id else { return nil }
        
        // Try to find current user in entries
        if let entry = vm.entries.first(where: { $0.id == currentUserId }) {
            return OrbitHeaderView.OrbitAvatar(
                userId: entry.id.uuidString,
                fallbackURL: entry.avatarURL?.absoluteString
            )
        }
        
        // Fallback to profile data if not in entries
        if let profile = SupabaseManager.shared.userProfile {
            return OrbitHeaderView.OrbitAvatar(
                userId: currentUserId.uuidString,
                fallbackURL: profile.profileImageUrl
            )
        }
        
        return nil
    }
    
    /// Friends (excluding current user) for orbiting avatars
    private var orbitingAvatars: [OrbitHeaderView.OrbitAvatar] {
        let currentUserId = SupabaseManager.shared.currentUser?.id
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
        
        let formatter = DateFormatter()
        formatter.dateFormat = "EEE" // Short day name
        return formatter.string(from: nextMonday)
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
            FriendsView()
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
        .task { await vm.load() }
    }

    @ViewBuilder
    private var navigationCTA: some View {
        LeaderboardCTAButton(title: "See New Friends") {
            showFriends = true
        }
    }

    // MARK: - Helpers
    private func isCurrentUser(_ entry: LeaderboardEntry) -> Bool {
        if let me = SupabaseManager.shared.userProfile?.username {
            return entry.username.lowercased() == me.lowercased()
        }
        return false
    }
}

#Preview {
    LeaderboardView()
        .environmentObject(ProfileRoutingManager())
        .preferredColorScheme(.dark)
}
