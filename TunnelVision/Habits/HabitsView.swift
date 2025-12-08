import SwiftUI

// MARK: - Habits Screen (Now / Upcoming / Completed)

struct HabitsView: View {
    @StateObject private var vm = HabitsViewModel()
    @State private var showHabitSelection: Bool = false
    @State private var showSuggestions: Bool = false
    @State private var suggestionDraft: HabitDraft?
    @State private var detailRoute: HabitDetailRoute?
    @State private var editRoute: HabitEditRoute?
    @State private var deleteConfirmItem: HabitInstance?
    @State private var isDeleting: Bool = false
    @AppStorage("HabitsView.isCompletedExpanded") private var isCompletedExpanded: Bool = true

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
                    HabitsLoadingView()
                }
                // Error state with retry
                else if let error = vm.error, inProgressItems.isEmpty && vm.completedItems.isEmpty {
                    HabitsErrorView(message: error) { vm.refresh() }
                }
                // Empty state - user has no habits
                else if vm.hasNoHabits {
                    HabitsEmptyView { showHabitSelection = true }
                }
                // Normal content
                else {
                    HabitsInProgressSection(
                        items: inProgressItems,
                        nowIds: Set(vm.nowItems.map(\.id)),
                        isPastDay: dayContext.isPast,
                        isFutureDay: dayContext.isFuture,
                        streakCount: vm.dayStreak,
                        onTrackProgress: { id, ratio in vm.updateTrackProgress(habitId: id, ratio: ratio) },
                        onComplete: { id in vm.complete(habitId: id) },
                        onStart: { id in vm.start(habitId: id) },
                        onOpenDetail: { openDetail(for: $0) },
                        contextMenu: { item in
                            HabitContextMenu(
                                onEdit: { openEdit(for: item) },
                                onDelete: { deleteConfirmItem = item }
                            )
                        }
                    )

                    if !vm.completedItems.isEmpty {
                        HabitsCompletedSection(
                            title: "Completed",
                            items: vm.completedItems,
                            isExpanded: $isCompletedExpanded,
                            onOpenDetail: { openDetail(for: $0) },
                            contextMenu: { item in
                                HabitContextMenu(
                                    onEdit: { openEdit(for: item) },
                                    onDelete: { deleteConfirmItem = item }
                                )
                            }
                        )
                    }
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
                        initial: draft
                    ),
                    autoFocusName: true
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

    private var inProgressItems: [HabitInstance] {
        let now = vm.nowItems
        let upcomingSorted = vm.upcomingItems.sorted { (a, b) in
            let da = a.startAt ?? Date.distantFuture
            let db = b.startAt ?? Date.distantFuture
            return da < db
        }
        return now + upcomingSorted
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
    
    private var dayContext: (isPast: Bool, isFuture: Bool) {
        let cal = Date.tv_calendar
        let comparison = cal.compare(vm.selectedDate, to: Date(), toGranularity: .day)
        return (comparison == .orderedAscending, comparison == .orderedDescending)
    }
    
    private func openEdit(for item: HabitInstance) {
        // Load all habit data before opening the edit sheet
        Task { @MainActor in
            let commandService = SupabaseHabitCommandService()
            
            do {
                // Use the comprehensive loadHabitForEdit that fetches everything
                let draft = try await commandService.loadHabitForEdit(id: item.id)
                let viewModel = HabitCreationViewModel(commandService: commandService, initial: draft)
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
                let viewModel = HabitCreationViewModel(commandService: commandService, initial: draft)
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
