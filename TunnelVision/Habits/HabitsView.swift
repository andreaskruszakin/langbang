import SwiftUI

// MARK: - Habits Screen (Now / Upcoming / Completed)

struct HabitsView: View {
    @ObservedObject private var vm = HabitsViewModel.shared
    @State private var showHabitSelection: Bool = false
    @State private var showSuggestions: Bool = false
    @State private var suggestionDraft: HabitDraft?
    @State private var detailRoute: HabitDetailRoute?
    @State private var editRoute: HabitEditRoute?
    @State private var deleteConfirmItem: HabitInstance?
    @State private var isDeleting: Bool = false
    @State private var isCompletedExpanded: Bool = true

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                DayCalendarView(
                    selectedDate: Binding(
                        get: { vm.selectedDate },
                        set: { vm.onChangeDay($0) }
                    ),
                    progressStore: vm.progressStore
                )

                // Loading state
                if vm.isLoading && inProgressItems.isEmpty && vm.completedItems.isEmpty {
                    loadingView
                }
                // Error state with retry
                else if let error = vm.error, inProgressItems.isEmpty && vm.completedItems.isEmpty {
                    errorView(error)
                }
                // Empty state - user has no habits
                else if vm.hasNoHabits {
                    emptyStateView
                }
                // Normal content
                else {
                    inProgressSection(inProgressItems)
                    section(title: "Completed", items: vm.completedItems, kind: .completed)
                }

                if vm.isStale && !vm.isLoading {
                    HStack(spacing: 6) {
                        Text("Not updating?").foregroundStyle(.gray)
                        Button("Refresh habits") { vm.refresh() }
                    }
                    .padding(.horizontal, 16)
                }
            }
        }
        .navigationTitle(titleFor(vm.selectedDate))
        .toolbarTitleDisplayMode(.large)
        .toolbar {
            if #available(iOS 26.0, *) {
                ToolbarItem(placement: .topBarTrailing) {
                    StreakBadge(count: vm.totalCompletedDays)
                }
                .sharedBackgroundVisibility(.hidden)
            } else {
                ToolbarItem(placement: .topBarTrailing) {
                    StreakBadge(count: vm.totalCompletedDays)
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                addButton
            }
        }
        .onAppear { vm.onAppear() }
        .onDisappear { vm.stopRealtime() }
        .refreshable { vm.refresh() }
        .sheet(isPresented: $showHabitSelection) {
            HabitSelectionView(
                onOpenSuggestions: {
                    // Keep selection open and present SuggestionsView on top? If you prefer stack, remove the next two lines.
                    showHabitSelection = false
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                        showSuggestions = true
                    }
                }
            )
            .presentationDetents([.medium])
            .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showSuggestions) {
            SuggestionsView(
                onSelectHabit: { draft in
                    // Close suggestions and open habit creation with the draft
                    showSuggestions = false
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                        suggestionDraft = draft
                    }
                },
                onBackToSelection: {
                    // Reopen HabitSelectionView when back is tapped
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                        showHabitSelection = true
                    }
                }
            )
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
        .sheet(item: $suggestionDraft) { draft in
            NavigationStack {
                HabitCreationView(
                    viewModel: HabitCreationViewModel(
                        habitService: SupabaseManager.shared.habitsService,
                        initial: draft
                    )
                )
            }
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
        }
        .sheet(item: $detailRoute) { route in
            HabitDetailView(item: route.item, date: route.date)
        }
        .sheet(item: $editRoute) { route in
            NavigationStack {
                HabitCreationView(viewModel: route.viewModel)
            }
            .presentationDragIndicator(.visible)
        }
        .alert("Delete Habit", isPresented: .init(
            get: { deleteConfirmItem != nil },
            set: { if !$0 { deleteConfirmItem = nil } }
        )) {
            Button("Cancel", role: .cancel) { deleteConfirmItem = nil }
            Button("Delete", role: .destructive) {
                guard let item = deleteConfirmItem else { return }
                deleteHabit(item)
            }
        } message: {
            if let item = deleteConfirmItem {
                Text("Are you sure you want to delete \"\(item.name)\"? This action cannot be undone.")
            }
        }
    }

    private var loadingView: some View {
        VStack(spacing: 12) {
            AppSpinner(size: 28, lineWidth: 3)
            Text("Loading habits...")
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
    }

    private func errorView(_ message: String) -> some View {
        VStack(spacing: 16) {
            Image(systemName: "exclamationmark.triangle")
                .font(.largeTitle)
                .foregroundStyle(.orange)
            Text("Couldn't load habits")
                .font(.headline)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button(action: { vm.refresh() }) {
                Text("Try Again")
                    .fontWeight(.semibold)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 10)
                    .background(Color.white.opacity(0.15))
                    .cornerRadius(20)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 32)
        .padding(.vertical, 40)
    }

    private var emptyStateView: some View {
        VStack(spacing: 16) {
            Image(systemName: "sparkles")
                .font(.system(size: 48))
                .foregroundStyle(.yellow)
            Text("No habits yet")
                .font(.title2)
                .fontWeight(.semibold)
            Text("Create your first habit to start tracking your progress")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button(action: { showHabitSelection = true }) {
                HStack {
                    Image(systemName: "plus")
                    Text("Add Habit")
                }
                .fontWeight(.semibold)
                .padding(.horizontal, 24)
                .padding(.vertical, 12)
                .background(Color.white)
                .foregroundStyle(.black)
                .cornerRadius(24)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 32)
        .padding(.vertical, 40)
    }

    private var inProgressItems: [HabitInstance] {
        let now = vm.nowItems
        let upcomingSorted = vm.upcomingItems.sorted { (a, b) in
            let da = a.startAt ?? Date.distantFuture
            let db = b.startAt ?? Date.distantFuture
            return da < db
        }
        return now + upcomingSorted
    }

    @ViewBuilder private func inProgressSection(_ items: [HabitInstance]) -> some View {
        if !items.isEmpty {
            let nowIds: Set<UUID> = Set(vm.nowItems.map { $0.id })
            let cal = Date.tv_calendar
            let dayComparison = cal.compare(vm.selectedDate, to: Date(), toGranularity: .day)
            let isPastDay = dayComparison == .orderedAscending
            let isFutureDay = dayComparison == .orderedDescending

            VStack(alignment: .leading, spacing: 12) {
                ForEach(items) { item in
                    if nowIds.contains(item.id) {
                        HabitRowNowView(
                            item: item,
                            showNowHeader: true,
                            streakCount: vm.dayStreak,
                            onTrackProgressCommit: { id, ratio in
                                vm.updateTrackProgress(habitId: id, ratio: ratio)
                            },
                            onComplete: { id in
                                vm.complete(habitId: id)
                            },
                            onOpenDetail: { openDetail(for: item) },
                            isPastDay: isPastDay
                        )
                        .padding(.horizontal, 16)
                        .contentShape(.contextMenuPreview, RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .contextMenu { habitContextMenu(for: item) }
                    } else {
                        HabitRowUpcomingView(
                            item: item,
                            onStart: { id in
                                if isPastDay {
                                    vm.complete(habitId: id)
                                } else {
                                    vm.start(habitId: id)
                                }
                            },
                            onOpenDetail: { openDetail(for: item) },
                            isPastDay: isPastDay,
                            isFutureDay: isFutureDay
                        )
                        .padding(.horizontal, 16)
                        .contentShape(.contextMenuPreview, RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .contextMenu { habitContextMenu(for: item) }
                    }
                }
            }
        }
    }

    @ViewBuilder private func section(title: String, items: [HabitInstance], kind: HabitRowKind) -> some View {
        if !items.isEmpty {
            let cal = Date.tv_calendar
            let dayComparison = cal.compare(vm.selectedDate, to: Date(), toGranularity: .day)
            let isPastDay = dayComparison == .orderedAscending
            let isFutureDay = dayComparison == .orderedDescending

            VStack(alignment: .leading, spacing: 12) {
                // Collapsible header for Completed section
                if kind == .completed {
                    Button {
                        withAnimation(.easeInOut(duration: 0.25)) {
                            isCompletedExpanded.toggle()
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Text(title.uppercased())
                                .font(.footnote)
                                .fontWeight(.semibold)
                                .foregroundStyle(.secondary)
                            
                            Image(systemName: "chevron.right")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(.secondary)
                                .rotationEffect(.degrees(isCompletedExpanded ? 90 : 0))
                        }
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 16)
                } else {
                    Text(title).font(.title3).fontWeight(.semibold)
                        .padding(.horizontal, 16)
                }
                
                // Content (collapsible for completed)
                if kind != .completed || isCompletedExpanded {
                    ForEach(items) { item in
                        if kind == .completed {
                            HabitRowCompletedView(item: item)
                                .padding(.horizontal, 16)
                                .contentShape(Rectangle())
                                .contentShape(.contextMenuPreview, RoundedRectangle(cornerRadius: 16, style: .continuous))
                                .simultaneousGesture(TapGesture().onEnded { openDetail(for: item) })
                                .contextMenu { habitContextMenu(for: item) }
                        } else if kind == .upcoming {
                            HabitRowUpcomingView(
                                item: item,
                                onStart: { id in
                                    if isPastDay {
                                        vm.complete(habitId: id)
                                    } else {
                                        vm.start(habitId: id)
                                    }
                                },
                                onOpenDetail: { openDetail(for: item) },
                                isPastDay: isPastDay,
                                isFutureDay: isFutureDay
                            )
                            .padding(.horizontal, 16)
                            .contentShape(.contextMenuPreview, RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .contextMenu { habitContextMenu(for: item) }
                        } else {
                            HabitRowNowView(
                                item: item,
                                showNowHeader: kind == .now,
                                streakCount: vm.dayStreak,
                                onTrackProgressCommit: { id, ratio in
                                    vm.updateTrackProgress(habitId: id, ratio: ratio)
                                },
                                onComplete: { id in
                                    vm.complete(habitId: id)
                                },
                                onOpenDetail: { openDetail(for: item) },
                                isPastDay: isPastDay
                            )
                            .padding(.horizontal, 16)
                            .contentShape(.contextMenuPreview, RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .contextMenu { habitContextMenu(for: item) }
                        }
                    }
                }
            }
        }
    }

    private var addButton: some View {
        Button(action: { showHabitSelection = true }) {
            Image(systemName: "plus").fontWeight(.semibold)
        }
    }

    private func openDetail(for item: HabitInstance) {
        detailRoute = HabitDetailRoute(item: item, date: vm.selectedDate)
    }

    private func titleFor(_ date: Date) -> String {
        let cal = Date.tv_calendar
        if cal.isDateInToday(date) { return "Today" }
        if cal.isDateInYesterday(date) { return "Yesterday" }
        if cal.isDateInTomorrow(date) { return "Tomorrow" }
        let f = DateFormatter(); f.dateFormat = "MMM d"; return f.string(from: date)
    }
    
    // MARK: - Context Menu Actions
    
    private func habitContextMenu(for item: HabitInstance) -> some View {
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
    
    private func openEdit(for item: HabitInstance) {
        // Load all habit data before opening the edit sheet
        Task { @MainActor in
            let service = HabitService(
                client: SupabaseManager.shared.client,
                getCurrentUserId: { SupabaseManager.shared.currentUser?.id }
            )
            
            do {
                // Use the comprehensive loadHabitForEdit that fetches everything
                let draft = try await service.loadHabitForEdit(id: item.id)
                let viewModel = HabitCreationViewModel(habitService: service, initial: draft)
                editRoute = HabitEditRoute(id: item.id, viewModel: viewModel)
            } catch {
                #if DEBUG
                print("❌ [HabitsView] Failed to load habit for edit: \(error.localizedDescription)")
                #endif
                // Fallback: create a minimal draft with available info
                let draft = HabitDraft(
                    existingHabitId: item.id,
                    name: item.name,
                    emoji: item.emoji,
                    type: item.type,
                    selectedDays: Set(1...7),
                    reminderOn: false
                )
                let viewModel = HabitCreationViewModel(habitService: service, initial: draft)
                editRoute = HabitEditRoute(id: item.id, viewModel: viewModel)
            }
        }
    }
    
    private func deleteHabit(_ item: HabitInstance) {
        isDeleting = true
        Task {
            do {
                try await vm.deleteHabit(habitId: item.id)
            } catch {
                vm.error = error.localizedDescription
            }
            isDeleting = false
            deleteConfirmItem = nil
        }
    }
}

#Preview { HabitsView().preferredColorScheme(.dark) }

private struct HabitDetailRoute: Identifiable {
    let id: UUID
    let item: HabitInstance
    let date: Date
    
    init(item: HabitInstance, date: Date) {
        self.id = item.id
        self.item = item
        self.date = date
    }
}

private struct HabitEditRoute: Identifiable {
    let id: UUID
    let viewModel: HabitCreationViewModel
}
