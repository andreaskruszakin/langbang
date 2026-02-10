import SwiftUI
import SuperwallKit

private enum ProfileContentTab: String, CaseIterable, Identifiable {
    case habits = "Habits"
    case insights = "Insights"

    var id: String { rawValue }
}

struct ProfileView: View {
    private let factory: PresentationDependencyFactory
    @State private var vm: ProfileViewModel
    @State private var showFriends = false
    @State private var showSettings = false
    @State private var editRoute: HabitEditRoute?
    @State private var deleteConfirmItem: ProfileSetupItem?
    @State private var isDeleting = false
    @State private var showEditDeleteConfirm = false  // For delete from edit sheet
    @State private var selectedTab: ProfileContentTab = .habits
    @State private var showReferral = false
    
    // MARK: - Paywall Navigation
    @State private var showFreePlanSheet = false
    @State private var showPaywall = false
    
    init(factory: PresentationDependencyFactory) {
        self.factory = factory
        _vm = State(initialValue: factory.profile.makeProfileViewModel())
    }

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("")
                .navigationBarTitleDisplayMode(.inline)
                .toolbarBackground(.visible, for: .navigationBar)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button { showFriends = true } label: {
                            Image(systemName: "person.2.fill")
                                .symbolRenderingMode(.hierarchical)
                                .imageScale(.large)
                                .overlay(alignment: .topTrailing) {
                                    if vm.pendingSocialRequestsCount > 0 {
                                        Circle()
                                            .fill(.red)
                                            .frame(width: 8, height: 8)
                                    }
                                }
                        }
                        .controlSize(.large)
                        .accessibilityLabel("Friends")
                        .accessibilityValue(
                            vm.pendingSocialRequestsCount > 0
                                ? "\(vm.pendingSocialRequestsCount) pending request\(vm.pendingSocialRequestsCount == 1 ? "" : "s")"
                                : "No pending requests"
                        )
                    }

                    if !factory.system.subscriptionManager.isPremium {
                        if #available(iOS 26.0, *) {
                            ToolbarItem(placement: .topBarTrailing) {
                                Button {
                                    showFreePlanSheet = true
                                } label: {
                                    PremiumBadge()
                                }
                                .buttonStyle(.plain)
                            }
                            .sharedBackgroundVisibility(.hidden)
                        } else {
                            ToolbarItem(placement: .topBarTrailing) {
                                Button {
                                    showFreePlanSheet = true
                                } label: {
                                    PremiumBadge()
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    ToolbarItem(placement: .topBarTrailing) {
                        Button { showSettings = true } label: {
                            Image(systemName: "gearshape.fill")
                                .symbolRenderingMode(.hierarchical)
                                .imageScale(.large)
                        }
                        .controlSize(.large)
                        .accessibilityLabel("Settings")
                    }
                }
        }
        .sheet(isPresented: $showFriends) {
            FriendsView(factory: factory)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showSettings) {
            SettingsView(factory: factory)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showReferral) {
            ReferralCodeView(factory: factory)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
        // MARK: - Paywall Flow
        .sheet(isPresented: $showFreePlanSheet) {
            FreePlanSheetView(
                memberSinceDate: vm.memberSinceDate,
                onTryForFree: {
                    showFreePlanSheet = false
                    // Small delay to allow sheet dismissal animation
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                        showPaywall = true
                    }
                }
            )
            .presentationDetents([.fraction(0.8)])
            .presentationDragIndicator(.visible)
            .presentationBackground(.clear)
        }
        .fullScreenCover(isPresented: $showPaywall) {
            PaywallView(context: .generic, factory: factory)
        }
        .onAppear { vm.onAppear() }
        .preferredColorScheme(.dark)
        // Listen for habit updates to refresh the list
        .onReceive(NotificationCenter.default.publisher(for: .habitUpdated)) { _ in
            vm.refresh()
        }
        .onReceive(NotificationCenter.default.publisher(for: .habitCreated)) { _ in
            vm.refresh()
        }
        .sheet(item: $editRoute) { route in
            NavigationStack {
                HabitCreationView(
                    factory: factory,
                    draft: route.draft,
                    onDeleteRequest: {
                        showEditDeleteConfirm = true
                    }
                )
                .navigationTitle("Edit Habit")
                .navigationBarTitleDisplayMode(.inline)
            }
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
            .confirmationDialog("Delete this habit?", isPresented: $showEditDeleteConfirm, titleVisibility: .visible) {
                Button("Delete Habit", role: .destructive) {
                    if let route = editRoute {
                        deleteHabitFromEdit(id: route.id)
                    }
                }
                Button("Cancel", role: .cancel) { }
            } message: {
                Text("This will permanently delete this habit and all its progress. This action cannot be undone.")
            }
        }
        .alert("Delete Habit", isPresented: .init(
            get: { deleteConfirmItem != nil },
            set: { newValue in
                // Only clear when SwiftUI dismisses (sets to false)
                // Don't redundantly clear - prevents animator crash
                if !newValue && deleteConfirmItem != nil {
                    deleteConfirmItem = nil
                }
            }
        )) {
            Button("Cancel", role: .cancel) { }
            Button("Delete", role: .destructive) {
                // Capture item before alert dismisses
                guard let item = deleteConfirmItem else { return }
                deleteHabit(item)
            }
        } message: {
            Text("Are you sure you want to delete this habit? This action cannot be undone.")
        }
    }
    
    private var content: some View {
        ZStack {
            AppBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    ProfileHeaderView(
                        userId: vm.userId,
                        displayName: vm.displayName,
                        username: vm.username,
                        avatarURL: vm.avatarURL,
                        isNameLoaded: vm.isNameLoaded,
                        percentileRank: vm.percentileRank,
                        isPremium: factory.system.subscriptionManager.isPremium
                    )

                    GlassButton(title: "Share Profile", systemImage: "square.and.arrow.up.fill", action: shareProfile)

                    ProfileStatsStrip(streakDays: vm.streakDays, habitsDone: vm.habitsDone, factory: factory)

                    Picker("Content", selection: $selectedTab) {
                        ForEach(ProfileContentTab.allCases) { tab in
                            Text(tab.rawValue)
                                .tag(tab)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)

                    if selectedTab == .habits {
                        // Setup Groups (Habit Stacks)
                        if !vm.setupGroups.isEmpty {
                            VStack(alignment: .leading, spacing: 16) {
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
                                                    subtitle: item.subtitle
                                                )
                                                .contentShape(.contextMenuPreview, RoundedRectangle(cornerRadius: 16, style: .continuous))
                                                .onTapGesture {
                                                    openEdit(for: item)
                                                }
                                                .contextMenu {
                                                    habitContextMenu(for: item)
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                            .padding(.top, 4)
                        }
                    } else {
                        VStack(alignment: .leading, spacing: 16) {
                            ReferralInsightsPromoCard(
                                inviterName: vm.displayName,
                                avatarURL: vm.avatarURL,
                                inviteCount: vm.referralInviteCount,
                                onOpenReferral: { showReferral = true }
                            )
                            ProfileInsightsSummaryView(text: vm.insightsHeaderDisplay.summaryText)
                            ProfileTopHabitsCard(
                                items: vm.insightsHeaderDisplay.topHabits,
                                footerText: vm.insightsHeaderDisplay.footerText
                            )
                            HabitInsightsSection(
                                display: vm.overallInsightsDisplay,
                                isPremium: factory.system.subscriptionManager.isPremium,
                                onUpgradeTap: { showFreePlanSheet = true }
                            )
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 24)
                .frame(maxWidth: .infinity, alignment: .leading)
                .animation(.easeInOut(duration: 0.2), value: vm.visions.count)
            }
            .scrollIndicators(.hidden)
        }
    }

    @MainActor
    private func shareProfile() {
        AppShareHelper.shareProfile(username: vm.username)
    }

    // MARK: - Habit Edit & Context Menu
    
    @ViewBuilder
    private func habitContextMenu(for item: ProfileSetupItem) -> some View {
        Group {
            Button {
                openEdit(for: item)
            } label: {
                Label("Edit", systemImage: "pencil")
            }
            
            Button(role: .destructive) {
                deleteConfirmItem = item
            } label: {
                Label("Delete", systemImage: "trash")
            }
        }
    }
    
    private func openEdit(for item: ProfileSetupItem) {
        // Load all habit data before opening the edit sheet
        Task { @MainActor in
            do {
                // Use the comprehensive loadHabitDraft that fetches everything
                let draft = try await factory.habits.loadHabitDraft(id: item.id)
                editRoute = HabitEditRoute(id: item.id, draft: draft)
            } catch {
                #if DEBUG
                print("❌ [ProfileView] Failed to load habit for edit: \(error.localizedDescription)")
                #endif
                // Fallback: create a minimal draft with available info
                guard let habitType = item.habitType else { return }
                let draft = HabitDraft(
                    existingHabitId: item.id,
                    name: item.title,
                    emoji: item.emoji,
                    type: habitType,
                    selectedDays: Set(1...7),
                    reminderOn: false
                )
                editRoute = HabitEditRoute(id: item.id, draft: draft)
            }
        }
    }
    
    private func deleteHabit(_ item: ProfileSetupItem) {
        // Clear confirmItem first to let SwiftUI dismiss alert before async work
        // This prevents "release paused property animator" crash from double-dismissal
        deleteConfirmItem = nil
        isDeleting = true
        Task {
            do {
                try await factory.habits.deleteHabit(id: item.id)
                
                await MainActor.run {
                    NotificationCenter.default.post(name: .habitDeleted, object: item.id)
                    NotificationsManager.cancelForHabit(identifier: item.id.uuidString)
                    isDeleting = false
                    // Refresh to update the list
                    vm.refresh()
                }
            } catch {
                await MainActor.run {
                    isDeleting = false
                    vm.errorMessage = error.localizedDescription
                }
            }
        }
    }
    
    /// Delete habit when triggered from the edit sheet
    private func deleteHabitFromEdit(id: UUID) {
        isDeleting = true
        Task {
            do {
                try await factory.habits.deleteHabit(id: id)
                
                await MainActor.run {
                    NotificationCenter.default.post(name: .habitDeleted, object: id)
                    NotificationsManager.cancelForHabit(identifier: id.uuidString)
                    editRoute = nil  // Dismiss the edit sheet
                    isDeleting = false
                    vm.refresh()
                }
            } catch {
                await MainActor.run {
                    isDeleting = false
                    vm.errorMessage = error.localizedDescription
                }
            }
        }
    }
}

// MARK: - Referral Insights Card

private struct ReferralInsightsPromoCard: View {
    let inviterName: String
    let avatarURL: String?
    let inviteCount: Int
    let onOpenReferral: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 12) {
                Text("Gift 30 Days of TUNNELVISION PRO, for free!")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(.white)

                Spacer()

                HStack(spacing: 6) {
                    Image(systemName: "person.fill")
                        .font(.footnote.weight(.semibold))
                    Text("\(inviteCount)")
                        .font(.footnote.weight(.semibold))
                }
                .foregroundStyle(Color.white.opacity(0.7))
            }

            ReferralHeroCardView(
                inviterName: inviterName,
                displayName: "TUNNELVISION",
                avatarURL: avatarURL,
                height: 190
            )

            ActionButton(
                title: "Share Referral Link",
                icon: "square.and.arrow.up",
                style: .primary,
                action: onOpenReferral
            )
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(white: 0.10),
                            Color(white: 0.07),
                            Color(white: 0.05)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(Color.white.opacity(0.08), lineWidth: 1)
        )
        .contentShape(.rect(cornerRadius: 28, style: .continuous))
        .onTapGesture {
            onOpenReferral()
        }
    }
}

// MARK: - Route Types


#Preview {
    let factory = MockAppContainer()
    ZStack { AppBackground(); ProfileView(factory: factory) }
        .preferredColorScheme(.dark)
        .withAppContainer(factory)
        .environment(factory.avatarStore)
}
