import SwiftUI

// MARK: - Constants

private let habitDetailBackground = Color(red: 0.10588, green: 0.10588, blue: 0.1106)

// MARK: - HabitDetailView

struct HabitDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var vm: HabitDetailViewModel
    @State private var isEditing: Bool = false
    @State private var showDeleteConfirm: Bool = false
    @State private var showSkipConfirm: Bool = false
    @State private var deleteError: String?

    /// Initialize with just IDs (will fetch data)
    init(habitId: UUID, kind: HabitDetailViewModel.HabitKind, date: Date = Date()) {
        _vm = StateObject(wrappedValue: HabitDetailViewModel(habitId: habitId, kind: kind, date: date))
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
        _vm = StateObject(wrappedValue: HabitDetailViewModel(
            habitId: item.id,
            kind: kind,
            date: date,
            initialData: initialData
        ))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    // Hero section: emoji + title + description
                    heroSection
                    
                    // Progress card (if applicable)
                    if hasProgressToShow {
                        HabitProgressCard(
                            progress: vm.isCompleted ? 1.0 : vm.progressFraction,
                            progressLabel: progressLabel,
                            kind: progressCardKind,
                            isCompleted: vm.isCompleted,
                            isSkipped: vm.isSkipped,
                            isPaused: vm.isPaused,
                            breakDurationText: vm.breakDurationText,
                            isMutating: vm.isMutating,
                            onValueChanged: vm.kind == .track ? { newValue in
                                vm.updateTrackProgress(to: newValue)
                            } : nil
                        )
                    }
                    
                    // Stats row: Momentum & Completions
                    HabitStatsRow(
                        momentum: vm.momentumCount,
                        completions: vm.completionsCount
                    )
                }
                .padding(.horizontal, 16)
                .padding(.top, 16)
                .padding(.bottom, 24)
            }
            .background(habitDetailBackground.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbarContent }
            .onAppear { vm.onAppear() }
            .onDisappear { vm.onDisappear() }
            // Pin the primary actions to the bottom, only when not a future day
            .safeAreaInset(edge: .bottom) {
                if !vm.isFutureDay {
                    VStack(spacing: 0) {
                        if vm.isCompleted || vm.isSkipped {
                            // Undo button for completed or skipped habits
                            undoButton
                                .padding(.horizontal, 16)
                                .padding(.vertical, 12)
                        } else if vm.isPaused {
                            // Continue from break + Reset buttons
                            pausedActionsView
                                .padding(.horizontal, 16)
                                .padding(.vertical, 12)
                        } else if vm.isActive && (vm.kind == .timer || vm.kind == .schedule) {
                            // Active timer/schedule: Pause + Reset buttons
                            activeActionsView
                                .padding(.horizontal, 16)
                                .padding(.vertical, 12)
                        } else if vm.isActive {
                            // Active habit: Complete + Skip buttons
                            HabitPrimaryActions(
                                kind: vm.kind,
                                isActive: vm.isActive,
                                onStart: { vm.start() },
                                onComplete: { vm.complete() },
                                onSkip: { showSkipConfirm = true }
                            )
                            .padding(.horizontal, 16)
                            .padding(.vertical, 12)
                        } else {
                            // Upcoming habit: Start button + Skip today
                            upcomingActionsView
                                .padding(.horizontal, 16)
                                .padding(.vertical, 12)
                        }
                    }
                }
            }
        }
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
        .preferredColorScheme(.dark)
        .sheet(isPresented: $isEditing, onDismiss: {
            vm.refreshAll()
        }) {
            EditHabitSheet(
                habitId: vm.habitId,
                kind: vm.kind,
                title: vm.title,
                emoji: vm.emoji,
                recurrenceDays: vm.recurrenceDays,
                showDeleteConfirm: $showDeleteConfirm,
                deleteError: $deleteError,
                onDeleted: {
                    isEditing = false
                    dismiss()
                },
                onSaved: {
                    isEditing = false
                }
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
        .alert("Skip this habit today?", isPresented: $showSkipConfirm) {
            Button("Skip", role: .destructive) {
                vm.skip()
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("Skipping won't affect your momentum streak.")
        }
    }

    // MARK: - Hero Section
    
    private var heroSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                // Emoji
                if !vm.emoji.isEmpty {
                    Text(vm.emoji)
                        .font(.title)
                }
                
                // Title (with strikethrough when completed)
                Text(vm.title)
                    .font(.title).bold()
                    .lineLimit(2)
                    .strikethrough(vm.isCompleted, color: .gray)
                    .foregroundStyle(vm.isCompleted ? .gray : .white)
            }
            
            // Description placeholder (can be populated from DB)
            if !vm.habitDescription.isEmpty {
                Text(vm.habitDescription)
                    .font(.subheadline)
                .foregroundStyle(.gray)
                    .lineLimit(3)
        }
    }
    }
    
    // MARK: - Progress Helpers
    
    /// Whether to show the progress card (track with goals, timer, schedule)
    private var hasProgressToShow: Bool {
        switch vm.kind {
        case .track:
            // Show when goal > 1, or when the instance reports a total > 1
            if vm.trackGoalValue > 1 { return true }
            if let inst = vm.currentInstance, case .reps(_, let total) = inst.progress, total > 1 { return true }
            return false
        case .timer, .schedule:
            return true
        }
    }
    
    /// Determines the kind of progress card to show
    private var progressCardKind: ProgressCardKind {
        switch vm.kind {
        case .track:
            return .track(maxValue: vm.trackGoalValue)
        case .schedule:
            // Convert schedule times to Date for live countdown
            if let (startDate, endDate, startLabel, endLabel) = scheduleTimeRange() {
                return .schedule(
                    startTime: startDate,
                    endTime: endDate,
                    startLabel: startLabel,
                    endLabel: endLabel
                )
            } else {
                // Schedule times not loaded yet - show simple progress
                return .simple
            }
        case .timer:
            // For timer, check if started and calculate actual remaining time
            guard let instance = vm.currentInstance,
                  case .time(let total, _) = instance.progress else {
                return .timer(
                    isStarted: false,
                    totalSeconds: 0,
                    remainingSeconds: 0,
                    startLabel: "",
                    endLabel: ""
                )
            }
            
            let isStarted = instance.startAt != nil
            let actualRemaining: TimeInterval
            
            if let startAt = instance.startAt {
                // Calculate real remaining based on when timer started
                let elapsed = Date().timeIntervalSince(startAt)
                actualRemaining = max(0, total - elapsed)
            } else {
                // Not started yet - full duration remains
                actualRemaining = total
            }
            
            return .timer(
                isStarted: isStarted,
                totalSeconds: total,
                remainingSeconds: actualRemaining,
                startLabel: vm.windowStart,
                endLabel: vm.windowEnd
            )
        }
    }
    
    /// Convert schedule from/to strings to actual Date objects for the selected date
    /// Returns nil if schedule times aren't loaded yet
    private func scheduleTimeRange() -> (start: Date, end: Date, startLabel: String, endLabel: String)? {
        // Use scheduleFromTime/scheduleToTime which are loaded from the database
        guard let fromTime = vm.scheduleFromTime, !fromTime.isEmpty,
              let toTime = vm.scheduleToTime, !toTime.isEmpty else {
            return nil
        }
        
        // Use the selected date (vm.date), not today, so past days show correct schedule
        let selectedDate = vm.date
        let cal = Calendar.current
        let dayComponents = cal.dateComponents([.year, .month, .day], from: selectedDate)
        
        func makeDate(from timeString: String, dayOffset: Int = 0) -> Date? {
            let parts = timeString.split(separator: ":")
            guard parts.count >= 2,
                  let hour = Int(parts[0]),
                  let minute = Int(parts[1]) else {
                return nil
            }
            var components = dayComponents
            components.day = (components.day ?? 0) + dayOffset
            components.hour = hour
            components.minute = minute
            components.second = 0
            return cal.date(from: components)
        }
        
        guard let start = makeDate(from: fromTime) else { return nil }
        var end = makeDate(from: toTime) ?? Date()
        
        // Handle overnight schedules (e.g., 22:00 - 06:00)
        if end <= start {
            end = makeDate(from: toTime, dayOffset: 1) ?? end
        }
        
        // Format labels as HH:MM
        let startLabel = formatTimeLabel(fromTime)
        let endLabel = formatTimeLabel(toTime)
        
        return (start, end, startLabel, endLabel)
    }
    
    /// Format time string as HH:MM
    private func formatTimeLabel(_ timeString: String) -> String {
        let parts = timeString.split(separator: ":")
        guard parts.count >= 2 else { return timeString }
        return "\(parts[0]):\(parts[1])"
    }
    
    /// Format the progress label (e.g., "1/2 l" or "30m/1h")
    private var progressLabel: String {
        switch vm.kind {
        case .track:
            if let instance = vm.currentInstance, case .reps(let done, _) = instance.progress {
                let total = max(vm.trackGoalValue, 1)
                return "\(done)/\(total) \(vm.trackGoalUnitValue)"
            }
            return "\(vm.windowStart)/\(vm.windowEnd)"
        case .timer, .schedule:
            // Not used for timer/schedule (countdown is in the card header)
            return ""
        }
    }
    
    // MARK: - Undo Button

    private var undoButton: some View {
        Button(action: { vm.undo() }) {
            HStack(spacing: 8) {
                Image(systemName: "arrow.uturn.backward")
                    .font(.headline)
                Text("Undo")
                    .font(.headline)
                    .fontWeight(.semibold)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .foregroundStyle(.white.opacity(0.7))
        }
        .buttonStyle(.plain)
    }
    
    // MARK: - Paused Actions (Continue + Reset)
    
    private var pausedActionsView: some View {
        VStack(spacing: 12) {
            // Continue button (primary) - matches HabitPrimaryActions style
            primaryActionButton("Continue", icon: "play.fill", action: { vm.resumeFromBreak() })
            
            // Reset button (secondary)
            resetButton
        }
    }
    
    // MARK: - Active Actions (Pause + Complete + Reset)
    
    private var activeActionsView: some View {
        VStack(spacing: 12) {
            // Pause button (primary) - matches HabitPrimaryActions style
            primaryActionButton("Pause", icon: "pause.fill", action: { vm.takeBreak() })
            
            // Reset button (secondary)
            resetButton
        }
    }
    
    // MARK: - Primary Action Button (iOS 26+ glassProminent / fallback)
    
    @ViewBuilder
    private func primaryActionButton(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        if #available(iOS 26.0, *) {
            Button(action: action) {
                HStack(spacing: 8) {
                    Image(systemName: icon)
                        .font(.system(size: 16, weight: .semibold))
                    Text(title)
                        .font(.headline)
                        .fontWeight(.semibold)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 2)
                .foregroundStyle(.black)
            }
            .buttonStyle(.glassProminent)
            .tint(.white)
            .controlSize(.large)
        } else {
            Button(action: action) {
                HStack(spacing: 8) {
                    Image(systemName: icon)
                        .font(.system(size: 16, weight: .semibold))
                    Text(title)
                        .font(.headline)
                        .fontWeight(.semibold)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
            }
            .buttonStyle(.borderedProminent)
            .tint(.white)
            .foregroundStyle(.black)
            .clipShape(Capsule())
        }
    }
    
    // MARK: - Reset Button
    
    private var resetButton: some View {
        Button(action: { vm.reset() }) {
            HStack(spacing: 8) {
                Image(systemName: "arrow.counterclockwise")
                    .font(.headline)
                Text("Reset")
                    .font(.headline)
                    .fontWeight(.semibold)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .foregroundStyle(.white.opacity(0.7))
        }
        .buttonStyle(.plain)
    }
    
    // MARK: - Upcoming Actions (Start + Skip Today)
    
    private var upcomingActionsView: some View {
        VStack(spacing: 12) {
            // Start button (primary)
            primaryActionButton("Start", icon: "play.fill", action: { vm.start() })
            
            // Skip today button (secondary)
            skipTodayButton
        }
    }
    
    // MARK: - Skip Today Button
    
    private var skipTodayButton: some View {
        Button(action: { showSkipConfirm = true }) {
            HStack(spacing: 6) {
                Image(systemName: "forward.fill")
                    .font(.system(size: 12, weight: .semibold))
                Text("Skip today")
                    .font(.subheadline)
                    .fontWeight(.semibold)
            }
            .foregroundStyle(.white.opacity(0.7))
        }
        .buttonStyle(.plain)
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
                        .font(.system(size: 12, weight: .medium)) // smaller icon
                    Text("Edit  ")
                        .font(.system(size: 14, weight: .medium))   // medium weight text
                }
            }
            .accessibilityLabel("Edit")
        }
    }
}

// MARK: - Edit Habit Sheet

/// Extracted sheet for editing a habit - loads all data from backend
private struct EditHabitSheet: View {
    let habitId: UUID
    let kind: HabitDetailViewModel.HabitKind
    let title: String
    let emoji: String
    let recurrenceDays: Set<Int>
    @Binding var showDeleteConfirm: Bool
    @Binding var deleteError: String?
    var onDeleted: () -> Void
    var onSaved: () -> Void

    @State private var vmEdit: HabitCreationViewModel?
    @State private var isLoading = true
    @State private var isDeleting = false
    @Environment(\.dismiss) private var dismiss
    
    private let service = HabitService(
        client: SupabaseManager.shared.client,
        getCurrentUserId: { SupabaseManager.shared.currentUser?.id }
    )

    var body: some View {
        NavigationStack {
            Group {
                if isLoading {
                    VStack(spacing: 16) {
                        ProgressView()
                        Text("Loading habit...")
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color(red: 0.1098, green: 0.1098, blue: 0.1192))
                } else if let vm = vmEdit {
                    HabitCreationView(
                        viewModel: vm,
                        onDeleteRequest: { showDeleteConfirm = true }
                    )
                    .onReceive(NotificationCenter.default.publisher(for: .habitUpdated)) { _ in
                        onSaved()
                    }
                } else {
                    // Error state - show minimal edit with available data
                    Text("Failed to load habit data")
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Edit Habit")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    if isLoading {
                        Button { dismiss() } label: {
                            Image(systemName: "xmark")
                                .fontWeight(.semibold)
                        }
                    }
                }
            }
        }
        .task {
            await loadHabitData()
        }
        .confirmationDialog("Delete this habit?", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
            Button("Delete Habit", role: .destructive) {
                deleteHabit()
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("This will permanently delete this habit and all its progress. This action cannot be undone.")
        }
    }
    
    private func loadHabitData() async {
        do {
            let draft = try await service.loadHabitForEdit(id: habitId)
            await MainActor.run {
                vmEdit = HabitCreationViewModel(commandService: SupabaseHabitCommandService(), initial: draft)
                isLoading = false
            }
        } catch {
            #if DEBUG
            print("❌ [EditHabitSheet] Failed to load habit: \(error.localizedDescription)")
            #endif
            // Fallback: create draft with available data
            let habitType: HabitType = {
                switch kind {
                case .schedule: return .schedule
                case .timer: return .timer
                case .track: return .track
                }
            }()
            let draft = HabitDraft(
                existingHabitId: habitId,
                name: title,
                emoji: emoji,
                type: habitType,
                selectedDays: recurrenceDays,
                reminderOn: false
            )
            await MainActor.run {
                vmEdit = HabitCreationViewModel(commandService: SupabaseHabitCommandService(), initial: draft)
                isLoading = false
            }
        }
    }

    private func deleteHabit() {
        isDeleting = true
        Task {
            do {
                try await service.deleteHabit(id: habitId)

                await MainActor.run {
                    NotificationCenter.default.post(name: .habitDeleted, object: habitId)
                    NotificationsManager.cancelForHabit(identifier: habitId.uuidString)
                    onDeleted()
                }
            } catch {
                await MainActor.run {
                    isDeleting = false
                    deleteError = error.localizedDescription
                }
            }
        }
    }
}

#Preview {
    HabitDetailView(habitId: UUID(), kind: .schedule)
}
