import SwiftUI

// MARK: - Sheet Modifiers Extension

extension View {
    /// Attaches all habit-related sheet presentations.
    func habitsSheets(view: HabitsView) -> some View {
        self
            .sheet(isPresented: view.$showHabitSelection) {
                habitSelectionSheet(view: view)
            }
            .sheet(isPresented: view.$showSuggestions) {
                suggestionsSheet(view: view)
            }
            .sheet(isPresented: view.$showInspiration) {
                inspirationSheet(view: view)
            }
            .sheet(item: view.$suggestionDraft) { draft in
                habitCreationSheet(view: view, draft: draft)
            }
            .sheet(item: view.$actionsRoute) { route in
                habitActionsSheet(view: view, route: route)
            }
            .sheet(item: view.$detailRoute) { route in
                habitDetailSheet(view: view, route: route)
            }
            .sheet(item: view.$reflectionsRoute) { route in
                habitReflectionsSheet(view: view, route: route)
            }
            .sheet(item: view.$editRoute) { route in
                habitEditSheet(view: view, route: route)
            }
            .sheet(isPresented: view.$showReorderSheet) {
                reorderHabitsSheet(view: view)
            }
            .fullScreenCover(isPresented: view.$showPaywall) {
                PaywallView(context: view.paywallContext, factory: view.factory)
            }
    }
    
    /// Attaches the delete confirmation alert.
    func deleteConfirmationAlert(view: HabitsView) -> some View {
        self.alert("Delete Habit", isPresented: .init(
            get: { view.deleteConfirmItem != nil },
            set: { newValue in
                // Only clear when SwiftUI dismisses (sets to false)
                // Don't redundantly clear - prevents animator crash
                if !newValue && view.deleteConfirmItem != nil {
                    view.deleteConfirmItem = nil
                }
            }
        )) {
            Button("Cancel", role: .cancel) { }
            Button("Delete", role: .destructive) {
                // Capture item before alert dismisses
                guard let item = view.deleteConfirmItem else { return }
                view.deleteHabit(item)
            }
        } message: {
            if let item = view.deleteConfirmItem {
                if item.friends.isEmpty {
                    Text("Are you sure you want to delete \"\(item.name)\"? This action cannot be undone.")
                } else {
                    Text("Delete this shared habit for both of you? This will permanently delete the habit and all its progress. This action cannot be undone.")
                }
            }
        }
    }
    
    // MARK: - Individual Sheets
    
    private func habitSelectionSheet(view: HabitsView) -> some View {
        HabitSelectionView(
            factory: view.factory,
            onOpenSuggestions: {
                view.showHabitSelection = false
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                    view.showSuggestions = true
                }
            },
            onOpenInspiration: {
                view.showHabitSelection = false
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                    view.showInspiration = true
                }
            }
        )
        .presentationDetents([.fraction(0.75)])
        .presentationDragIndicator(.visible)
    }
    
    private func suggestionsSheet(view: HabitsView) -> some View {
        SuggestionsView(
            onSelectHabit: { draft in
                view.showSuggestions = false
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                    view.suggestionDraft = draft
                }
            },
            onBackToSelection: {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                    view.showHabitSelection = true
                }
            }
        )
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
    
    private func habitCreationSheet(view: HabitsView, draft: HabitDraft) -> some View {
        return NavigationStack {
            HabitCreationView(
                factory: view.factory,
                draft: draft,
                autoFocusName: true
            )
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    private func inspirationSheet(view: HabitsView) -> some View {
        HabitInspirationView(
            factory: view.factory,
            onSelectHabit: { draft in
                view.showInspiration = false
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                    view.suggestionDraft = draft
                }
            }
        )
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
    }
    
    private func habitDetailSheet(view: HabitsView, route: HabitDetailRoute) -> some View {
        HabitDetailView(factory: view.factory, item: route.item, date: route.date)
            .id(route.id)
            .presentationDetents([.fraction(0.75), .large])
            .presentationDragIndicator(.visible)
    }
    
    private func habitActionsSheet(view: HabitsView, route: HabitActionsRoute) -> some View {
        HabitActionsSheet(
            factory: view.factory,
            item: route.item,
            date: route.date,
            onOpenDetail: {
                view.openDetail(for: route.item, date: route.date)
            },
            onOpenReflections: {
                view.openReflections(for: route.item, date: route.date)
            },
            onEdit: {
                view.openEdit(for: route.item)
            },
            onDelete: {
                view.deleteConfirmItem = route.item
            }
        )
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
    }
    
    private func habitEditSheet(view: HabitsView, route: HabitEditRoute) -> some View {
        NavigationStack {
            HabitCreationView(factory: view.factory, draft: route.draft)
        }
        .presentationDragIndicator(.visible)
    }

    private func habitReflectionsSheet(view: HabitsView, route: HabitReflectionsRoute) -> some View {
        NavigationStack {
            HabitReflectionsListView(factory: view.factory, habit: route.item)
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }
    
    private func reorderHabitsSheet(view: HabitsView) -> some View {
        NavigationStack {
            ReorderHabitsView(
                habits: view.viewModel.habitOrderItems,
                loadHabits: {
                    await view.viewModel.fetchAllHabitOrderItems()
                },
                onSave: { newOrder in
                    view.viewModel.saveHabitOrder(newOrder)
                }
            )
        }
        .presentationDetents([.fraction(0.85), .large])
        .presentationDragIndicator(.visible)
    }
}
