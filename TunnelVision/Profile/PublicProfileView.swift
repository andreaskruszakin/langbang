import SwiftUI

/// Public profile screen (read-only) that mirrors `ProfileView` layout/components
struct PublicProfileView: View {
    let userId: UUID
    @StateObject private var vm: PublicProfileViewModel
    
    /// Route for presenting habit creation sheet when copying a habit
    @State private var copyHabitRoute: HabitCopyRoute?
    @State private var isLoadingCopy = false
    @State private var showPaywall = false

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
                            isNameLoaded: vm.isNameLoaded,
                            isPremium: vm.isPremium
                        )

                        ProfileStatsStrip(streakDays: vm.streakDays, habitsDone: vm.habitsDone)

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
            .sheet(item: $copyHabitRoute) { route in
                NavigationStack {
                    HabitCreationView(viewModel: route.viewModel, autoFocusName: false)
                }
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
            }
            .fullScreenCover(isPresented: $showPaywall) {
                PaywallView(context: .habitLimit)
            }
        }
    }
    
    /// Loads habit data and presents the creation view for copying (with paywall check)
    private func copyHabit(_ item: PublicProfileViewModel.SetupItem) {
        guard !isLoadingCopy else { return }
        isLoadingCopy = true
        
        Task {
            // Check habit limit before allowing copy
            let habitCount = await SubscriptionManager.shared.fetchHabitCount()
            
            guard SubscriptionManager.shared.canCreateHabit(currentCount: habitCount) else {
                await MainActor.run {
                    isLoadingCopy = false
                    showPaywall = true
                }
                return
            }
            
            do {
                let draft = try await vm.loadHabitForCopy(habitId: item.id)
                let viewModel = HabitCreationViewModel(initial: draft)
                await MainActor.run {
                copyHabitRoute = HabitCopyRoute(viewModel: viewModel)
                }
            } catch {
                #if DEBUG
                print("❌ [PublicProfileView] Failed to load habit for copy: \(error.localizedDescription)")
                #endif
            }
            await MainActor.run {
            isLoadingCopy = false
            }
        }
    }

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
                                    subtitle: item.subtitle,
                                    onAdd: {
                                        copyHabit(item)
                                    }
                                )
                            }
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Route for Habit Copy Sheet

/// Route for presenting habit creation when copying from another user
struct HabitCopyRoute: Identifiable {
    let id = UUID()
    let viewModel: HabitCreationViewModel
}

#Preview {
    ZStack { Color.black.ignoresSafeArea(); PublicProfileView(userId: UUID()) }
        .preferredColorScheme(.dark)
}


