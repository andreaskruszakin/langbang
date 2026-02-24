import SwiftUI

/// Primary Habits entry screen that connects HabitsMainView to live data/services.
struct HabitsMainScreen: View {
    @Environment(\.scenePhase) private var scenePhase
    @State private var vm: HabitsViewModel
    let factory: PresentationDependencyFactory

    @State var showWidgetSetupSheet: Bool = false
    @State private var showListView = false
    @State var showHabitSelection: Bool = false
    @State var showSuggestions: Bool = false
    @State var showInspiration: Bool = false
    @State var suggestionDraft: HabitDraft?
    @State var detailRoute: HabitDetailRoute?
    @State var showPaywall: Bool = false
    @State var showStreakDetail: Bool = false
    private let widgetSheetShownKeyPrefix = "widget_setup_sheet_presented"

    @MainActor
    init(factory: PresentationDependencyFactory) {
        _vm = State(initialValue: factory.habits.makeHabitsViewModel())
        self.factory = factory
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
            HabitsView(factory: factory)
        }
        .habitsMainSheets(view: self)
        .task { await vm.onAppear() }
        .onAppear {
            presentWidgetSetupIfNeeded()
        }
        .onChange(of: scenePhase) { _, newPhase in
            guard newPhase == .active else { return }
            vm.syncSelectedDateToTodayIfNeeded()
            presentWidgetSetupIfNeeded()
        }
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
                onActionPressDown: { row in
                    vm.playCheckmarkActionSoundIfNeeded(row.actionStyle)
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
        let date = vm.occurrenceDate(for: item)
        detailRoute = HabitDetailRoute(item: item, date: date)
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

    private func presentWidgetSetupIfNeeded() {
        guard factory.system.authStore.isAuthenticated else { return }
        guard let userId = factory.system.authStore.session?.userId else { return }

        let storageKey = "\(widgetSheetShownKeyPrefix).\(userId.uuidString)"
        guard UserDefaults.standard.bool(forKey: storageKey) == false else { return }

        // Mark on presentation to guarantee one-time behavior for this user.
        UserDefaults.standard.set(true, forKey: storageKey)
        showWidgetSetupSheet = true
    }
}
