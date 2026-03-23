import SwiftUI
import FamilyControls
import Observation

/// Container for creating a habit with segmented editors (Schedule/Track/Timer).
struct HabitCreationView: View {
    @Environment(\.dismiss) private var dismiss
    private let factory: PresentationDependencyFactory
    let subscriptionManager: SubscriptionManagerProtocol
    private let allowsScheduleAppBlockingWithoutPremium: Bool
    @State private var viewModel: HabitCreationViewModel
    @State private var showVisionPicker: Bool = false
    @State private var showSchedulePicker: Bool = false
    @State private var showAppBlockingPicker: Bool = false
    @State private var showPaywall: Bool = false
    @State private var isEmojiFirstResponder = false
    @State private var frequencyPerWeekSelection: Int = 3
    @State private var schedulePickerMode: SchedulePickerMode = .everyDay
    @SwiftUI.FocusState private var isNameFocused: Bool
    let autoFocusName: Bool

    fileprivate enum SchedulePickerMode {
        case everyDay
        case specificDays
        case frequencyPerWeek
    }
    @State private var showDiscardDialog = false
    
    /// Optional delete action - when provided, shows a "Delete Habit" button at the bottom (for edit mode)
    var onDeleteRequest: (() -> Void)?
    var onSaved: ((HabitDraft) -> Void)?

    init(
        factory: PresentationDependencyFactory,
        draft: HabitDraft? = nil,
        autoFocusName: Bool = false,
        allowsScheduleAppBlockingWithoutPremium: Bool = false,
        onDeleteRequest: (() -> Void)? = nil,
        onSaved: ((HabitDraft) -> Void)? = nil
    ) {
        self.factory = factory
        self.subscriptionManager = factory.system.subscriptionManager
        self.allowsScheduleAppBlockingWithoutPremium = allowsScheduleAppBlockingWithoutPremium
        let initialDraft = draft ?? HabitDraft(selectedDays: Set(1...7))
        _viewModel = State(initialValue: factory.habits.makeHabitCreationViewModel(initial: initialDraft))
        _frequencyPerWeekSelection = State(initialValue: min(6, max(1, initialDraft.frequencyPerWeekTarget ?? 3)))
        _schedulePickerMode = State(initialValue: Self.initialSchedulePickerMode(for: initialDraft))
        self.autoFocusName = autoFocusName
        self.onDeleteRequest = onDeleteRequest
        self.onSaved = onSaved
    }

    var body: some View {
        @Bindable var viewModel = viewModel
        ScrollView {
            bodyContent(viewModel: viewModel, draft: $viewModel.draft)
        }
        .scrollDismissesKeyboard(.immediately)
        .background(DSColors.surfaceElevated)
        .preferredColorScheme(.dark)
        // Remove title completely
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                if viewModel.hasUnsavedChanges {
                    Button {
                        showDiscardDialog = true
                    } label: {
                        Image(systemName: "xmark")
                            .fontWeight(.semibold)
                    }
                    // Toolbar-anchored confirmation dialog
                    .confirmationDialog("", isPresented: $showDiscardDialog, titleVisibility: .visible) {
                        Button("Discard Changes", role: .destructive) { dismiss() }
                    } message: {
                        Text("Are you sure you want to discard your changes?")
                    }
                } else {
                    Button { dismiss() } label: {
                        Image(systemName: "xmark")
                            .fontWeight(.semibold)
                    }
                }
            }
            ToolbarItem(placement: .confirmationAction) {
                ActionButton(
                    title: viewModel.isSaving ? "Saving…" : "Save",
                    style: .blue,
                    isLoading: viewModel.isSaving,
                    isDisabled: !viewModel.isValidForSave
                ) {
                    Task {
                        if await viewModel.save() {
                            onSaved?(viewModel.draft)
                            dismiss()
                        }
                    }
                }
                .opacity(viewModel.isValidForSave && !viewModel.isSaving ? 1.0 : 0.5)
            }
        }
        .toolbarBackground(.visible, for: .navigationBar)
        .task {
            viewModel.sanitizeTemplateEmojiForNewDraft()
            // Pre-populate with last used vision when creating new habit
            await viewModel.loadDefaultVisionIfNeeded()
            // Load existing app blocks when editing
            if viewModel.isEditing {
                await viewModel.loadExistingBlocks()
            }
        }
        .task(id: showAppBlockingPicker) {
            guard showAppBlockingPicker, viewModel.isEditing, !viewModel.hasAppBlockingChanges else { return }
            await viewModel.loadExistingBlocks()
        }
        .alert("Error", isPresented: .constant(viewModel.errorMessage != nil)) {
            Button("OK") { viewModel.errorMessage = nil }
        } message: {
            Text(viewModel.errorMessage ?? "")
        }
        .sheet(isPresented: $showVisionPicker) {
            VisionPickerSheet(
                mode: viewModel.visionId.map { .edit(id: $0) } ?? .create,
                initialName: viewModel.draft.visionTag ?? "",
                initialEmoji: viewModel.visionEmoji ?? "⛰️",
                initialColorHex: viewModel.visionColorHex,
                userId: viewModel.currentUserId,
                factory: factory,
                currentHabitName: viewModel.draft.name.isEmpty ? nil : viewModel.draft.name,
                onSave: { visionId, name, emoji in
                    viewModel.draft.visionTag = name.isEmpty ? nil : name
                    viewModel.visionEmoji = emoji.isEmpty ? nil : emoji
                    viewModel.visionId = visionId
                    showVisionPicker = false
                },
                onDelete: { fallback in
                    if let fallback {
                        // Switch to fallback vision
                        viewModel.draft.visionTag = fallback.name
                        viewModel.visionEmoji = fallback.emoji
                        viewModel.visionId = fallback.id
                    } else {
                        // No fallback - clear vision
                        viewModel.draft.visionTag = nil
                        viewModel.visionEmoji = nil
                        viewModel.visionId = nil
                    }
                    showVisionPicker = false
                }
            )
        }
        .sheet(isPresented: $showSchedulePicker) {
            NavigationStack {
                SchedulePickerSheet(
                    selectedDays: $viewModel.draft.selectedDays,
                    frequencyPerWeek: $frequencyPerWeekSelection,
                    frequencyPerWeekTarget: $viewModel.draft.frequencyPerWeekTarget,
                    mode: $schedulePickerMode
                )
            }
            .presentationDetents([.height(360), .medium])
            .presentationDragIndicator(.visible)
            .presentationBackground(DSColors.surfaceElevated)
        }
        .sheet(isPresented: $showAppBlockingPicker) {
            HabitAppPickerSheet(
                selection: $viewModel.appSelection,
                habitName: viewModel.draft.name.isEmpty ? "this habit" : viewModel.draft.name,
                factory: factory,
                habitId: viewModel.draft.existingHabitId,
                onSave: { /* Selection is already bound */ }
            )
        }
        .fullScreenCover(isPresented: $showPaywall) {
            PaywallView(context: .scheduleAppBlocking, factory: factory)
        }
        // Block system swipe when dirty; use our own drag interceptor instead
        .interactiveDismissDisabled(viewModel.hasUnsavedChanges)
        // Drag-to-dismiss interceptor (grabber area). Down drag opens dialog when dirty, dismisses when clean.
        .overlay(alignment: .top) {
            Color.clear
                .frame(height: 36)
                .contentShape(Rectangle())
                .highPriorityGesture(
                    DragGesture(minimumDistance: 8)
                        .onEnded { value in
                            guard value.translation.height > 12 else { return }
                            if viewModel.hasUnsavedChanges {
                                showDiscardDialog = true
                            } else {
                                dismiss()
                            }
                        }
                )
        }
    }

    @ViewBuilder
    private func bodyContent(viewModel: HabitCreationViewModel, draft: Binding<HabitDraft>) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            nameRow(draft: draft)
            editorSection(viewModel: viewModel, type: draft.wrappedValue.type, draft: draft)

            // Reminder section - only for Track and Timer habits
            if draft.wrappedValue.type == .track || draft.wrappedValue.type == .timer {
                ReminderEditorView(
                    reminderOn: draft.reminderOn,
                    reminderAt: draft.reminderAt
                )
            }

            PickerRow(
                title: "Schedule",
                value: scheduleSummary(for: draft.wrappedValue)
            ) {
                showSchedulePicker = true
            }
            
            // Vision row
            VisionPickerRow(
                onTap: {
                    Task {
                        await viewModel.refreshVisionColor()
                        showVisionPicker = true
                    }
                },
                value: draft.visionTag.wrappedValue,
                emoji: viewModel.visionEmoji,
                helperText: "Groups habits under a common goal",
                showHelperIcon: false
            )
            
            // Block Apps row - only for Schedule and Timer habits (not Track).
            // Schedule habits normally require premium, but onboarding can explicitly bypass that gate.
            if draft.wrappedValue.type == .schedule || draft.wrappedValue.type == .timer {
                BlockAppsPickerRow(
                    onTap: {
                        if draft.wrappedValue.type == .schedule &&
                            !subscriptionManager.canUseScheduleAppBlocking &&
                            !allowsScheduleAppBlockingWithoutPremium {
                            showPaywall = true
                        } else {
                            showAppBlockingPicker = true
                        }
                    },
                    selectedAppCount: viewModel.selectedAppCount,
                    isLoading: viewModel.isLoadingBlocks
            )
            }
            
            // Delete button (only shown in edit mode)
            if let onDelete = onDeleteRequest {
                Button(action: onDelete) {
                    Text("Delete Habit")
                        .font(.headline)
                        .foregroundStyle(.red)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                }
                .buttonStyle(.plain)
                .padding(.top, 8)
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .padding(.horizontal, 16)
        .padding(.bottom, 24)
    }

    @ViewBuilder
    private func editorSection(
        viewModel: HabitCreationViewModel,
        type: HabitType,
        draft: Binding<HabitDraft>
    ) -> some View {
        switch type {
        case .schedule: ScheduleEditorView(draft: draft)
        case .track:
            TrackEditorView(
                keyboardDismisser: factory.system.keyboardDismisser,
                draft: draft,
                onHealthSyncToggle: { enabled in
                    await viewModel.setHealthSyncEnabled(enabled)
                }
            )
        case .timer:    TimerEditorView(draft: draft)
        }
    }

    private func nameRow(draft: Binding<HabitDraft>) -> some View {
        HStack(spacing: 0) {
            Button { isEmojiFirstResponder = true } label: {
                Text(draft.emoji.wrappedValue ?? "🔥")
                    .font(.system(.title))
                    .foregroundStyle(.primary)
            }
            .buttonStyle(.plain)
            .background(
                EmojiKeyboardTextField(
                    capturedEmoji: draft.emoji,
                    isFirstResponder: $isEmojiFirstResponder
                )
                .frame(width: 0, height: 0)
                .opacity(0.001)
            )
            TextField("Habit name", text: draft.name)
            .font(.system(size: 22, weight: .medium))
            .textInputAutocapitalization(.sentences)
            .foregroundStyle(.white)
            .padding()
            .frame(height: 40)
            .focused($isNameFocused)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            Color.clear.glassTint()
                .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        )
        .onAppear {
            // Auto-focus the name field only when requested (e.g., new habit creation)
            guard autoFocusName else { return }
            DispatchQueue.main.async {
                isNameFocused = true
            }
        }
        .interactiveDismissDisabled(viewModel.hasUnsavedChanges)
    }

    private func dismissKeyboard() {
        factory.system.keyboardDismisser.dismissKeyboard()
    }

    private func scheduleSummary(for draft: HabitDraft) -> String {
        switch schedulePickerMode {
        case .everyDay:
            return "Every day"
        case .specificDays:
            return DaySelectionFormatter.label(for: draft.selectedDays)
        case .frequencyPerWeek:
            let target = draft.frequencyPerWeekTarget ?? frequencyPerWeekSelection
            return "\(target)x / week"
        }
    }

    private static func initialSchedulePickerMode(for draft: HabitDraft) -> SchedulePickerMode {
        if draft.frequencyPerWeekTarget != nil { return .frequencyPerWeek }
        return draft.selectedDays.count == 7 ? .everyDay : .specificDays
    }
}

private struct SchedulePickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var selectedDays: Set<Int>
    @Binding var frequencyPerWeek: Int
    @Binding var frequencyPerWeekTarget: Int?
    @Binding var mode: HabitCreationView.SchedulePickerMode

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            scheduleRow(
                title: "Every day",
                isSelected: mode == .everyDay
            ) {
                withAnimation(.snappy(duration: 0.28, extraBounce: 0.02)) {
                    selectedDays = Set(1...7)
                    frequencyPerWeekTarget = nil
                    mode = .everyDay
                }
            }

            DayPickerView(
                selectedDays: $selectedDays,
                isSelected: mode == .specificDays,
                onSelect: {
                    withAnimation(.snappy(duration: 0.28, extraBounce: 0.02)) {
                        if selectedDays.isEmpty {
                            selectedDays = Set(1...7)
                        }
                        frequencyPerWeekTarget = nil
                        mode = .specificDays
                    }
                }
            )

            FrequencyPerWeekPickerView(
                frequencyPerWeek: $frequencyPerWeek,
                isSelected: mode == .frequencyPerWeek,
                onSelect: {
                    withAnimation(.snappy(duration: 0.28, extraBounce: 0.02)) {
                        selectedDays = Set(1...7)
                        frequencyPerWeekTarget = min(6, max(1, frequencyPerWeek))
                        mode = .frequencyPerWeek
                    }
                }
            )
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(DSColors.surfaceElevated)
        .navigationTitle("Schedule")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "checkmark")
                        .font(.system(size: 16, weight: .semibold))
                }
                .foregroundStyle(.white)
            }
        }
        .tint(.white)
        .toolbarBackground(.visible, for: .navigationBar)
        .onChange(of: frequencyPerWeek) { _, newValue in
            guard mode == .frequencyPerWeek else { return }
            frequencyPerWeekTarget = min(6, max(1, newValue))
        }
    }

    private func scheduleRow(title: String, isSelected: Bool, onTap: @escaping () -> Void) -> some View {
        Button(action: onTap) {
            HStack {
                Text(title)
                    .font(.system(.title3))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                Spacer(minLength: 0)

                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.white)
                        .transition(.opacity.combined(with: .scale))
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.clear.glassTint())
            .overlay(
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .stroke(isSelected ? Color.white.opacity(0.5) : Color.clear, lineWidth: 2)
            )
            .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        }
        .buttonStyle(.plain)
        .animation(.snappy(duration: 0.28, extraBounce: 0.02), value: isSelected)
    }
}

#Preview("Segment Control + All Types") {
    let factory = MockAppContainer()
    HabitCreationSegmentedPreview(factory: factory)
        .preferredColorScheme(.dark)
        .withAppContainer(factory)
}

#Preview("Track Type") {
    let factory = MockAppContainer()
    NavigationStack {
        HabitCreationView(
            factory: factory,
            draft: HabitDraft(
                name: "Drink water",
                emoji: "💧",
                type: .track,
                selectedDays: Set(1...7),
                goalEnabled: false,
                goalValue: nil,
                goalUnit: nil
            )
        )
    }
    .preferredColorScheme(.dark)
    .withAppContainer(factory)
}

#Preview("Health Sync Track") {
    let factory = MockAppContainer()
    NavigationStack {
        HabitCreationView(
            factory: factory,
            draft: HabitDraft(
                name: "Walk",
                emoji: "🚶",
                type: .track,
                selectedDays: Set(1...7),
                goalEnabled: true,
                goalValue: 5_000,
                goalUnit: "steps",
                healthSync: HabitHealthSyncDraft(metric: .stepCount, isEnabled: true)
            )
        )
    }
    .preferredColorScheme(.dark)
    .withAppContainer(factory)
}

#Preview("Timer Type") {
    let factory = MockAppContainer()
    NavigationStack {
        HabitCreationView(
            factory: factory,
            draft: HabitDraft(
                name: "Deep work",
                emoji: "🎯",
                type: .timer,
                selectedDays: Set(1...7),
                durationSeconds: 25 * 60
            )
        )
    }
    .preferredColorScheme(.dark)
    .withAppContainer(factory)
}

#Preview("Schedule Type") {
    let factory = MockAppContainer()
    NavigationStack {
        HabitCreationView(
            factory: factory,
            draft: HabitDraft(
                name: "No social media",
                emoji: "📵",
                type: .schedule,
                selectedDays: Set(1...7),
                fromTime: DateComponents(hour: 19, minute: 0),
                toTime: DateComponents(hour: 23, minute: 0)
            )
        )
    }
    .preferredColorScheme(.dark)
    .withAppContainer(factory)
}

private struct HabitCreationSegmentedPreview: View {
    let factory: MockAppContainer
    @State private var previewType: HabitType = .track

    var body: some View {
        NavigationStack {
            VStack(spacing: 8) {
                StyledSegmentedPicker(
                    selection: $previewType,
                    items: [HabitType.track, .timer, .schedule],
                    titleMapper: { $0.rawValue.capitalized },
                    height: 36,
                    normalForegroundColor: .white,
                    selectedForegroundColor: .white
                )
                .padding(.horizontal, 16)
                .padding(.top, 8)

                HabitCreationView(
                    factory: factory,
                    draft: previewDraft(for: previewType)
                )
                .id(previewType)
            }
            .background(DSColors.surfaceElevated)
        }
    }

    private func previewDraft(for type: HabitType) -> HabitDraft {
        switch type {
        case .track:
            return HabitDraft(
                name: "Read",
                emoji: "📚",
                type: .track,
                selectedDays: Set(1...7),
                goalEnabled: false,
                goalValue: nil,
                goalUnit: nil
            )
        case .timer:
            return HabitDraft(
                name: "Breathing",
                emoji: "🧘",
                type: .timer,
                selectedDays: Set(1...7),
                durationSeconds: 10 * 60
            )
        case .schedule:
            return HabitDraft(
                name: "Phone away",
                emoji: "📱",
                type: .schedule,
                selectedDays: Set(1...7),
                fromTime: DateComponents(hour: 20, minute: 0),
                toTime: DateComponents(hour: 23, minute: 0)
            )
        }
    }
}
