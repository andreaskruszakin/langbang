import SwiftUI

/// Primary Habits entry screen that connects HabitsMainView to live data/services.
struct HabitsMainScreen: View {
    @StateObject private var vm: HabitsViewModel
    let services: HabitServices
    let dependencies: AppDependencies

    @State private var showListView = false
    @State var showHabitSelection: Bool = false
    @State var showSuggestions: Bool = false
    @State var showInspiration: Bool = false
    @State var suggestionDraft: HabitDraft?
    @State var detailRoute: HabitDetailRoute?
    @State var showPaywall: Bool = false
    @State var showStreakDetail: Bool = false

    @MainActor
    init(services: HabitServices? = nil, dependencies: AppDependencies) {
        let resolved: HabitServices = services ?? HabitServices.live(deps: dependencies)
        _vm = StateObject(wrappedValue: HabitsViewModel(
            services: resolved,
            dependencies: dependencies,
            giftCardManager: dependencies.giftCardOfferManager
        ))
        self.services = resolved
        self.dependencies = dependencies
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
        .task { await vm.onAppear() }
    }

    private var needsTimerTick: Bool {
        vm.mainNeedsTimerTick
    }

    @ViewBuilder
    private func content(now: Date) -> some View {
        let sections = vm.mainRowSectionsSnapshot(now: now)
        let itemsById = vm.mainItemsById
        let titleParts = vm.mainTitleParts(for: vm.selectedDate)

        ZStack {
            HabitsMainView(
                titlePrefix: titleParts.prefix,
                titleSuffix: titleParts.suffix,
                streakCount: vm.loginStreak,
                showStreakDetail: $showStreakDetail,
                activeRows: sections.activeRows,
                completedRows: sections.completedRows,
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

    private func openDetail(for item: HabitInstance) {
        detailRoute = HabitDetailRoute(item: item, date: vm.selectedDate)
    }

    private func handleAddHabitTap() {
        Task {
            switch await vm.addHabitGate() {
            case .selection:
                showHabitSelection = true
            case .paywall:
                showPaywall = true
            }
        }
    }

    var streakCountForSheet: Int {
        vm.loginStreak
    }
}
