import SwiftUI

// MARK: - Day Content Extension

extension HabitsView {
    
    /// Builds the content for a single day page in the horizontal pager.
    @ViewBuilder
    func dayContent(for date: Date) -> some View {
        let isCurrentPage = Date.tv_calendar.isDate(date, inSameDayAs: viewModel.selectedDate)
        
        VStack(alignment: .leading, spacing: 12) {
            if isCurrentPage {
                currentDayContent
            } else {
                Color.clear.frame(height: 1)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(.top, 8)
    }
    
    // MARK: - Current Day Content
    
    @ViewBuilder
    private var currentDayContent: some View {
        if viewModel.isLoading && inProgressItems.isEmpty && viewModel.completedItems.isEmpty {
            HabitsLoadingView()
        } else if let error = viewModel.error, inProgressItems.isEmpty && viewModel.completedItems.isEmpty {
            HabitsErrorView(message: error) { viewModel.refresh() }
        } else if viewModel.hasNoHabits {
            HabitsEmptyView { handleAddHabitTap() }
        } else {
            habitSections
            staleRefreshHint
        }
    }
    
    // MARK: - Habit Sections
    
    @ViewBuilder
    private var habitSections: some View {
        if dayContext.isToday {
            todaySections
        } else {
            otherDaySections
        }
        
        completedSection
        skippedSection
    }
    
    @ViewBuilder
    private var todaySections: some View {
        if !viewModel.nowItems.isEmpty {
            nowSection
        }
        if !upcomingItemsSorted.isEmpty {
            upcomingSection
        }
    }
    
    @ViewBuilder
    private var otherDaySections: some View {
        HabitsInProgressSection(
            items: inProgressItems,
            nowIds: Set(viewModel.nowItems.map(\.id)),
            now: nowTick,
            isPastDay: dayContext.isPast,
            isFutureDay: dayContext.isFuture,
            streakCount: viewModel.dayStreak,
            showRecurrenceLabel: dayContext.isFuture,
            onTrackProgress: { id, ratio in viewModel.updateTrackProgress(habitId: id, ratio: ratio) },
            onComplete: { id in viewModel.complete(habitId: id) },
            onStart: { id in viewModel.start(habitId: id) },
            onOpenDetail: { openDetail(for: $0) },
            contextMenu: { contextMenu(for: $0) }
        )
    }
    
    // MARK: - Individual Sections
    
    private var nowSection: some View {
        HabitsNowSection(
            items: viewModel.nowItems,
            now: nowTick,
            isPastDay: false,
            streakCount: viewModel.dayStreak,
            showRecurrenceLabel: false,
            onTrackProgress: { id, ratio in viewModel.updateTrackProgress(habitId: id, ratio: ratio) },
            onComplete: { id in viewModel.complete(habitId: id) },
            onOpenDetail: { openDetail(for: $0) },
            contextMenu: { contextMenu(for: $0) }
        )
    }
    
    private var upcomingSection: some View {
        HabitsUpcomingSection(
            items: upcomingItemsSorted,
            isExpanded: $isUpcomingExpanded,
            now: nowTick,
            isPastDay: false,
            isFutureDay: false,
            showRecurrenceLabel: false,
            onStart: { id in viewModel.start(habitId: id) },
            onComplete: { id in viewModel.complete(habitId: id) },
            onOpenDetail: { openDetail(for: $0) },
            contextMenu: { contextMenu(for: $0) }
        )
    }
    
    @ViewBuilder
    private var completedSection: some View {
        if !viewModel.completedItems.isEmpty {
            HabitsCompletedSection(
                title: "Completed",
                items: viewModel.completedItems,
                isExpanded: $isCompletedExpanded,
                showRecurrenceLabel: dayContext.isFuture,
                onOpenDetail: { openDetail(for: $0) },
                contextMenu: { contextMenu(for: $0) }
            )
        }
    }
    
    @ViewBuilder
    private var skippedSection: some View {
        if !dayContext.isFuture && !viewModel.skippedItems.isEmpty {
            HabitsSkippedSection(
                items: viewModel.skippedItems,
                isExpanded: $isSkippedExpanded,
                showRecurrenceLabel: false,
                onOpenDetail: { openDetail(for: $0) },
                contextMenu: { contextMenu(for: $0) }
            )
        }
    }
    
    @ViewBuilder
    private var staleRefreshHint: some View {
        if viewModel.isStale && !viewModel.isLoading {
            HStack(spacing: 6) {
                Text("Not updating?").foregroundStyle(.gray)
                Button("Refresh habits") { viewModel.refresh() }
            }
            .padding(.horizontal, 16)
        }
    }
    
    // MARK: - Context Menu
    
    private func contextMenu(for item: HabitInstance) -> HabitContextMenu {
        HabitContextMenu(
            onEdit: { openEdit(for: item) },
            onDelete: { deleteConfirmItem = item }
        )
    }
}
