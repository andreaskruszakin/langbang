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
        if viewModel.isLoading && viewModel.listItems.isEmpty {
            HabitsLoadingView()
        } else if let error = viewModel.error, viewModel.listItems.isEmpty {
            HabitsErrorView(message: error) { viewModel.refresh() }
        } else if viewModel.hasNoHabits {
            HabitsEmptyView { handleAddHabitTap() }
        } else {
            staleBadge
            habitListSection
            staleRefreshHint
        }
    }
    
    // MARK: - Habit List

    private var habitListSection: some View {
        VStack(spacing: 16) {
            HabitsListSection(
                items: viewModel.listItems,
                displayProvider: { item in
                    viewModel.listRowDisplay(for: item, showRecurrenceLabel: true)
                },
                onOpenDetail: { handleListTap(for: $0) },
                contextMenu: { contextMenu(for: $0) }
            )

            Button(action: { handleAddHabitTap() }) {
                HStack(spacing: 10) {
                    Image(systemName: "plus")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.gray)
                    Text("New Habit")
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(.gray)
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 10)
                .glassCard(
                    cornerRadius: 999,
                    tint: Color(red: 0.47, green: 0.47, blue: 0.5).opacity(0.16),
                    style: .interactive
                )
            }
            .buttonStyle(.plain)
            .padding(.top, 4)
            .frame(maxWidth: .infinity)
        }
    }

    @ViewBuilder
    private var staleBadge: some View {
        if (viewModel.isStale || isOffline) && !viewModel.isLoading {
            HStack(spacing: 6) {
                Image(systemName: "clock.arrow.circlepath")
                    .font(.system(size: 12, weight: .semibold))
                Text("Stale data")
                    .font(.caption.weight(.semibold))
            }
            .foregroundStyle(.secondary)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .overlay(
                Capsule()
                    .stroke(Color.white.opacity(0.2), lineWidth: 1)
            )
            .padding(.horizontal, 16)
            .padding(.bottom, 4)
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

    private func handleListTap(for item: HabitInstance) {
        switch viewModel.listTapAction(for: item) {
        case .openDetail:
            openDetail(for: item)
        case .showDisabled(let info):
            disabledAlert = info
        }
    }
}
