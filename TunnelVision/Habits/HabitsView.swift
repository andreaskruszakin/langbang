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
    @AppStorage("HabitsView.isUpcomingExpanded") private var isUpcomingExpanded: Bool = true
    @AppStorage("HabitsView.isSkippedExpanded") private var isSkippedExpanded: Bool = true
    
    /// Current page in the horizontal day pager
    @State private var currentPageDate: Date?
    /// Flag to suppress scroll→selectedDate sync during programmatic scrolls
    @State private var isScrollingProgrammatically: Bool = false
    
    /// Date range for the horizontal pager: full last week + current week + full next week (3 weeks total)
    private var pageableDates: [Date] {
        let cal = Date.tv_calendar
        let today = Date()
        // Get Monday of current week
        let currentWeekMonday = Self.monday(of: today)
        // Start from Monday of last week (7 days before current Monday)
        guard let lastWeekMonday = cal.date(byAdding: .day, value: -7, to: currentWeekMonday) else { return [] }
        // 21 days total: last week (7) + current week (7) + next week (7)
        return (0..<21).compactMap { cal.date(byAdding: .day, value: $0, to: lastWeekMonday) }
    }
    
    /// Returns the Monday of the week containing the given date (ISO week: Mon-Sun)
    private static func monday(of date: Date) -> Date {
        var cal = Date.tv_calendar
        cal.firstWeekday = 2 // Monday is first day of week (ISO standard)
        let base = date.tv_midnightUTC()
        let weekday = cal.component(.weekday, from: base)
        // Calculate days since Monday: Sun=1->6, Mon=2->0, Tue=3->1, etc.
        let daysSinceMonday = (weekday + 5) % 7
        return cal.date(byAdding: .day, value: -daysSinceMonday, to: base) ?? base
    }

    var body: some View {
        GeometryReader { outerGeo in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    // Calendar at top - scrolls vertically with habits, NOT horizontally
                    DayCalendarView(
                        selectedDate: Binding(
                            get: { vm.selectedDate },
                            set: { newDate in
                                // Programmatically scroll to the new date
                                isScrollingProgrammatically = true
                                withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) {
                                    currentPageDate = newDate.tv_midnightUTC()
                                }
                                vm.onChangeDay(newDate)
                                // Reset flag after animation completes
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                                    isScrollingProgrammatically = false
                                }
                            }
                        ),
                        progressStore: vm.progressStore
                    )
                    
                    // Horizontal paged scroll for day content (habits only)
                    // Calculate minimum height to fill remaining screen space
                    let calendarHeight: CGFloat = 80 // Approximate calendar height
                    let minContentHeight = max(outerGeo.size.height - calendarHeight - outerGeo.safeAreaInsets.top - outerGeo.safeAreaInsets.bottom, 300)
                    
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 0) {
                            ForEach(pageableDates, id: \.self) { date in
                                dayContent(for: date)
                                    .frame(width: outerGeo.size.width, alignment: .top)
                                    .frame(minHeight: minContentHeight)
                                    .contentShape(Rectangle()) // Makes entire area respond to gestures
                                    .id(date)
                            }
                        }
                        .scrollTargetLayout()
                    }
                    .scrollTargetBehavior(.paging)
                    .scrollPosition(id: $currentPageDate)
                    .onChange(of: currentPageDate) { _, newDate in
                        guard !isScrollingProgrammatically, let newDate else { return }
                        // User swiped to a new day
                        if !Date.tv_calendar.isDate(newDate, inSameDayAs: vm.selectedDate) {
                            vm.onChangeDay(newDate)
                        }
                    }
                }
            }
            .refreshable { vm.refresh() }
        }
        .onAppear {
            // Initialize scroll position to today
            if currentPageDate == nil {
                currentPageDate = vm.selectedDate.tv_midnightUTC()
            }
        }
        .navigationTitle(titleFor(vm.selectedDate))
        .toolbarTitleDisplayMode(.large)
        .toolbar {
            if #available(iOS 26.0, *) {
                ToolbarItem(placement: .topBarTrailing) {
                    StreakBadge(count: vm.loginStreak)
                }
                .sharedBackgroundVisibility(.hidden)
            } else {
                ToolbarItem(placement: .topBarTrailing) {
                    StreakBadge(count: vm.loginStreak)
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                addButton
            }
        }
        .onAppear { vm.onAppear() }
        .onDisappear { vm.stopRealtime() }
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
        .sheet(item: $detailRoute, onDismiss: {
            // Ensure route is fully cleared on dismiss
            detailRoute = nil
        }) { route in
            HabitDetailView(item: route.item, date: route.date)
                .id(route.id) // Force view recreation when habit changes
                .presentationDetents([.fraction(0.75), .large])
                .presentationDragIndicator(.visible)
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

    // MARK: - Day Content (habits only, no calendar)
    
    @ViewBuilder
    private func dayContent(for date: Date) -> some View {
        let isCurrentPage = Date.tv_calendar.isDate(date, inSameDayAs: vm.selectedDate)
        
        VStack(alignment: .leading, spacing: 12) {
            // Only show content for the currently selected day
            if isCurrentPage {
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
                    // For today: separate Now and Upcoming sections
                    if dayContext.isToday {
                        // Now section (active habits) - no header
                        if !vm.nowItems.isEmpty {
                            HabitsNowSection(
                                items: vm.nowItems,
                                isPastDay: false,
                                streakCount: vm.dayStreak,
                                showRecurrenceLabel: false,
                                onTrackProgress: { id, ratio in vm.updateTrackProgress(habitId: id, ratio: ratio) },
                                onComplete: { id in vm.complete(habitId: id) },
                                onOpenDetail: { openDetail(for: $0) },
                                contextMenu: { item in
                                    HabitContextMenu(
                                        onEdit: { openEdit(for: item) },
                                        onDelete: { deleteConfirmItem = item }
                                    )
                                }
                            )
                        }
                        
                        // Upcoming section (collapsible) - only for today
                        if !upcomingItemsSorted.isEmpty {
                            HabitsUpcomingSection(
                                items: upcomingItemsSorted,
                                isExpanded: $isUpcomingExpanded,
                                isPastDay: false,
                                isFutureDay: false,
                                showRecurrenceLabel: false,
                                onStart: { id in vm.start(habitId: id) },
                                onComplete: { id in vm.complete(habitId: id) },
                                onOpenDetail: { openDetail(for: $0) },
                                contextMenu: { item in
                                    HabitContextMenu(
                                        onEdit: { openEdit(for: item) },
                                        onDelete: { deleteConfirmItem = item }
                                    )
                                }
                            )
                        }
                    } else {
                        // Past/future days: combined section without collapsing
                        HabitsInProgressSection(
                            items: inProgressItems,
                            nowIds: Set(vm.nowItems.map(\.id)),
                            isPastDay: dayContext.isPast,
                            isFutureDay: dayContext.isFuture,
                            streakCount: vm.dayStreak,
                            showRecurrenceLabel: dayContext.isFuture,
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
                    }

                    if !vm.completedItems.isEmpty {
                        HabitsCompletedSection(
                            title: "Completed",
                            items: vm.completedItems,
                            isExpanded: $isCompletedExpanded,
                            showRecurrenceLabel: dayContext.isFuture,
                            onOpenDetail: { openDetail(for: $0) },
                            contextMenu: { item in
                                HabitContextMenu(
                                    onEdit: { openEdit(for: item) },
                                    onDelete: { deleteConfirmItem = item }
                                )
                            }
                        )
                    }
                    
                    // Skipped section (only for today)
                    if dayContext.isToday && !vm.skippedItems.isEmpty {
                        HabitsSkippedSection(
                            items: vm.skippedItems,
                            isExpanded: $isSkippedExpanded,
                            showRecurrenceLabel: false,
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
            } else {
                // Minimal placeholder for non-current pages
                Color.clear.frame(height: 1)
            }
            
            // Spacer fills remaining height so the entire page area responds to horizontal swipes
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(.top, 8)
    }

    private var upcomingItemsSorted: [HabitInstance] {
        vm.upcomingItems.sorted { (a, b) in
            let da = a.startAt ?? Date.distantFuture
            let db = b.startAt ?? Date.distantFuture
            return da < db
        }
    }
    
    private var inProgressItems: [HabitInstance] {
        vm.nowItems + upcomingItemsSorted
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
    
    private var dayContext: (isPast: Bool, isFuture: Bool, isToday: Bool) {
        let cal = Date.tv_calendar
        let comparison = cal.compare(vm.selectedDate, to: Date(), toGranularity: .day)
        return (comparison == .orderedAscending, comparison == .orderedDescending, comparison == .orderedSame)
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
