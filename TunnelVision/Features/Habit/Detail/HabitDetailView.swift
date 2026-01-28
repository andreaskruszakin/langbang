import SwiftUI

// MARK: - Constants

private let habitDetailBackground = Color(red: 0.10588, green: 0.10588, blue: 0.1106)

// MARK: - HabitDetailView

/// Main detail view for displaying and interacting with a habit
struct HabitDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @State var vm: HabitDetailViewModel
    private let dependencies: AppDependencies
    @State private var isEditing: Bool = false
    @State private var showDeleteConfirm: Bool = false
    @State private var showUndoConfirm: Bool = false
    @State private var showEarlyStartConfirm: Bool = false
    @State private var showEndEarlyConfirm: Bool = false
    @State private var earlyStartMessage: String = ""
    @State private var deleteError: String?
    @State private var hasAppearedOnce: Bool = false
    @State private var showBreakSheet: Bool = false
    @State private var showDisableSheet: Bool = false

    /// Initialize with just IDs (will fetch data)
    @MainActor
    init(
        habitId: UUID,
        kind: HabitDetailViewModel.HabitKind,
        date: Date = Date(),
        services: HabitServices? = nil,
        dependencies: AppDependencies
    ) {
        self.dependencies = dependencies
        _ = services ?? HabitServices.live(deps: dependencies)
        _vm = State(initialValue: HabitDetailViewModel(
            habitId: habitId,
            kind: kind,
            date: date,
            habitFacade: dependencies.habitFacade,
            systemServices: dependencies.systemServicesBundle,
            giftCardManager: dependencies.giftCardOfferManager
        ))
    }
    
    /// Initialize with cached HabitInstance for instant loading
    @MainActor
    init(item: HabitInstance, date: Date = Date(), services: HabitServices? = nil, dependencies: AppDependencies) {
        self.dependencies = dependencies
        let kind: HabitDetailViewModel.HabitKind = {
            switch item.type {
            case .schedule: return .schedule
            case .timer: return .timer
            case .track: return .track
            }
        }()
        let initialData = HabitDetailViewModel.InitialData(from: item)
        _ = services ?? HabitServices.live(deps: dependencies)
        _vm = State(initialValue: HabitDetailViewModel(
            habitId: item.id,
            kind: kind,
            date: date,
            initialData: initialData,
            habitFacade: dependencies.habitFacade,
            systemServices: dependencies.systemServicesBundle,
            giftCardManager: dependencies.giftCardOfferManager
        ))
    }

    // MARK: - Body
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    heroSection
                    
                    if hasProgressToShow {
                        HabitProgressCard(
                            progress: vm.isCompleted ? 1.0 : vm.progressFraction,
                            progressLabel: progressLabel,
                            kind: progressCardKind,
                            isCompleted: vm.isCompleted,
                            isSkipped: vm.isSkipped,
                            isPaused: vm.isPaused,
                            isPastUncompleted: vm.isPastUncompleted,
                            breakDurationText: vm.breakDurationText,
                            isMutating: vm.isMutating,
                            onValueChanged: vm.kind == .track ? { vm.updateTrackProgress(to: $0) } : nil
                        )
                    }
                    
                    StatsRow(
                        leftValue: vm.momentumCount,
                        leftLabel: "Momentum",
                        leftIcon: "bolt.fill",
                        leftTooltip: (
                            title: "What is Momentum",
                            description: "Momentum reflects how consistently you return to this habit. It rises when you practice and only decreases after a day of inactivity."
                        ),
                        rightValue: vm.completionsCount,
                        rightLabel: "Completions",
                        rightIcon: "sparkle",
                        rightTooltip: (
                            title: "What are Completions",
                            description: "Completions show how many times you've done this habit in total. It's a simple count of every time you showed up."
                        )
                    )
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16)
                .padding(.top, 16)
                .padding(.bottom, 100) // Extra padding for bottom action buttons
                .contentShape(Rectangle())
            }
            .background(habitDetailBackground.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbarContent }
            .transaction { if !hasAppearedOnce { $0.animation = nil; $0.disablesAnimations = true } }
            .onAppear {
                vm.onAppear()
                vm.checkBreakExpiration() // Auto-resume if break expired while away
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { hasAppearedOnce = true }
            }
            .onDisappear { vm.onDisappear() }
            .safeAreaInset(edge: .bottom) { bottomActions }
        }
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
        .preferredColorScheme(.dark)
        .sheet(isPresented: $isEditing, onDismiss: { vm.refreshAfterEdit() }) {
            EditHabitSheet(
                habitId: vm.habitId,
                kind: vm.kind,
                title: vm.title,
                emoji: vm.emoji,
                recurrenceDays: vm.recurrenceDays,
                dependencies: dependencies,
                showDeleteConfirm: $showDeleteConfirm,
                deleteError: $deleteError,
                onDeleted: { isEditing = false; dismiss() },
                onSaved: { isEditing = false }
            )
        }
        .alert("Delete Failed", isPresented: Binding(
            get: { deleteError != nil },
            set: { if !$0 { deleteError = nil } }
        )) {
            Button("OK") { deleteError = nil }
        } message: {
            Text(deleteError ?? "Unknown error")
        }
        .alert("Undo this action?", isPresented: $showUndoConfirm) {
            Button("Undo", role: .destructive) { vm.undo() }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text(vm.isSkipped ? "This will mark the habit as not skipped." : "This will mark the habit as not completed.")
        }
        .alert("Start now?", isPresented: $showEarlyStartConfirm) {
            Button("Yes") { vm.start() }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text(earlyStartMessage)
        }
        .alert("Complete early?", isPresented: $showEndEarlyConfirm) {
            Button("Complete early", role: .destructive) { vm.complete() }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("This will complete the habit now and end the session early.")
        }
        .sheet(isPresented: $showBreakSheet) {
            TakeBreakSheet { minutes in
                vm.takeBreak(minutes: minutes)
            }
        }
        .sheet(isPresented: $showDisableSheet) {
            DisableHabitSheet(
                onDisableForDays: { days in
                    vm.disableForDays(days)
                },
                onDisableIndefinitely: {
                    vm.disableIndefinitely()
                }
            )
        }
    }

    // MARK: - Hero Section
    
    private var heroSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                if !vm.emoji.isEmpty {
                    Text(vm.emoji).font(.title)
                }
                Text(vm.title)
                    .font(.title).bold()
                    .lineLimit(2)
                    .strikethrough(vm.isCompleted, color: .gray)
                    .foregroundStyle(vm.isCompleted ? .gray : .white)
            }
            if !vm.habitDescription.isEmpty {
                Text(vm.habitDescription)
                    .font(.subheadline)
                    .foregroundStyle(.gray)
                    .lineLimit(3)
            }
        }
    }
    
    // MARK: - Bottom Actions
    
    @ViewBuilder
    private var bottomActions: some View {
        if !vm.isFutureDay {
            VStack(spacing: 0) {
                // Top fade gradient for smooth blend
                LinearGradient(
                    colors: [habitDetailBackground.opacity(0), habitDetailBackground],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 20)
                
                bottomActionContent
                    .background(habitDetailBackground)
            }
            .frame(maxWidth: .infinity)
            // Disable animations during initial load to prevent slide-in effect
            .transaction { transaction in
                if !hasAppearedOnce {
                    transaction.animation = nil
                    transaction.disablesAnimations = true
                }
            }
        }
    }
    
    @ViewBuilder
    private var bottomActionContent: some View {
        if vm.isCompleted || vm.isSkipped {
            HabitSecondaryActions(actions: [
                HabitSecondaryAction(
                    title: "Undo",
                    action: { showUndoConfirm = true }
                )
            ])
                .padding(.horizontal, 16).padding(.vertical, 12)
        } else if vm.isPastUncompleted {
            // Past day habit that wasn't completed: show Complete + Disable (no Start)
            // Time window is over, so user can only confirm or disable after the fact
            HabitDetailActionButtons.PastUncompletedActionsView(
                onComplete: { vm.complete() },
                onDisable: { showDisableSheet = true }
            )
            .padding(.horizontal, 16).padding(.vertical, 12)
        } else if vm.isPaused {
            if isScheduleHabit {
                HabitDetailActionButtons.PausedScheduleActionsView(
                    onContinue: { vm.resumeFromBreak() },
                    onEndEarly: { showEndEarlyConfirm = true }
                )
                .padding(.horizontal, 16).padding(.vertical, 12)
            } else {
                HabitDetailActionButtons.PausedActionsView(
                    onContinue: { vm.resumeFromBreak() },
                    onReset: { vm.reset() }
                )
                .padding(.horizontal, 16).padding(.vertical, 12)
            }
        } else if isScheduleOrTimerActive {
            // Schedule/timer that HAS been started: show Take a break + Complete early (schedule) or Reset (timer)
            if isScheduleHabit {
                HabitDetailActionButtons.ActiveScheduleActionsView(
                    onTakeBreak: { showBreakSheet = true },
                    onEndEarly: { showEndEarlyConfirm = true }
                )
                .padding(.horizontal, 16).padding(.vertical, 12)
            } else {
                HabitDetailActionButtons.ActiveActionsView(
                    onTakeBreak: { showBreakSheet = true },
                    onReset: { vm.reset() }
                )
                .padding(.horizontal, 16).padding(.vertical, 12)
            }
        } else if isScheduleOrTimerUpcoming {
            // Schedule/timer that has NOT been started: show Start + Disable
            // This check MUST come before vm.isActive to prevent "Complete" flicker
            HabitDetailActionButtons.UpcomingActionsView(
                onStart: { handleStartTap() },
                onDisable: { showDisableSheet = true },
                startTitle: vm.startActionTitle
            )
            .padding(.horizontal, 16).padding(.vertical, 12)
        } else if vm.isActive || vm.kind == .track {
            // Active track habits or other active habits: show Complete + Disable
            HabitPrimaryActions(
                kind: vm.kind,
                isActive: true,
                onStart: { vm.start() },
                onComplete: { vm.complete() },
                onDisable: { showDisableSheet = true }
            )
            .padding(.horizontal, 16).padding(.vertical, 12)
        } else {
            // Fallback for other upcoming habits
            HabitDetailActionButtons.UpcomingActionsView(
                onStart: { handleStartTap() },
                onDisable: { showDisableSheet = true },
                startTitle: vm.startActionTitle
            )
            .padding(.horizontal, 16).padding(.vertical, 12)
        }
    }
    
    // MARK: - Start Handler
    
    func handleStartTap() {
        switch vm.determineStartAction() {
        case .startImmediately:
            vm.start()
        case .confirmEarlyStart(let message):
            earlyStartMessage = message
            showEarlyStartConfirm = true
        }
    }

    // MARK: - Toolbar
    
    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button { dismiss() } label: {
                Image(systemName: "chevron.down")
                    .font(.system(size: 12, weight: .bold))
            }
        }
        ToolbarItemGroup(placement: .topBarTrailing) {
            Button(action: { isEditing = true }) {
                HStack(spacing: 6) {
                    Image(systemName: "pencil")
                        .font(.system(size: 12, weight: .medium))
                    Text("Edit  ")
                        .font(.system(size: 14, weight: .medium))
                }
            }
            .accessibilityLabel("Edit")
        }
    }
}

// MARK: - Preview

#Preview {
    HabitDetailView(habitId: UUID(), kind: .schedule, dependencies: AppDependencies())
}
