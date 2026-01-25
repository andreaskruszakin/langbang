import SwiftUI

/// Fallback vision info passed when a vision is deleted
struct VisionFallback {
    let id: UUID
    let name: String
    let emoji: String
}

/// Sheet for creating or editing a Vision with name suggestions and emoji picker.
/// Note: App blocking is now configured per-habit, not per-vision.
struct VisionPickerSheet: View {
    @StateObject private var viewModel: VisionPickerViewModel
    private let dependencies: AppDependencies
    private let onSave: (UUID, String, String) -> Void
    private let onDelete: ((VisionFallback?) -> Void)?
    private let currentHabitName: String?
    private let fallbackVisionService: VisionService?
    
    @Environment(\.dismiss) private var dismiss
    @State private var isEmojiFirstResponder = false
    @State private var showDiscardDialog = false
    @State private var showDeleteAlert = false
    @State private var showPaywall = false
    @State private var fallbackVision: (id: UUID, name: String, emoji: String)? = nil
    @State private var otherHabitsInVisionCount: Int = 0
    @FocusState private var nameFieldFocus: Bool
    
    private var fallbackVisionStruct: VisionFallback? {
        guard let fallback = fallbackVision else { return nil }
        return VisionFallback(id: fallback.id, name: fallback.name, emoji: fallback.emoji)
    }

    init(
        mode: VisionPickerViewModel.Mode,
        initialName: String,
        initialEmoji: String,
        userId: UUID?,
        dependencies: AppDependencies,
        service: VisionManaging,
        fallbackVisionService: VisionService? = nil,
        currentHabitName: String? = nil,
        onSave: @escaping (UUID, String, String) -> Void,
        onDelete: ((VisionFallback?) -> Void)? = nil
    ) {
        _viewModel = StateObject(
            wrappedValue: VisionPickerViewModel(
                mode: mode,
                initialName: initialName,
                initialEmoji: initialEmoji,
                userId: userId,
                service: service
            )
        )
        self.dependencies = dependencies
        self.currentHabitName = currentHabitName
        self.onSave = onSave
        self.onDelete = onDelete
        self.fallbackVisionService = fallbackVisionService
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    // Name input + suggestions grouped with tighter spacing
                    VStack(alignment: .leading, spacing: 8) {
                        nameInputSection
                        
                        // Suggestions bar underneath name input when focused
                        if nameFieldFocus {
                            VisionSuggestionsBar(query: viewModel.name) { selected in
                                viewModel.name = selected.name
                                viewModel.emoji = selected.emoji
                                nameFieldFocus = false
                            }
                            .padding(.horizontal, -16) // Extend to edges
                            .transition(
                                .asymmetric(
                                    insertion: .move(edge: .top).combined(with: .opacity).combined(with: .scale(scale: 0.9)),
                                    removal: .move(edge: .top).combined(with: .opacity).combined(with: .scale(scale: 0.95))
                                )
                            )
                        }
                        
                        // Helper text
                        VisionHelperText()
                    }

                    informationText
                    actionButtons
                    deleteButton
                }
                .padding(.horizontal, 16)
                .padding(.top, 16)
                .padding(.bottom, 40)
            }
            .scrollDismissesKeyboard(.immediately)
            .onTapGesture { dismissKeyboard() }
            .animation(.spring(response: 0.35, dampingFraction: 0.8), value: nameFieldFocus)
            .background(Color(red: 0.1098, green: 0.1098, blue: 0.1192).ignoresSafeArea())
            .navigationTitle("") // removed visible title
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbarContent }
        }
        .preferredColorScheme(.dark)
        .alert("Unable to Save", isPresented: errorBinding) {
            Button("OK", role: .cancel) { viewModel.errorMessage = nil }
        } message: {
            Text(viewModel.errorMessage ?? "")
        }
        .onAppear {
            // Auto-focus the vision name only when it's empty (creating a new vision)
            if viewModel.name.trimmed.isEmpty {
                DispatchQueue.main.async {
                    nameFieldFocus = true
                }
            }
        }
        .alert(
            "Are you sure you want to delete this vision?",
            isPresented: $showDeleteAlert
        ) {
            Button("Yes, Delete", role: .destructive) {
                Task {
                    await viewModel.deleteVision()
                    // Pass fallback vision to parent so habit can switch
                    onDelete?(fallbackVisionStruct)
                    dismiss()
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            if let fallback = fallbackVision {
                if otherHabitsInVisionCount > 0 {
                    // Warn about other habits being affected
                    Text("This will affect \(otherHabitsInVisionCount + 1) habit\(otherHabitsInVisionCount > 0 ? "s" : "") linked to this vision. All habits will switch to \"\(fallback.emoji) \(fallback.name)\".")
                } else {
                    Text("Your habit will switch to use \"\(fallback.emoji) \(fallback.name)\"")
                }
            } else {
                Text("This vision will be removed.")
            }
        }
        // Legacy confirmation binding (redirects to new alert)
        .onChange(of: viewModel.showDeleteConfirmation) { _, isShowing in
            if isShowing {
                viewModel.showDeleteConfirmation = false
                Task {
                    await loadFallbackVision()
                    showDeleteAlert = true
                }
            }
        }
        // Block system swipe when dirty
        .interactiveDismissDisabled(viewModel.hasUnsavedChanges)
        .fullScreenCover(isPresented: $showPaywall) {
            PaywallView(context: .visionLimit, dependencies: dependencies)
        }
        // Drag-to-dismiss interceptor (grabber area)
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
    
    // MARK: - Toolbar
    
    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            if viewModel.hasUnsavedChanges {
                Button {
                    showDiscardDialog = true
                } label: {
                    Image(systemName: "chevron.down").fontWeight(.semibold)
                }
                .confirmationDialog("", isPresented: $showDiscardDialog, titleVisibility: .visible) {
                    Button("Discard Changes", role: .destructive) { dismiss() }
                } message: {
                    Text("Are you sure you want to discard your changes?")
                }
            } else {
                Button { dismiss() } label: {
                    Image(systemName: "chevron.down").fontWeight(.semibold)
                }
            }
        }
        ToolbarItem(placement: .topBarTrailing) {
            VisionPickerMenu(
                dependencies: dependencies,
                selectedVision: $viewModel.selectedVision,
                placeholderText: "Switch",
                onSelectVision: { _ in },
                onCreateNewVision: { viewModel.beginCreateNewVision() },
                onShowPaywall: { showPaywall = true }
            )
        }
    }
    
    // MARK: - Name Input
    
    private var nameInputSection: some View {
        HStack(spacing: 0) {
            emojiButton
            
            TextField("Name", text: $viewModel.name)
                .font(.system(size: 22, weight: .medium))
                .foregroundStyle(.white)
                .focused($nameFieldFocus)
                .padding()
                .frame(height: 40)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            Color.clear.glassTint()
                .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        )
    }
    
    private var emojiButton: some View {
        Button { isEmojiFirstResponder = true } label: {
            Text(viewModel.emoji)
                .font(.system(.title))
                .foregroundStyle(.primary)
                .accessibilityLabel("Vision emoji")
        }
        .buttonStyle(.plain)
        .background(
            EmojiKeyboardTextField(
                capturedEmoji: Binding<String?>(
                    get: { viewModel.emoji },
                    set: { if let e = $0, !e.isEmpty { viewModel.emoji = e } }
                ),
                isFirstResponder: $isEmojiFirstResponder
            )
            .frame(width: 0, height: 0)
            .opacity(0.001)
        )
    }

    private var informationText: some View {
        Text("Visions group related habits under a common goal. App blocking is now configured per-habit.")
            .font(.footnote)
            .foregroundStyle(.gray)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
    
    // MARK: - Actions
    
    private var actionButtons: some View {
        Group {
            if #available(iOS 26.0, *) {
                Button { Task { await handleSaveTap() } } label: {
                    Text(viewModel.isSaving ? "Saving…" : "Save")
                        .font(.headline)
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                }
                .buttonStyle(.glassProminent)
                .tint(.white)
                .disabled(viewModel.isSaving)
            } else {
                Button { Task { await handleSaveTap() } } label: {
                    Text(viewModel.isSaving ? "Saving…" : "Save")
                        .font(.headline)
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color.white)
                        .clipShape(Capsule())
                }
                .disabled(viewModel.isSaving)
            }
        }
    }
    
    @ViewBuilder
    private var deleteButton: some View {
        if case .edit = viewModel.mode {
            Button(role: .destructive) { viewModel.confirmDelete() } label: {
                Text("Delete \(viewModel.name.isEmpty ? "Vision" : viewModel.name)")
                    .font(.system(.body, weight: .semibold))
                    .frame(maxWidth: .infinity, alignment: .center)
            }
        }
    }
    
    // MARK: - Sheets & Bindings
    
    private var errorBinding: Binding<Bool> {
        Binding(
            get: { viewModel.errorMessage != nil },
            set: { if !$0 { viewModel.errorMessage = nil } }
        )
    }
    
    private func handleSaveTap() async {
        await viewModel.saveVision()
        guard let id = viewModel.currentVisionId else {
            viewModel.errorMessage = "Unable to load vision identifier."
            return
        }
        
        onSave(id, viewModel.name, viewModel.emoji)
        dismiss()
    }
    
    private func dismissKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
    
    private func loadFallbackVision() async {
        do {
            // Get the most recent vision (excluding the one being deleted) as fallback
            // Only creates "Better Me" if no other visions exist
            guard let currentVisionId = viewModel.currentVisionId else { return }
            guard let visionService = fallbackVisionService else {
                return
            }

            let fallbackVisionGroup = try await visionService
                .fetchMostRecentVision(excluding: currentVisionId)

            // Count how many OTHER habits are in this vision (excluding current one)
            let totalInVision = try await visionService.countHabits(in: currentVisionId)
            // Subtract 1 for the current habit being edited
            let otherCount = max(0, totalInVision - 1)

            await MainActor.run {
                self.fallbackVision = (
                    id: fallbackVisionGroup.id,
                    name: fallbackVisionGroup.name,
                    emoji: fallbackVisionGroup.emoji ?? VisionDefaults.emoji
                )
                self.otherHabitsInVisionCount = otherCount
            }
        } catch {
            #if DEBUG
            print("⚠️ [VisionPickerSheet] Failed to load fallback vision: \(error)")
            #endif
            // Can't provide fallback without valid ID - will be nil
        }
    }
}

// MARK: - Preview

#Preview {
    let deps = AppDependencies()
    VisionPickerSheet(
        mode: .create,
        initialName: "",
        initialEmoji: "⛰️",
        userId: UUID(),
        dependencies: deps,
        service: NoopVisionService(),
        fallbackVisionService: nil,
        onSave: { _, _, _ in }
    )
    .withAppDependencies(deps)
}

/// Noop service for previews
struct NoopVisionService: VisionManaging {
    func deleteVision(id: UUID) async throws {}
    func upsertVision(userId: UUID, visionId: UUID?, name: String, emoji: String) async throws -> UUID {
        visionId ?? UUID()
    }
}
