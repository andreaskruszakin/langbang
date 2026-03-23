import SwiftUI

/// Primary Habits entry screen that connects HabitsMainView to live data/services.
struct HabitsMainScreen: View {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var accessibilityReduceMotion
    @State private var vm: HabitsViewModel
    let factory: PresentationDependencyFactory

    @State var showWidgetSetupSheet: Bool = false
    @State private var showListView = false
    @State var showHabitSelection: Bool = false
    @State var detailRoute: HabitDetailRoute?
    @State var reflectionsRoute: HabitReflectionsRoute?
    @State var showPaywall: Bool = false
    @State var showStreakDetail: Bool = false
    @State private var completionConfettiHabitId: UUID?
    @State private var completionConfettiTrigger: Int = 0
    private let shouldLoadOnAppear: Bool
    private let completionPillTabBarGap: CGFloat = 14
    private let widgetSheetShownKeyPrefix = "widget_setup_sheet_presented"

    @MainActor
    init(factory: PresentationDependencyFactory) {
        _vm = State(initialValue: factory.habits.makeHabitsViewModel())
        self.factory = factory
        self.shouldLoadOnAppear = true
    }

    @MainActor
    init(factory: PresentationDependencyFactory, viewModel: HabitsViewModel, shouldLoadOnAppear: Bool) {
        _vm = State(initialValue: viewModel)
        self.factory = factory
        self.shouldLoadOnAppear = shouldLoadOnAppear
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
        .task {
            guard shouldLoadOnAppear else { return }
            await vm.onAppear()
        }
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
                now: now,
                titlePrefix: titleParts.prefix,
                titleSuffix: titleParts.suffix,
                streakCount: vm.loginStreak,
                showStreakDetail: $showStreakDetail,
                cardRewardProgress: vm.mainCardRewardProgress,
                activeRows: sections.activeRows,
                completedRows: sections.completedRows,
                confettiHabitId: completionConfettiHabitId,
                confettiTriggerToken: completionConfettiTrigger,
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
                    triggerCompletionConfettiIfNeeded(
                        habitId: item.id,
                        wasCompletedBeforeAction: item.completed
                    )
                }
            )
            .refreshable { vm.refresh() }
            stateOverlay()
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if let celebration = vm.mainCompletionCelebration {
                HabitCompletionPillView(
                    celebration: celebration,
                    onDismiss: {
                        vm.dismissMainCompletionCelebration()
                    },
                    onTap: celebration.showsReflectionCTA
                        ? {
                            vm.dismissMainCompletionCelebration()
                            openReflections(from: celebration)
                        }
                        : nil
                )
                .padding(.horizontal, 16)
                .padding(.bottom, completionPillTabBarGap)
                .transition(
                    accessibilityReduceMotion
                        ? .opacity
                        : .move(edge: .bottom).combined(with: .opacity)
                )
            }
        }
        .animation(
            accessibilityReduceMotion
                ? .easeInOut(duration: 0.18)
                : .spring(response: 0.34, dampingFraction: 0.86),
            value: vm.mainCompletionCelebration?.id
        )
        .sensoryFeedback(.success, trigger: vm.mainCompletionCelebration?.id)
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

    private func openReflections(from celebration: HabitsViewModel.MainCompletionCelebration) {
        guard celebration.showsReflectionCTA else { return }
        guard vm.reflectionGate() == .reflections else { return }
        let itemsById = vm.mainItemsById
        guard let item = itemsById[celebration.habitId] else { return }
        let date = vm.occurrenceDate(for: item)
        reflectionsRoute = HabitReflectionsRoute(item: item, date: date)
    }

    private func triggerCompletionConfettiIfNeeded(
        habitId: UUID,
        wasCompletedBeforeAction: Bool
    ) {
        guard !accessibilityReduceMotion else { return }
        guard !wasCompletedBeforeAction else { return }
        guard vm.mainItemsById[habitId]?.completed == true else { return }
        completionConfettiHabitId = habitId
        completionConfettiTrigger += 1
    }

    var streakCountForSheet: Int {
        vm.loginStreak
    }

    var rewardRevealQuoteBinding: Binding<RewardQuote?> {
        Binding(
            get: { vm.mainRewardRevealQuote },
            set: { newValue in
                if newValue == nil {
                    vm.dismissMainRewardReveal()
                }
            }
        )
    }

    func handleRewardRevealCollected() {
        vm.collectMainRewardReveal()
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

#Preview("Main Home + Celebration") {
    let factory = MockAppContainer()
    let vm = HabitsMainScreen.makePreviewViewModel(factory: factory)
    NavigationStack {
        HabitsMainScreen(factory: factory, viewModel: vm, shouldLoadOnAppear: false)
    }
    .preferredColorScheme(.dark)
}

#Preview("Main Home + Tab Bar Animation") {
    HabitsMainScreenTabBarPreview()
        .preferredColorScheme(.dark)
}

#Preview("Main Home + Reward Reveal") {
    let factory = MockAppContainer()
    let vm = HabitsMainScreen.makePreviewViewModel(
        factory: factory,
        includeCelebration: false,
        rewardProgressValue: 20
    )
    vm.presentMainRewardRevealForPreview()

    return NavigationStack {
        HabitsMainScreen(factory: factory, viewModel: vm, shouldLoadOnAppear: false)
    }
    .preferredColorScheme(.dark)
}

private extension HabitsMainScreen {
    @MainActor
    static func makePreviewViewModel(
        factory: PresentationDependencyFactory,
        includeCelebration: Bool = true,
        rewardProgressValue: Int = 10
    ) -> HabitsViewModel {
        let vm = factory.habits.makeHabitsViewModel()
        let nowItems = previewNowItems()
        let upcomingItems = PreviewHabitData.upcomingItems
        let completedItems = includeCelebration ? PreviewHabitData.completedItems : []
        let activeItems = nowItems + upcomingItems
        let listItems = activeItems + completedItems

        vm.selectedDate = Date()
        vm.nowItems = nowItems
        vm.upcomingItems = upcomingItems
        vm.completedItems = completedItems
        vm.skippedItems = []
        vm.loginStreak = 9
        vm.dayStreak = 14
        vm.hasNoHabits = false
        vm.isLoading = false
        vm.error = nil
        vm.setOrderedCaches(listItems: listItems, activeItems: activeItems)
        vm.refreshMainRowSections(now: Date(), force: true)

        if includeCelebration, let firstActiveHabit = activeItems.first {
            vm.mainCompletionCelebration = previewCelebration(habitId: firstActiveHabit.id)
        }
        vm.setMainCardRewardProgressForPreview(currentValue: rewardProgressValue)

        return vm
    }

    static func previewCelebration(habitId: UUID) -> HabitsViewModel.MainCompletionCelebration {
        .init(
            id: UUID(),
            habitId: habitId,
            icon: "\u{1F525}",
            title: "3 days straight!",
            subtitle: "Tap to reflect",
            showsReflectionCTA: true
        )
    }

    static func previewNowItems() -> [HabitInstance] {
        var items = PreviewHabitData.nowItems
        guard let trackIndex = items.firstIndex(where: { $0.type == .track }) else {
            return items
        }

        if case .reps(_, let total) = items[trackIndex].progress {
            let normalizedTotal = max(total, 1)
            let nearCompletion = max(0, normalizedTotal - 1)
            items[trackIndex].progress = .reps(done: nearCompletion, total: normalizedTotal)
            items[trackIndex].completed = false
            items[trackIndex].skipped = false
        }

        return items
    }
}

private struct HabitsMainScreenTabBarPreview: View {
    private let factory: MockAppContainer
    @State private var selectedTab: Int = MainTab.habits.rawValue
    @State private var vm: HabitsViewModel

    @MainActor
    init() {
        let factory = MockAppContainer()
        self.factory = factory
        _vm = State(
            initialValue: HabitsMainScreen.makePreviewViewModel(
                factory: factory,
                includeCelebration: false
            )
        )
    }

    var body: some View {
        TabView(selection: $selectedTab) {
            NavigationStack {
                HabitsMainScreen(factory: factory, viewModel: vm, shouldLoadOnAppear: false)
            }
            .tabItem { Label("Habits", systemImage: "rectangle.stack.fill") }
            .tag(MainTab.habits.rawValue)

            NavigationStack {
                LeaderboardView(factory: factory)
            }
            .tabItem { Label("Leaderboard", systemImage: "trophy.fill") }
            .tag(MainTab.leaderboard.rawValue)

            NavigationStack {
                ProfileView(factory: factory)
            }
            .tabItem { Label("Profile", systemImage: "person.crop.circle.fill") }
            .tag(MainTab.profile.rawValue)
        }
        .tint(.white)
    }
}
