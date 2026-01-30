import SwiftUI

/// Public profile screen (read-only) that mirrors `ProfileView` layout/components
struct PublicProfileView: View {
    let userId: UUID
    @State private var vm: PublicProfileViewModel
    @Environment(\.dismiss) private var dismiss
    private let dependencies: AppDependencies
    
    /// Route for presenting habit creation sheet when copying a habit
    @State private var copyHabitRoute: HabitCopyRoute?
    @State private var isLoadingCopy = false
    @State private var showPaywall = false
    
    // MARK: - Moderation States
    @State private var showRemoveFriendConfirm = false
    @State private var showBlockConfirm = false
    @State private var showReportSheet = false
    @State private var isPerformingAction = false

    init(userId: UUID, prefill: PublicProfilePrefill? = nil, dependencies: AppDependencies) {
        self.userId = userId
        self.dependencies = dependencies
        _vm = State(initialValue: PublicProfileViewModel(
            userId: userId,
            dependencies: dependencies,
            prefill: prefill
        ))
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()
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

                        ProfileStatsStrip(streakDays: vm.streakDays, habitsDone: vm.habitsDone, dependencies: dependencies)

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
            .task(id: userId) {
                await vm.load(userId: userId, force: true)
                await vm.checkFriendshipStatus()
            }
            .preferredColorScheme(.dark)
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button(role: .destructive) {
                            showBlockConfirm = true
                        } label: {
                            Label("Block User", systemImage: "hand.raised.fill")
                        }
                        
                        Button(role: .destructive) {
                            showReportSheet = true
                        } label: {
                            Label("Report User", systemImage: "exclamationmark.triangle.fill")
                        }
                    } label: {
                        Image(systemName: "ellipsis")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 32, height: 32)
                    }
                }
            }
            .sheet(item: $copyHabitRoute) { route in
                NavigationStack {
                    HabitCreationView(viewModel: route.viewModel, dependencies: dependencies, autoFocusName: false)
                }
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
            }
            .fullScreenCover(isPresented: $showPaywall) {
                PaywallView(context: .habitLimit, dependencies: dependencies)
            }
            // MARK: - Confirmation Dialogs
            .confirmationDialog("Remove Friend", isPresented: $showRemoveFriendConfirm, titleVisibility: .visible) {
                Button("Remove Friend", role: .destructive) {
                    performRemoveFriend()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Are you sure you want to remove \(vm.displayName.isEmpty ? vm.username : vm.displayName) from your friends?")
            }
            .confirmationDialog("Block User", isPresented: $showBlockConfirm, titleVisibility: .visible) {
                Button("Block", role: .destructive) {
                    performBlockUser()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Blocking this user will remove them from your friends and prevent them from seeing your profile or sending you friend requests.")
            }
            .sheet(isPresented: $showReportSheet) {
                ReportUserSheet(
                    username: vm.username,
                    onReport: { reason, details in
                        performReportUser(reason: reason, details: details)
                    }
                )
                .presentationDetents([.medium])
                .presentationDragIndicator(.visible)
            }
        }
    }
    
    // MARK: - Moderation Actions
    
    private func performRemoveFriend() {
        guard !isPerformingAction else { return }
        isPerformingAction = true
        
        Task {
            do {
                try await vm.removeFriend()
            } catch {
                #if DEBUG
                print("❌ [PublicProfileView] Failed to remove friend: \(error)")
                #endif
            }
            await MainActor.run {
                isPerformingAction = false
            }
        }
    }
    
    private func performBlockUser() {
        guard !isPerformingAction else { return }
        isPerformingAction = true
        
        Task {
            do {
                try await vm.blockUser()
                await MainActor.run {
                    dismiss() // Leave the profile after blocking
                }
            } catch {
                #if DEBUG
                print("❌ [PublicProfileView] Failed to block user: \(error)")
                #endif
            }
            await MainActor.run {
                isPerformingAction = false
            }
        }
    }
    
    private func performReportUser(reason: String, details: String?) {
        guard !isPerformingAction else { return }
        isPerformingAction = true
        
        Task {
            do {
                try await vm.reportUser(reason: reason, details: details)
            } catch {
                #if DEBUG
                print("❌ [PublicProfileView] Failed to report user: \(error)")
                #endif
            }
            await MainActor.run {
                isPerformingAction = false
                showReportSheet = false
            }
        }
    }
    
    /// Loads habit data and presents the creation view for copying (with paywall check)
    private func copyHabit(_ item: ProfileSetupItem) {
        guard !isLoadingCopy else { return }
        isLoadingCopy = true
        
        Task {
            // Check habit limit before allowing copy
            let habitCount = await dependencies.subscriptionManager.fetchHabitCount()
            
            guard dependencies.subscriptionManager.canCreateHabit(currentCount: habitCount) else {
                await MainActor.run {
                    isLoadingCopy = false
                    showPaywall = true
                }
                return
            }
            
            do {
                let draft = try await vm.loadHabitForCopy(habitId: item.id)
                let viewModel = HabitCreationViewModel(habitFacade: dependencies.habitFacade, initial: draft)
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
                .foregroundStyle(.white)
            Text("This user has chosen to keep their habit stacks private.")
                .font(.system(size: 15, weight: .regular))
                .foregroundStyle(.gray)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var setupContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            // "Their Setup" header
            Text("Their Setup")
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(.white)
            
            if vm.setupGroups.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("No habit stacks shared yet")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(.white)
                    Text("This creator hasn't published their daily systems.")
                        .font(.system(size: 14, weight: .regular))
                        .foregroundStyle(.gray)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                ForEach(vm.setupGroups) { group in
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 8) {
                            if let emoji = group.emoji, !emoji.isEmpty {
                                Text(emoji)
                            }
                            Text(group.title)
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(.white)
                        }

                        VStack(spacing: 12) {
                            ForEach(group.items) { item in
                                ActionCard(
                                    emoji: item.emoji,
                                    title: item.title,
                                    subtitle: item.subtitle,
                                    actionTitle: "Add",
                                    action: {
                                        copyHabit(item)
                                    }
                                )
                            }
                        }
                    }
                }
            }
            
            // Remove Friend button (only show if they are friends)
            if vm.isFriend {
                Button {
                    showRemoveFriendConfirm = true
                } label: {
                    Text("Remove friend")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(.red)
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 16)
            }
        }
    }
}

// MARK: - Report User Sheet

struct ReportUserSheet: View {
    let username: String
    let onReport: (String, String?) -> Void
    @Environment(\.dismiss) private var dismiss
    
    @State private var selectedReason: String = ""
    @State private var additionalDetails: String = ""
    
    private let reportReasons = [
        "Spam or fake account",
        "Harassment or bullying",
        "Inappropriate content",
        "Impersonation",
        "Other"
    ]
    
    var body: some View {
        NavigationStack {
            ZStack {
                DSColors.surfaceSecondary.ignoresSafeArea()
                
                VStack(alignment: .leading, spacing: 20) {
                    Text("Why are you reporting @\(username)?")
                        .font(.headline)
                        .foregroundStyle(.white)
                    
                    VStack(spacing: 12) {
                        ForEach(reportReasons, id: \.self) { reason in
                            Button {
                                selectedReason = reason
                            } label: {
                                HStack {
                                    Text(reason)
                                        .foregroundStyle(.white)
                                    Spacer()
                                    if selectedReason == reason {
                                        Image(systemName: "checkmark")
                                            .foregroundStyle(.blue)
                                    }
                                }
                                .padding()
                                .background(Color.white.opacity(0.08))
                                .clipShape(.rect(cornerRadius: 12))
                            }
                        }
                    }
                    
                    if !selectedReason.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Additional details (optional)")
                                .font(.subheadline)
                                .foregroundStyle(.gray)
                            
                            TextField("Tell us more...", text: $additionalDetails, axis: .vertical)
                                .textFieldStyle(.plain)
                                .padding()
                                .background(Color.white.opacity(0.08))
                                .clipShape(.rect(cornerRadius: 12))
                                .lineLimit(3...5)
                        }
                    }
                    
                    Spacer()
                    
                    Button {
                        onReport(selectedReason, additionalDetails.isEmpty ? nil : additionalDetails)
                    } label: {
                        Text("Submit Report")
                            .font(.headline)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(selectedReason.isEmpty ? Color.gray : Color.red)
                            .clipShape(.rect(cornerRadius: 12))
                    }
                    .disabled(selectedReason.isEmpty)
                }
                .padding()
            }
            .navigationTitle("Report User")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                    .foregroundStyle(.gray)
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}

// MARK: - Route for Habit Copy Sheet

/// Route for presenting habit creation when copying from another user
struct HabitCopyRoute: Identifiable {
    let id = UUID()
    let viewModel: HabitCreationViewModel
}

#Preview {
    let deps = AppDependencies()
    return ZStack { AppBackground(); PublicProfileView(userId: UUID(), dependencies: deps) }
        .preferredColorScheme(.dark)
        .withAppDependencies(deps)
}
