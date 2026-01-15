import SwiftUI

// MARK: - Constants

private let habitDetailBackground = Color(red: 0.10588, green: 0.10588, blue: 0.1106)

// MARK: - HabitDetailView

/// Main detail view for displaying and interacting with a habit
struct HabitDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject var vm: HabitDetailViewModel
    @State private var isEditing: Bool = false
    @State private var showDeleteConfirm: Bool = false
    @State var showSkipConfirm: Bool = false
    @State var showUndoConfirm: Bool = false
    @State var showEarlyStartConfirm: Bool = false
    @State var earlyStartMessage: String = ""
    @State private var deleteError: String?
    @State private var hasAppearedOnce: Bool = false

    /// Initialize with just IDs (will fetch data)
    init(habitId: UUID, kind: HabitDetailViewModel.HabitKind, date: Date = Date()) {
        let supabase = SupabaseManager.shared
        let feed = SupabaseHabitsFeedService.shared
        _vm = StateObject(wrappedValue: HabitDetailViewModel(
            habitId: habitId,
            kind: kind,
            date: date,
            feedService: feed,
            dataService: SupabaseHabitDetailDataService(habitRepository: supabase.repositoryRegistry.habitRepository),
            progressService: SupabaseHabitDetailProgressService(feed: feed),
            statsService: HabitStatsService(queryService: SupabaseHabitQueryService(
                feed: feed,
                habitRepository: supabase.repositoryRegistry.habitRepository,
                sessionProvider: supabase.authStore
            )),
            cacheService: HabitCacheService(
                disk: .shared,
                sessionProvider: supabase.authStore,
                getFallbackUserId: { AuthSessionManager.lastAuthenticatedUserId() }
            )
        ))
    }
    
    /// Initialize with cached HabitInstance for instant loading
    init(item: HabitInstance, date: Date = Date()) {
        let kind: HabitDetailViewModel.HabitKind = {
            switch item.type {
            case .schedule: return .schedule
            case .timer: return .timer
            case .track: return .track
            }
        }()
        let initialData = HabitDetailViewModel.InitialData(from: item)
        let supabase = SupabaseManager.shared
        let feed = SupabaseHabitsFeedService.shared
        _vm = StateObject(wrappedValue: HabitDetailViewModel(
            habitId: item.id,
            kind: kind,
            date: date,
            initialData: initialData,
            feedService: feed,
            dataService: SupabaseHabitDetailDataService(habitRepository: supabase.repositoryRegistry.habitRepository),
            progressService: SupabaseHabitDetailProgressService(feed: feed),
            statsService: HabitStatsService(queryService: SupabaseHabitQueryService(
                feed: feed,
                habitRepository: supabase.repositoryRegistry.habitRepository,
                sessionProvider: supabase.authStore
            )),
            cacheService: HabitCacheService(
                disk: .shared,
                sessionProvider: supabase.authStore,
                getFallbackUserId: { AuthSessionManager.lastAuthenticatedUserId() }
            )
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
                    
                    HabitStatsRow(momentum: vm.momentumCount, completions: vm.completionsCount)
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
        .alert(vm.isPastDay ? "Skip this habit?" : "Skip this habit today?", isPresented: $showSkipConfirm) {
            Button("Skip", role: .destructive) { vm.skip() }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("Skipping won't affect your momentum streak.")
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
            HabitDetailActionButtons.UndoButton(action: { showUndoConfirm = true })
                .padding(.horizontal, 16).padding(.vertical, 12)
        } else if vm.isPastUncompleted {
            // Past day habit that wasn't completed: show Complete + Skip (no Start)
            // Time window is over, so user can only confirm or skip after the fact
            HabitDetailActionButtons.PastUncompletedActionsView(
                onComplete: { vm.complete() },
                onSkip: { showSkipConfirm = true }
            )
            .padding(.horizontal, 16).padding(.vertical, 12)
        } else if vm.isPaused {
            HabitDetailActionButtons.PausedActionsView(
                onContinue: { vm.resumeFromBreak() },
                onReset: { vm.reset() }
            )
            .padding(.horizontal, 16).padding(.vertical, 12)
        } else if isScheduleOrTimerActive {
            // Schedule/timer that HAS been started: show Pause + Reset
            HabitDetailActionButtons.ActiveActionsView(
                onPause: { vm.takeBreak() },
                onReset: { vm.reset() }
            )
            .padding(.horizontal, 16).padding(.vertical, 12)
        } else if isScheduleOrTimerUpcoming {
            // Schedule/timer that has NOT been started: show Start + Skip
            // This check MUST come before vm.isActive to prevent "Complete" flicker
            HabitDetailActionButtons.UpcomingActionsView(
                onStart: { handleStartTap() },
                onSkip: { showSkipConfirm = true }
            )
            .padding(.horizontal, 16).padding(.vertical, 12)
        } else if vm.isActive || vm.kind == .track {
            // Active track habits or other active habits: show Complete + Skip
            HabitPrimaryActions(
                kind: vm.kind,
                isActive: true,
                onStart: { vm.start() },
                onComplete: { vm.complete() },
                onSkip: { showSkipConfirm = true }
            )
            .padding(.horizontal, 16).padding(.vertical, 12)
        } else {
            // Fallback for other upcoming habits
            HabitDetailActionButtons.UpcomingActionsView(
                onStart: { handleStartTap() },
                onSkip: { showSkipConfirm = true }
            )
            .padding(.horizontal, 16).padding(.vertical, 12)
        }
    }
    
    // MARK: - Start Handler
    
    func handleStartTap() {
        guard vm.kind == .schedule,
              let fromTime = vm.scheduleFromTime, !fromTime.isEmpty else {
            vm.start()
            return
        }
        
        let cal = Calendar.current
        let now = Date()
        let dayComponents = cal.dateComponents([.year, .month, .day], from: vm.date)
        let parts = fromTime.split(separator: ":")
        
        guard parts.count >= 2,
              let hour = Int(parts[0]),
              let minute = Int(parts[1]) else {
            vm.start()
            return
        }
        
        var components = dayComponents
        components.hour = hour
        components.minute = minute
        components.second = 0
        
        guard let scheduledStart = cal.date(from: components) else {
            vm.start()
            return
        }
        
        if now < scheduledStart {
            let diff = scheduledStart.timeIntervalSince(now)
            earlyStartMessage = "This habit starts in \(formatTimeUntil(diff)). Start now?"
            showEarlyStartConfirm = true
        } else {
            vm.start()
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
    HabitDetailView(habitId: UUID(), kind: .schedule)
}
