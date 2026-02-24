import SwiftUI

extension View {
    func habitsMainSheets(view: HabitsMainScreen) -> some View {
        self
            .sheet(isPresented: view.$showWidgetSetupSheet) {
                widgetSetupSheet(view: view)
            }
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
                PaywallView(context: .habitLimit, factory: view.factory)
            }
            .sheet(isPresented: view.$showStreakDetail) {
                StreakDetailSheet(streakCount: view.streakCountForSheet, factory: view.factory)
            }
    }

    private func widgetSetupSheet(view: HabitsMainScreen) -> some View {
        AuthWidgetSetupView(
            onContinue: {
                view.showWidgetSetupSheet = false
            }
        )
        .presentationDetents([.fraction(0.7)])
        .presentationDragIndicator(.visible)
    }

    private func habitSelectionSheet(view: HabitsMainScreen) -> some View {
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
                factory: view.factory,
                draft: draft,
                autoFocusName: true
            )
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    private func inspirationSheet(view: HabitsMainScreen) -> some View {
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

    private func habitDetailSheet(view: HabitsMainScreen, route: HabitDetailRoute) -> some View {
        HabitDetailView(factory: view.factory, item: route.item, date: route.date)
            .id(route.id)
            .presentationDetents([.fraction(0.75), .large])
            .presentationDragIndicator(.visible)
    }
}
