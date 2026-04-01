import SwiftUI

// MARK: - Constants

private let habitDetailBackground = Color(red: 0.10588, green: 0.10588, blue: 0.1106)

// MARK: - HabitDetailView

/// Main detail view for displaying and interacting with a habit
struct HabitDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @State var vm: HabitDetailViewModel
    private let factory: PresentationDependencyFactory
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
    @State private var showFreePlanSheet: Bool = false
    @State private var showPaywall: Bool = false
    @State private var showBuddyInviteSheet: Bool = false

    /// Initialize with just IDs (will fetch data)
    @MainActor
    init(
        factory: PresentationDependencyFactory,
        habitId: UUID,
        kind: HabitDetailViewModel.HabitKind,
        date: Date = Date.now
    ) {
        self.factory = factory
        _vm = State(initialValue: factory.habits.makeHabitDetailViewModel(habitId: habitId, kind: kind, date: date))
    }
    
    /// Initialize with cached HabitInstance for instant loading
    @MainActor
    init(factory: PresentationDependencyFactory, item: HabitInstance, date: Date = Date.now) {
        self.factory = factory
        _vm = State(initialValue: factory.habits.makeHabitDetailViewModel(item: item, date: date))
    }

    // MARK: - Body
    
    var body: some View {
        NavigationStack {
            ZStack(alignment: .top) {
                habitDetailBackground.ignoresSafeArea()
                if let accentColor = vm.visionColorHex.flatMap(ColorHex.fromHex) {
                    TopAccentGlow(color: accentColor)
                }
                GeometryReader { proxy in
                    ScrollView(.vertical) {
                        VStack(alignment: .leading, spacing: 16) {
                            heroSection

                            if shouldShowHealthSummaryCard {
                                HabitHealthSummaryCard(
                                    metricTitle: healthSummaryMetricTitle,
                                    valueText: healthSummaryValueText,
                                    unitText: healthSummaryUnitText,
                                    progress: healthSummaryProgress
                                )
                            } else if hasProgressToShow {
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

                            HabitMomentumView(display: vm.momentumDisplay)

                            if shouldShowBuddyPrompt {
                                HabitBuddyUpPromptCard {
                                    showBuddyInviteSheet = true
                                }
                            }

                            if let insightText = vm.insightText, vm.insightAvailability == .available {
                                HabitInsightCard(text: insightText)
                                    .transition(.scale(scale: 0.92).combined(with: .opacity))
                            }

                            HabitInsightsSection(
                                display: vm.insightsDisplay,
                                isPremium: vm.isPremium,
                                onUpgradeTap: { showFreePlanSheet = true }
                            )
                        }
                        .frame(width: max(0, proxy.size.width - 32), alignment: .leading)
                        .padding(.horizontal, 16)
                        .padding(.top, 16)
                        .padding(.bottom, contentBottomPadding)
                        .contentShape(Rectangle())
                        .animation(.easeOut(duration: 0.45), value: vm.insightText != nil && vm.insightAvailability == .available)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbarContent }
            .transaction { if !hasAppearedOnce { $0.animation = nil; $0.disablesAnimations = true } }
            .onAppear {
                vm.onAppear()
                vm.checkBreakExpiration() // Auto-resume if break expired while away
                Task { @MainActor in
                    try? await Task.sleep(for: .seconds(0.25))
                    hasAppearedOnce = true
                }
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
                isSharedHabit: vm.isSharedHabit,
                factory: factory,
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
        .sheet(isPresented: $showBuddyInviteSheet) {
            HabitBuddyInviteSheet(
                habitTitle: vm.title,
                existingBuddy: (vm.currentInstance?.friends ?? vm.initialData?.instance?.friends ?? []).first,
                friendsService: factory.profile.friendsServiceProtocol,
                onInvited: { invitedFriend in
                    Task { @MainActor in
                        await vm.inviteBuddy(invitedFriend)
                    }
                }
            )
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showFreePlanSheet) {
            FreePlanSheetView(
                memberSinceDate: vm.memberSinceDate,
                onTryForFree: {
                    showFreePlanSheet = false
                    Task { @MainActor in
                        try? await Task.sleep(for: .seconds(0.3))
                        showPaywall = true
                    }
                }
            )
            .presentationDetents([.fraction(0.8)])
            .presentationDragIndicator(.visible)
            .presentationBackground(.clear)
        }
        .fullScreenCover(isPresented: $showPaywall) {
            PaywallView(context: .generic, factory: factory)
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

    private var shouldShowBuddyPrompt: Bool {
        vm.isViewerOwner && !vm.isSharedHabit
    }

    private var contentBottomPadding: CGFloat {
        if vm.isFutureDay {
            return 24
        }
        if vm.isCompleted || vm.isSkipped {
            return 148
        }
        return 170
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
            Button("Dismiss", systemImage: "chevron.down", action: { dismiss() })
                .font(.system(size: 12, weight: .bold))
                .labelStyle(.iconOnly)
        }
        ToolbarItemGroup(placement: .topBarTrailing) {
            if vm.canShowOwnerManagementActions {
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
}

private struct HabitHealthSummaryCard: View {
    let metricTitle: String
    let valueText: String
    let unitText: String
    let progress: Double
    @State private var animatedProgress: Double = 0
    @State private var hasAnimatedIn = false

    private var clampedProgress: Double {
        min(1, max(0, progress))
    }

    var body: some View {
        HStack(spacing: 14) {
            appleHealthIcon

            Text(metricTitle)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(.white.opacity(0.9))
                .lineLimit(1)
                .truncationMode(.tail)
                .layoutPriority(0)

            Spacer(minLength: 8)

            HStack(spacing: 12) {
                Text("\(valueText) \(unitText)")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .layoutPriority(1)

                healthRing
            }
            .layoutPriority(2)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 18)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(white: 0.12),
                            Color(white: 0.09),
                            Color(white: 0.07)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(Color.white.opacity(0.06), lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .onAppear {
            animatedProgress = 0
            hasAnimatedIn = false
            Task { @MainActor in
                withAnimation(.easeOut(duration: 0.8)) {
                    animatedProgress = clampedProgress
                }
                hasAnimatedIn = true
            }
        }
        .onChange(of: clampedProgress) { _, newValue in
            guard hasAnimatedIn else { return }
            withAnimation(.smooth(duration: 0.35)) {
                animatedProgress = newValue
            }
        }
    }

    private var healthRing: some View {
        Gauge(value: animatedProgress) {
            EmptyView()
        } currentValueLabel: {
            EmptyView()
        }
        .gaugeStyle(.accessoryCircularCapacity)
        .tint(.white)
        .labelsHidden()
        // accessoryCircularCapacity has a strong intrinsic size;
        // scale it down explicitly, then constrain layout footprint.
        .scaleEffect(0.44)
        .frame(width: 18, height: 18)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Health progress \(Int((animatedProgress * 100).rounded())) percent")
    }

    private var appleHealthIcon: some View {
        RoundedRectangle(cornerRadius: 6, style: .continuous)
            .fill(.white)
            .frame(width: 18, height: 18)
            .overlay(alignment: .topTrailing) {
                Image(systemName: "heart.fill")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 8, height: 7)
                    .foregroundStyle(Color(red: 1.0, green: 0.31, blue: 0.53))
                    .padding(.top, 3)
                    .padding(.trailing, 3)
            }
    }
}

// MARK: - Insight Card

private struct HabitInsightCard: View {
    let text: AttributedString
    @State private var isVisible: Bool = false
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                Image(systemName: "sparkles")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [.white.opacity(0.9), .white.opacity(0.7)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .symbolEffect(.bounce.up, value: isVisible)
                
                Text("Insights")
                    .font(.system(.footnote, weight: .semibold))
            }
            .foregroundStyle(.white.opacity(0.9))
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Color(white: 0.2).opacity(0.4), in: Capsule())
            .overlay(
                Capsule()
                    .strokeBorder(
                        LinearGradient(
                            colors: [.white.opacity(0.3), .white.opacity(0.1)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.5
                    )
            )
            .opacity(isVisible ? 1 : 0)
            .offset(y: isVisible ? 0 : 5)
            .animation(.easeOut(duration: 0.4).delay(0.1), value: isVisible)

            Text(text)
                .font(.system(.callout, weight: .medium))
                .foregroundStyle(.white.opacity(0.8))
                .lineSpacing(4)
                .blur(radius: isVisible ? 0 : 6)
                .opacity(isVisible ? 1 : 0)
                .offset(y: isVisible ? 0 : 4)
                .animation(.easeOut(duration: 0.5).delay(0.2), value: isVisible)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            ZStack {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(white: 0.12),
                                Color(white: 0.09),
                                Color(white: 0.07)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            }
        }
        .overlay {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(.white.opacity(0.08), lineWidth: 1)
        }
        // Container Entry
        .scaleEffect(isVisible ? 1 : 0.96)
        .opacity(isVisible ? 1 : 0)
        .onAppear {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.8, blendDuration: 0)) {
                isVisible = true
            }
        }
    }
}

// MARK: - Preview

#Preview {
    let factory = MockAppContainer()
    HabitDetailView(factory: factory, habitId: UUID(), kind: HabitDetailViewModel.HabitKind.schedule)
}

#Preview("Insight Card") {
    ZStack {
        habitDetailBackground.ignoresSafeArea()
        HabitInsightCard(
            text: (try? AttributedString(markdown: "You’ve hit your weekly target **21 times** with a **five‑week streak**, and you’re halfway to your annual goal. Keep the momentum going."))
                ?? AttributedString("You’ve hit your weekly target 21 times with a five‑week streak, and you’re halfway to your annual goal.")
        )
        .padding(16)
    }
    .preferredColorScheme(.dark)
}
