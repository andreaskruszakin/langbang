import SwiftUI

/// Primary Habits entry screen that connects HabitsMainView to live data/services.
struct HabitsMainScreen: View {
    @StateObject private var vm: HabitsViewModel
    let services: HabitServices
    let dependencies: AppDependencies

    @State private var showListView = false
    @State var showHabitSelection: Bool = false
    @State var showSuggestions: Bool = false
    @State var suggestionDraft: HabitDraft?
    @State var detailRoute: HabitDetailRoute?
    @State var showPaywall: Bool = false
    @State var showStreakDetail: Bool = false

    @MainActor
    init(services: HabitServices? = nil, dependencies: AppDependencies? = nil) {
        let deps = dependencies ?? AppDependencies()
        let resolved: HabitServices = services ?? HabitServices.live(deps: deps)
        _vm = StateObject(wrappedValue: HabitsViewModel(
            services: resolved,
            dependencies: deps,
            giftCardManager: deps.giftCardOfferManager
        ))
        self.services = resolved
        self.dependencies = deps
    }

    var body: some View {
        Group {
            if needsTimerTick {
                TimelineView(.periodic(from: Date(), by: 1.0)) { context in
                    content(now: context.date)
                }
            } else {
                content(now: Date())
            }
        }
        .navigationDestination(isPresented: $showListView) {
            HabitsView(services: services, dependencies: dependencies)
        }
        .habitsMainSheets(view: self)
        .onAppear { vm.onAppear() }
    }

    private var needsTimerTick: Bool {
        vm.listItems.contains { item in
            guard !item.completed, !item.skipped else { return false }
            guard item.hasBeenStarted else { return false }
            return item.type == .timer || item.type == .schedule
        }
    }

    @ViewBuilder
    private func content(now: Date) -> some View {
        let dayKey = vm.dayKeyProvider.dayKey(for: vm.selectedDate, timeZone: nil)
        let activeItems = vm.orderedActiveItems
        let completedItems = vm.completedStackItems
        let rows = HabitsMainRowMapper.rows(active: activeItems, completed: completedItems, dayKey: dayKey, now: now)
        let itemsById = Dictionary(uniqueKeysWithValues: (activeItems + completedItems).map { ($0.id, $0) })
        let titleParts = mainTitleParts(for: vm.selectedDate)

        ZStack {
            HabitsMainView(
                titlePrefix: titleParts.prefix,
                titleSuffix: titleParts.suffix,
                streakCount: vm.loginStreak,
                showStreakDetail: $showStreakDetail,
                rows: rows,
                onMenuTap: { showListView = true },
                onAddTap: { handleAddHabitTap() },
                onRowTap: { row in
                    guard let item = itemsById[row.id] else { return }
                    openDetail(for: item)
                },
                onActionTap: { row in
                    guard let item = itemsById[row.id] else { return }
                    vm.handleMainAction(for: item)
                }
            )
            .refreshable { vm.refresh() }
            stateOverlay()
        }
        .appBackground()
    }

    @ViewBuilder
    private func stateOverlay() -> some View {
        if vm.isLoading && vm.listItems.isEmpty {
            HabitsLoadingView()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if let error = vm.error, vm.listItems.isEmpty {
            HabitsErrorView(message: error) { vm.refresh() }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if vm.hasNoHabits {
            HabitsEmptyView { handleAddHabitTap() }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func mainTitleParts(for date: Date) -> (prefix: String, suffix: String) {
        let calendar = Date.tv_calendar
        let suffix = ", \(date.toMonthDayString())"
        if calendar.isDateInToday(date) { return ("Today", suffix) }
        if calendar.isDateInYesterday(date) { return ("Yesterday", suffix) }
        if calendar.isDateInTomorrow(date) { return ("Tomorrow", suffix) }
        return (date.toMonthDayString(), "")
    }

    private func openDetail(for item: HabitInstance) {
        detailRoute = HabitDetailRoute(item: item, date: vm.selectedDate)
    }

    private func handleAddHabitTap() {
        Task {
            let habitCount = await dependencies.subscriptionManager.fetchHabitCount()
            await MainActor.run {
                if dependencies.subscriptionManager.canCreateHabit(currentCount: habitCount) {
                    showHabitSelection = true
                } else {
                    showPaywall = true
                }
            }
        }
    }

    var streakCountForSheet: Int {
        vm.loginStreak
    }
}
