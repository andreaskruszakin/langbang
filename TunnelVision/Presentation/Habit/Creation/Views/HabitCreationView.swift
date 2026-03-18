import SwiftUI
import FamilyControls
import Observation

/// Container for creating a habit with segmented editors (Schedule/Track/Timer).
struct HabitCreationView: View {
    @Environment(\.dismiss) private var dismiss
    private let factory: PresentationDependencyFactory
    let subscriptionManager: SubscriptionManagerProtocol
    @State private var viewModel: HabitCreationViewModel
    @State private var showVisionPicker: Bool = false
    @State private var showAppBlockingPicker: Bool = false
    @State private var showPaywall: Bool = false
    @State private var isEmojiFirstResponder = false
    @SwiftUI.FocusState private var isNameFocused: Bool
    let autoFocusName: Bool
    @State private var showDiscardDialog = false
    
    /// Optional delete action - when provided, shows a "Delete Habit" button at the bottom (for edit mode)
    var onDeleteRequest: (() -> Void)?

    init(factory: PresentationDependencyFactory, draft: HabitDraft? = nil, autoFocusName: Bool = false, onDeleteRequest: (() -> Void)? = nil) {
        self.factory = factory
        self.subscriptionManager = factory.system.subscriptionManager
        _viewModel = State(initialValue: factory.habits.makeHabitCreationViewModel(initial: draft))
        self.autoFocusName = autoFocusName
        self.onDeleteRequest = onDeleteRequest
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
                    Task { if await viewModel.save() { dismiss() } }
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
            // Only show type picker when creating new habit (not when editing)
            if !viewModel.isEditing {
                typePicker(selection: draft.type)
                    .padding(.top, 32)
            }

            nameRow(draft: draft)
            editorSection(type: draft.wrappedValue.type, draft: draft)

            // Reminder section - only for Track and Timer habits
            if draft.wrappedValue.type == .track || draft.wrappedValue.type == .timer {
                ReminderEditorView(
                    reminderOn: draft.reminderOn,
                    reminderAt: draft.reminderAt
                )
            }

            DayPickerView(selectedDays: draft.selectedDays)
            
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
            
            // Block Apps row - only for Schedule and Timer habits (not Track)
            // Schedule habits require premium for app blocking; timer habits always have access
            if draft.wrappedValue.type == .schedule || draft.wrappedValue.type == .timer {
                BlockAppsPickerRow(
                    onTap: {
                        if draft.wrappedValue.type == .schedule && !subscriptionManager.canUseScheduleAppBlocking {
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
    private func typePicker(selection: Binding<HabitType>) -> some View {
        StyledSegmentedPicker(
            selection: selection,
            items: [HabitType.track, .timer, .schedule],
            titleMapper: { $0.rawValue.capitalized },
            height: 36,
            normalForegroundColor: .white,
            selectedForegroundColor: .white
        )
        .padding(.bottom, 1)
    }

    @ViewBuilder
    private func editorSection(type: HabitType, draft: Binding<HabitDraft>) -> some View {
        switch type {
        case .schedule: ScheduleEditorView(draft: draft)
        case .track:    TrackEditorView(keyboardDismisser: factory.system.keyboardDismisser, draft: draft)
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

}

#Preview {
    let factory = MockAppContainer()
    NavigationStack { HabitCreationView(factory: factory, draft: HabitDraft(name: "Drink water", emoji: "💧", type: .track)) }
        .preferredColorScheme(.dark)
        .withAppContainer(factory)
}
