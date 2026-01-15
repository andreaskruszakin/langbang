import SwiftUI
import SuperwallKit

struct ProfileView: View {
    @StateObject private var vm = ProfileViewModel()
    @State private var showFriends = false
    @State private var showSettings = false
    @State private var editRoute: HabitEditRoute?
    @State private var deleteConfirmItem: ProfileViewModel.SetupItem?
    @State private var isDeleting = false
    @State private var showEditDeleteConfirm = false  // For delete from edit sheet
    
    // MARK: - Paywall Navigation
    @State private var showFreePlanSheet = false
    @State private var showPaywall = false
    
    // TEMPORARILY DISABLED: Post-related navigation
    // @State private var activeCommentsRoute: CommentsSheetRoute?
    // @State private var deleteConfirmPost: ProfileViewModel.PostItem?
    
    var body: some View {
        NavigationStack {
            content
                .navigationTitle("") // Remove title text
                .navigationBarTitleDisplayMode(.inline)
                .toolbarBackground(.visible, for: .navigationBar)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button { showFriends = true } label: {
                            Image(systemName: "person.2.fill")
                                .symbolRenderingMode(.hierarchical)
                                .imageScale(.large)
                        }
                        .controlSize(.large)
                        .accessibilityLabel("Friends")
                    }
                    // Only show premium badge if user is not already premium
                    if !SubscriptionManager.shared.isPremium {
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
            FriendsView()
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showSettings) {
            SettingsView()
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
            PaywallView(context: .generic)
        }
        // TEMPORARILY DISABLED: Post-related navigation
        // .fullScreenCover(item: $activeCommentsRoute) { route in
        //     NavigationStack {
        //         PostCommentsView(
        //             source: .feedEntry(route.entry)
        //         )
        //         .environmentObject(SupabaseManager.shared)
        //         .navigationBarBackButtonHidden(true)
        //     }
        // }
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
                    viewModel: route.viewModel,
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
            set: { if !$0 { deleteConfirmItem = nil } }
        )) {
            Button("Cancel", role: .cancel) { deleteConfirmItem = nil }
            Button("Delete", role: .destructive) {
                if let item = deleteConfirmItem {
                    deleteHabit(item)
                }
            }
        } message: {
            Text("Are you sure you want to delete this habit? This action cannot be undone.")
        }
        // TEMPORARILY DISABLED: Post delete alert
        // .alert("Delete Post", isPresented: .init(
        //     get: { deleteConfirmPost != nil },
        //     set: { if !$0 { deleteConfirmPost = nil } }
        // )) {
        //     Button("Cancel", role: .cancel) { deleteConfirmPost = nil }
        //     Button("Delete", role: .destructive) {
        //         guard let post = deleteConfirmPost else { return }
        //         deletePost(post)
        //     }
        // } message: {
        //     Text("Are you sure you want to delete this post? This action cannot be undone.")
        // }
    }
    
    // TEMPORARILY DISABLED: Post deletion function (kept for future re-enable)
    // private func deletePost(_ post: ProfileViewModel.PostItem) {
    //     Task {
    //         await vm.deletePost(post)
    //         deleteConfirmPost = nil
    //     }
    // }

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
                        isPremium: SubscriptionManager.shared.isPremium
                    )

                    GlassButton(title: "Share Profile", systemImage: "square.and.arrow.up.fill", action: shareProfile)

                    ProfileStatsStrip(streakDays: vm.streakDays, habitsDone: vm.habitsDone)

                    // TEMPORARILY HIDDEN: VisionSummaryRow
                    // if !vm.visions.isEmpty {
                    //     VisionSummaryRow(
                    //         left: vm.visions.first,
                    //         right: vm.visions.dropFirst().first
                    //     )
                    //     .transition(.opacity.combined(with: .scale(scale: 0.96)))
                    // }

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
                                            .foregroundColor(.white)
                                    }

                                    VStack(spacing: 12) {
                                        ForEach(group.items) { item in
                                            HabitSetupCard(
                                                emoji: item.emoji,
                                                title: item.title,
                                                subtitle: item.subtitle
                                                // No onAdd - button will be hidden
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

                    // TEMPORARILY DISABLED: PostsGrid and post-related UI
                    // PostsGrid(
                    //     posts: vm.posts,
                    //     isOwner: true, // ProfileView always shows owner's own posts
                    //     onTapPost: { post in
                    //         if let entry = vm.makeEntry(for: post) {
                    //             activeCommentsRoute = CommentsSheetRoute(entry: entry)
                    //         }
                    //     },
                    //     onDeletePost: { post in
                    //         deleteConfirmPost = post
                    //     }
                    // )
                    // .padding(.horizontal, -16) // cancel parent horizontal padding only for the grid
                }
                .padding(.horizontal, 16)
                .padding(.top, 24)
                .animation(.easeInOut(duration: 0.2), value: vm.visions.count)
            }
        }
    }

    @MainActor
    private func shareProfile() {
        AppShareHelper.shareProfile(username: vm.username)
    }
    
    // MARK: - Habit Edit & Context Menu
    
    @ViewBuilder
    private func habitContextMenu(for item: ProfileViewModel.SetupItem) -> some View {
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
    
    private func openEdit(for item: ProfileViewModel.SetupItem) {
        // Load all habit data before opening the edit sheet
        Task { @MainActor in
            let supabase = SupabaseManager.shared
            let service = HabitService(
                habitRepository: supabase.repositoryRegistry.habitRepository,
                visionRepository: supabase.repositoryRegistry.visionRepository,
                sessionProvider: supabase.authStore
            )
            
            do {
                // Use the comprehensive loadHabitForEdit that fetches everything
                let draft = try await service.loadHabitForEdit(id: item.id)
                let viewModel = HabitCreationViewModel(
                    commandService: SupabaseHabitCommandService(
                        habitRepository: supabase.repositoryRegistry.habitRepository,
                        visionRepository: supabase.repositoryRegistry.visionRepository,
                        sessionProvider: supabase.authStore
                    ),
                    initial: draft
                )
                editRoute = HabitEditRoute(id: item.id, viewModel: viewModel)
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
                let viewModel = HabitCreationViewModel(
                    commandService: SupabaseHabitCommandService(
                        habitRepository: supabase.repositoryRegistry.habitRepository,
                        visionRepository: supabase.repositoryRegistry.visionRepository,
                        sessionProvider: supabase.authStore
                    ),
                    initial: draft
                )
                editRoute = HabitEditRoute(id: item.id, viewModel: viewModel)
            }
        }
    }
    
    private func deleteHabit(_ item: ProfileViewModel.SetupItem) {
        isDeleting = true
        Task {
            do {
                let supabase = SupabaseManager.shared
                try await HabitService(
                    habitRepository: supabase.repositoryRegistry.habitRepository,
                    visionRepository: supabase.repositoryRegistry.visionRepository,
                    sessionProvider: supabase.authStore
                ).deleteHabit(id: item.id)
                
                await MainActor.run {
                    NotificationCenter.default.post(name: .habitDeleted, object: item.id)
                    NotificationsManager.cancelForHabit(identifier: item.id.uuidString)
                    deleteConfirmItem = nil
                    isDeleting = false
                    // Refresh to update the list
                    vm.refresh()
                }
            } catch {
                await MainActor.run {
                    isDeleting = false
                    deleteConfirmItem = nil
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
                let supabase = SupabaseManager.shared
                try await HabitService(
                    habitRepository: supabase.repositoryRegistry.habitRepository,
                    visionRepository: supabase.repositoryRegistry.visionRepository,
                    sessionProvider: supabase.authStore
                ).deleteHabit(id: id)
                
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

// MARK: - Route Types


#Preview {
    ZStack { AppBackground(); ProfileView() }
        .preferredColorScheme(.dark)
}
