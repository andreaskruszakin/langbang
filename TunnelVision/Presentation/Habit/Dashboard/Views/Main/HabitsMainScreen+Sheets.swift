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
            .sheet(item: view.$detailRoute) { route in
                habitDetailSheet(view: view, route: route)
            }
            .sheet(item: view.$reflectionsRoute) { route in
                habitReflectionsSheet(route: route, factory: view.factory)
            }
            .fullScreenCover(item: view.rewardRevealQuoteBinding) { quote in
                rewardRevealSheet(view: view, quote: quote)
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
        NewHabitDiscoverySheet(factory: view.factory)
            .presentationDetents([.fraction(1.0)])
            .presentationDragIndicator(.hidden)
            .ignoresSafeArea(.container, edges: .top)
    }

    private func habitDetailSheet(view: HabitsMainScreen, route: HabitDetailRoute) -> some View {
        HabitDetailView(factory: view.factory, item: route.item, date: route.date)
            .id(route.id)
            .presentationDetents([.fraction(0.75), .large])
            .presentationDragIndicator(.visible)
    }

    private func habitReflectionsSheet(route: HabitReflectionsRoute, factory: PresentationDependencyFactory) -> some View {
        NavigationStack {
            HabitReflectionDesignView(
                viewModel: factory.habits.makeHabitReflectionDesignViewModel(habit: route.item)
            )
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    private func rewardRevealSheet(view: HabitsMainScreen, quote: RewardQuote) -> some View {
        RewardCardRevealView(quote: quote) {
            view.handleRewardRevealCollected()
        }
        .interactiveDismissDisabled()
    }
}
