import SwiftUI

extension View {
    func habitsMainSheets(view: HabitsMainScreen) -> some View {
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
            .sheet(item: view.$detailRoute) { route in
                habitDetailSheet(view: view, route: route)
            }
            .fullScreenCover(isPresented: view.$showPaywall) {
                PaywallView(context: .habitLimit, dependencies: view.dependencies)
            }
            .sheet(isPresented: view.$showStreakDetail) {
                StreakDetailSheet(streakCount: view.streakCountForSheet, dependencies: view.dependencies)
            }
    }

    private func habitSelectionSheet(view: HabitsMainScreen) -> some View {
        HabitSelectionView(
            dependencies: view.dependencies,
            services: view.services,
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

    private func suggestionsSheet(view: HabitsMainScreen) -> some View {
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

    private func habitCreationSheet(view: HabitsMainScreen, draft: HabitDraft) -> some View {
        NavigationStack {
            HabitCreationView(
                viewModel: HabitCreationViewModel(
                    services: view.services,
                    habitMutationService: view.services.habitMutationService,
                    initial: draft
                ),
                dependencies: view.dependencies,
                autoFocusName: true
            )
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    private func inspirationSheet(view: HabitsMainScreen) -> some View {
        HabitInspirationView(
            viewModel: view.dependencies.makeHabitInspirationViewModel(),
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

    private func habitDetailSheet(view: HabitsMainScreen, route: HabitDetailRoute) -> some View {
        HabitDetailView(item: route.item, date: route.date, services: view.services, dependencies: view.dependencies)
            .id(route.id)
            .presentationDetents([.fraction(0.75), .large])
            .presentationDragIndicator(.visible)
    }
}
