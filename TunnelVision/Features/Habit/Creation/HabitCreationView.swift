import SwiftUI
import FamilyControls

/// Container for creating a habit with segmented editors (Schedule/Track/Timer).
struct HabitCreationView: View {
    @Environment(\.dismiss) private var dismiss
    private let dependencies: AppDependencies
    @EnvironmentObject private var subscriptionManager: SubscriptionManager
    @ObservedObject private var viewModel: HabitCreationViewModel
    @State private var showVisionPicker: Bool = false
    @State private var showAppBlockingPicker: Bool = false
    @State private var showPaywall: Bool = false
    @State private var isEmojiFirstResponder = false
    @FocusState private var isNameFocused: Bool
    let autoFocusName: Bool
    @State private var showDiscardDialog = false
    
    /// Optional delete action - when provided, shows a "Delete Habit" button at the bottom (for edit mode)
    var onDeleteRequest: (() -> Void)?

    // Store previous appearance to restore later (optional but recommended)
    @State private var previousSelectedSegmentAttributes: [NSAttributedString.Key: Any]?
    @State private var previousNormalSegmentAttributes: [NSAttributedString.Key: Any]?

    init(viewModel: HabitCreationViewModel, dependencies: AppDependencies, autoFocusName: Bool = false, onDeleteRequest: (() -> Void)? = nil) {
        self.dependencies = dependencies
        _viewModel = ObservedObject(wrappedValue: viewModel)
        self.autoFocusName = autoFocusName
        self.onDeleteRequest = onDeleteRequest
    }

    var body: some View {
        ScrollView {
            bodyContent
        }
        .scrollDismissesKeyboard(.immediately)
        .background(Color(red: 0.1098, green: 0.1098, blue: 0.1192))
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
                if #available(iOS 26.0, *) {
                    Button {
                        Task { if await viewModel.save() { dismiss() } }
                    } label: {
                        Text(viewModel.isSaving ? "Saving…" : "Save")
                            .fontWeight(.semibold)
                            .foregroundStyle(.white)
                    }
                    .buttonStyle(.glassProminent)
                    .tint(.blue)
                    .disabled(!viewModel.isValid || viewModel.isSaving)
                    .opacity(viewModel.isValid && !viewModel.isSaving ? 1.0 : 0.5)
                } else {
                    Button {
                        Task { if await viewModel.save() { dismiss() } }
                    } label: {
                        Text(viewModel.isSaving ? "Saving…" : "Save")
                            .fontWeight(.semibold)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.blue)
                    .disabled(!viewModel.isValid || viewModel.isSaving)
                    .opacity(viewModel.isValid && !viewModel.isSaving ? 1.0 : 0.5)
                }
            }
        }
        .toolbarBackground(.visible, for: .navigationBar)
        .onAppear(perform: configureSegmentedControlAppearance)
        .onDisappear(perform: restoreSegmentedControlAppearance)
        .task {
            // Pre-populate with last used vision when creating new habit
            await viewModel.loadDefaultVisionIfNeeded()
            // Load existing app blocks when editing
            if viewModel.isEditing {
                await viewModel.loadExistingBlocks()
            }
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
                userId: viewModel.currentUserId,
                dependencies: dependencies,
                service: viewModel.visionService,
                fallbackVisionService: viewModel.visionService,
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
        .sheet(isPresented: $showAppBlockingPicker) {
            HabitAppPickerSheet(
                selection: $viewModel.appSelection,
                habitName: viewModel.draft.name.isEmpty ? "this habit" : viewModel.draft.name,
                habitId: viewModel.draft.existingHabitId,
                onSave: { /* Selection is already bound */ }
            )
        }
        .fullScreenCover(isPresented: $showPaywall) {
            PaywallView(context: .scheduleAppBlocking, dependencies: dependencies)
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
    private var bodyContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Only show type picker when creating new habit (not when editing)
            if !viewModel.isEditing {
                typePicker
                    .padding(.top, 32)
            }

            nameRow
            editorSection

            // Reminder section - only for Track and Timer habits
            if viewModel.draft.type == .track || viewModel.draft.type == .timer {
                ReminderEditorView(
                    reminderOn: $viewModel.draft.reminderOn,
                    reminderAt: $viewModel.draft.reminderAt
                )
            }

            DayPickerView(selectedDays: $viewModel.draft.selectedDays)
            
            // Vision row
            VisionPickerRow(
                onTap: { showVisionPicker = true },
                value: $viewModel.draft.visionTag.wrappedValue,
                emoji: viewModel.visionEmoji,
                helperText: "Groups habits under a common goal",
                showHelperIcon: false
            )
            
            // Block Apps row - only for Schedule and Timer habits (not Track)
            // Schedule habits require premium for app blocking; timer habits always have access
            if viewModel.draft.type == .schedule || viewModel.draft.type == .timer {
            BlockAppsPickerRow(
                    onTap: {
                        if viewModel.draft.type == .schedule && !subscriptionManager.canUseScheduleAppBlocking {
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
    private var typePicker: some View {
        Picker("Type", selection: $viewModel.draft.type) {
            Text("Track").tag(HabitType.track)
            Text("Timer").tag(HabitType.timer)
            Text("Schedule").tag(HabitType.schedule)
        }
        .pickerStyle(.segmented)
        .tint(.white)
        .colorMultiply(.white)
        .padding(.bottom, 1)
        .background(
            RoundedRectangle(cornerRadius: 64)
                .fill(Color.white.opacity(0.08))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 64)
                .stroke(Color.white.opacity(0.12), lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 64))
    }

    @ViewBuilder
    private var editorSection: some View {
        switch viewModel.draft.type {
        case .schedule: ScheduleEditorView(draft: $viewModel.draft)
        case .track:    TrackEditorView(draft: $viewModel.draft)
        case .timer:    TimerEditorView(draft: $viewModel.draft)
        }
    }

    private var nameRow: some View {
        HStack(spacing: 0) {
            Button { isEmojiFirstResponder = true } label: {
                Text(viewModel.draft.emoji ?? "🔥")
                    .font(.system(.title))
                    .foregroundStyle(.primary)
            }
            .buttonStyle(.plain)
            .background(
                EmojiKeyboardTextField(
                    capturedEmoji: Binding(
                        get: { viewModel.draft.emoji },
                        set: { viewModel.draft.emoji = $0 }
                    ),
                    isFirstResponder: $isEmojiFirstResponder
                )
                .frame(width: 0, height: 0)
                .opacity(0.001)
            )
            TextField("Habit name", text: Binding(
                get: { viewModel.draft.name },
                set: { viewModel.draft.name = $0 }
            ))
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

    private func configureSegmentedControlAppearance() {
        let appearance = UISegmentedControl.appearance()
        // Save previous to restore later
        previousSelectedSegmentAttributes = appearance.titleTextAttributes(for: .selected)
        previousNormalSegmentAttributes = appearance.titleTextAttributes(for: .normal)
        // Force white for both normal and selected
        appearance.setTitleTextAttributes([.foregroundColor: UIColor.white], for: .selected)
        appearance.setTitleTextAttributes([.foregroundColor: UIColor.white], for: .normal)
    }

    private func restoreSegmentedControlAppearance() {
        let appearance = UISegmentedControl.appearance()
        if let prev = previousSelectedSegmentAttributes {
            appearance.setTitleTextAttributes(prev, for: .selected)
        } else {
            appearance.setTitleTextAttributes(nil, for: .selected)
        }
        if let prev = previousNormalSegmentAttributes {
            appearance.setTitleTextAttributes(prev, for: .normal)
        } else {
            appearance.setTitleTextAttributes(nil, for: .normal)
        }
    }

    private func dismissKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }

}

#Preview {
    let deps = AppDependencies()
    let vm = HabitCreationViewModel(
        dependencies: deps,
        habitMutationService: deps.habitMutationService,
        initial: HabitDraft(name: "Drink water", emoji: "💧", type: .track)
    )
    return NavigationStack { HabitCreationView(viewModel: vm, dependencies: deps) }
        .preferredColorScheme(.dark)
        .withAppDependencies(deps)
}
